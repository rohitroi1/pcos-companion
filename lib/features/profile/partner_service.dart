import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/cycle_entry.dart';
import '../../domain/models/meal_entry.dart';
import '../../domain/models/user_profile.dart';
import '../../domain/models/weight_entry.dart';
import '../../domain/models/workout.dart';
import '../../domain/usecases/cycle_predictor.dart';
import '../../features/cycle/lifestyle_provider.dart';

/// Read-only snapshot of the primary user's wellness data for Partner View.
class PartnerSnapshot {
  final String ownerName;
  final UserProfile? profile;
  final CyclePrediction prediction;
  final List<CycleEntry> cycles;
  final List<Workout> workouts;
  final List<MealEntry> meals;
  final List<WeightEntry> weights;
  final List<LifestyleEntry> lifestyleLogs;

  const PartnerSnapshot({
    required this.ownerName,
    required this.profile,
    required this.prediction,
    required this.cycles,
    required this.workouts,
    required this.meals,
    required this.weights,
    required this.lifestyleLogs,
  });
}

/// Manages 6-character Partner Codes and read-only partner data fetching.
class PartnerService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  PartnerService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static const String _chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final RegExp _codeFormat = RegExp(r'^[A-HJ-NP-Z2-9]{6,12}$');
  static const String _prefsKey = 'saved_partner_code';

  /// Returns the persisted Partner Code for automatic session restore, if any.
  static Future<String?> getSavedPartnerCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey)?.trim().toUpperCase();
      if (code != null && _codeFormat.hasMatch(code)) return code;
    } catch (_) {}
    return null;
  }

  /// Persists a verified Partner Code so the partner stays signed in across restarts.
  static Future<void> savePartnerCode(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, code.trim().toUpperCase());
    } catch (_) {}
  }

  /// Clears any saved Partner Code session.
  static Future<void> clearSavedPartnerCode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }

  /// Generates or returns an existing 8-character share code for the signed-in user.
  Future<String> generateShareCode({required String ownerName}) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw Exception('Please sign in first to share a partner code.');
    }

    // Reuse existing active code if present
    final existing = await _firestore
        .collection('partnerCodes')
        .where('ownerUid', isEqualTo: uid)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      return existing.docs.first.id;
    }

    final rng = Random.secure();
    final code =
        List.generate(8, (_) => _chars[rng.nextInt(_chars.length)]).join();

    await _firestore.collection('partnerCodes').doc(code).set({
      'ownerUid': uid,
      'ownerName': ownerName,
      'createdAt': Timestamp.fromDate(DateTime.now()),
    });
    return code;
  }

  /// Revokes all active partner codes and partner access grants for the signed-in user.
  Future<void> revokeShareCodes() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    final snap = await _firestore
        .collection('partnerCodes')
        .where('ownerUid', isEqualTo: uid)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.delete();
    }
    final accessSnap = await _firestore
        .collection('users')
        .doc(uid)
        .collection('partnerAccess')
        .get();
    for (final doc in accessSnap.docs) {
      await doc.reference.delete();
    }
  }

  /// Looks up [code] and loads a complete read-only [PartnerSnapshot].
  Future<PartnerSnapshot> fetchByCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (!_codeFormat.hasMatch(code)) {
      throw Exception('Please enter a valid 6–8 character partner code.');
    }

    // Try anonymous auth if not signed in so strict Firestore rules work without an account;
    // ignore if Anonymous Auth is disabled in Firebase Console.
    if (_auth.currentUser == null) {
      try {
        await _auth.signInAnonymously();
      } catch (_) {}
    }
    final callerUid = _auth.currentUser?.uid;

    try {
      final codeDoc =
          await _firestore.collection('partnerCodes').doc(code).get();
      if (!codeDoc.exists || codeDoc.data() == null) {
        await clearSavedPartnerCode();
        throw Exception('Invalid or expired partner code.');
      }

      final data = codeDoc.data()!;
      final ownerUid = data['ownerUid'] as String;
      final fallbackName = data['ownerName'] as String? ?? 'Partner';

      final userRef = _firestore.collection('users').doc(ownerUid);
      if (callerUid != null && callerUid != ownerUid) {
        try {
          await userRef.collection('partnerAccess').doc(callerUid).set({
            'code': code,
            'grantedAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // Best-effort grant when strict partnerAccess Firestore rules are deployed.
        }
      }

      final userDoc = await userRef.get();
      final profile = userDoc.exists && userDoc.data() != null
          ? UserProfile.fromJson(userDoc.data()!)
          : null;

      final cyclesSnap = await userRef
          .collection('cycles')
          .orderBy('startDate', descending: true)
          .limit(10)
          .get();
      final cycles =
          cyclesSnap.docs.map((d) => CycleEntry.fromJson(d.data())).toList();

      final workoutsSnap = await userRef
          .collection('workouts')
          .orderBy('date', descending: true)
          .limit(15)
          .get();
      final workouts =
          workoutsSnap.docs.map((d) => Workout.fromJson(d.data())).toList();

      final mealsSnap = await userRef
          .collection('meals')
          .orderBy('date', descending: true)
          .limit(20)
          .get();
      final meals =
          mealsSnap.docs.map((d) => MealEntry.fromJson(d.data())).toList();

      final weightsSnap = await userRef
          .collection('weights')
          .orderBy('date', descending: true)
          .limit(14)
          .get();
      final weights =
          weightsSnap.docs.map((d) => WeightEntry.fromJson(d.data())).toList();

      final lifestyleSnap =
          await userRef.collection('lifestyle').limit(14).get();
      final lifestyleLogs = lifestyleSnap.docs
          .map((d) => LifestyleEntry.fromJson(d.data()))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      await savePartnerCode(code);

      return PartnerSnapshot(
        ownerName:
            profile?.name.isNotEmpty == true ? profile!.name : fallbackName,
        profile: profile,
        prediction: CyclePredictor.analyze(
          cycles,
          fallbackCycleLength: profile?.averageCycleLength ?? 30,
        ),
        cycles: cycles,
        workouts: workouts,
        meals: meals,
        weights: weights,
        lifestyleLogs: lifestyleLogs,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          'Firestore denied Partner View access. Publish firestore.rules and enable Anonymous Auth in Firebase Console.',
        );
      }
      throw Exception(e.message ?? 'Could not load Partner View.');
    }
  }
}
