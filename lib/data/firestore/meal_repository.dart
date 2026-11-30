import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/meal_entry.dart';

/// Handles reading and writing [MealEntry] records in Cloud Firestore.
class MealRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  MealRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _mealsRef {
    final uid = _userId;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('meals');
  }

  /// Streams meals ordered newest-first, or returns empty stream if signed out.
  Stream<List<MealEntry>> watchMeals() {
    final ref = _mealsRef;
    if (ref == null) return Stream.value(const []);
    return ref
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => MealEntry.fromJson(d.data())).toList());
  }

  /// Fetches all meals ordered newest-first.
  Future<List<MealEntry>> fetchMeals() async {
    final ref = _mealsRef;
    if (ref == null) return const [];
    final snap = await ref.orderBy('date', descending: true).get();
    return snap.docs.map((d) => MealEntry.fromJson(d.data())).toList();
  }

  /// Saves or updates a [MealEntry] in Firestore.
  Future<void> saveMeal(MealEntry meal) async {
    final ref = _mealsRef;
    if (ref == null) return;
    await ref.doc(meal.id).set(meal.toJson(), SetOptions(merge: true));
  }

  /// Deletes a meal by [mealId].
  Future<void> deleteMeal(String mealId) async {
    final ref = _mealsRef;
    if (ref == null) return;
    await ref.doc(mealId).delete();
  }
}
