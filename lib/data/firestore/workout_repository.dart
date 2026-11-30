import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/workout.dart';

/// Handles reading and writing [Workout] records in Cloud Firestore.
class WorkoutRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  WorkoutRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _workoutsRef {
    final uid = _userId;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('workouts');
  }

  /// Streams workouts ordered newest-first, or returns empty stream if signed out.
  Stream<List<Workout>> watchWorkouts() {
    final ref = _workoutsRef;
    if (ref == null) return Stream.value(const []);
    return ref
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Workout.fromJson(d.data())).toList());
  }

  /// Fetches all workouts ordered newest-first.
  Future<List<Workout>> fetchWorkouts() async {
    final ref = _workoutsRef;
    if (ref == null) return const [];
    final snap = await ref.orderBy('date', descending: true).get();
    return snap.docs.map((d) => Workout.fromJson(d.data())).toList();
  }

  /// Creates or updates a [Workout] in Firestore.
  Future<void> saveWorkout(Workout workout) async {
    final ref = _workoutsRef;
    if (ref == null) return;
    await ref.doc(workout.id).set(workout.toJson(), SetOptions(merge: true));
  }

  /// Deletes a workout by [workoutId].
  Future<void> deleteWorkout(String workoutId) async {
    final ref = _workoutsRef;
    if (ref == null) return;
    await ref.doc(workoutId).delete();
  }
}
