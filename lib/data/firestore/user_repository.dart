import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/user_profile.dart';

/// Reads and writes [UserProfile] in Firestore at `users/{uid}`.
class UserRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  UserRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? get currentUid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>>? _docRef(String uid) =>
      _firestore.collection('users').doc(uid);

  /// Streams the profile for [uid] in real time across devices.
  Stream<UserProfile?> watchProfile(String uid) {
    final ref = _docRef(uid);
    if (ref == null) return Stream.value(null);
    return ref.snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserProfile.fromJson(doc.data()!);
    });
  }

  /// Fetches the profile for [uid], or null if not yet created.
  Future<UserProfile?> fetchProfile(String uid) async {
    final doc = await _docRef(uid)?.get();
    if (doc == null || !doc.exists || doc.data() == null) {
      return null;
    }
    return UserProfile.fromJson(doc.data()!);
  }

  /// Creates or updates [profile] in Firestore.
  Future<void> saveProfile(UserProfile profile) async {
    await _docRef(profile.id)?.set(profile.toJson(), SetOptions(merge: true));
  }
}
