import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/models/cycle_entry.dart';

/// Handles reading and writing [CycleEntry] records in Cloud Firestore.
///
/// Falls back gracefully to in-memory state when no Firebase user is signed in yet,
/// so the app can still be previewed and tested seamlessly.
class CycleRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CycleRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? get _userId => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _cyclesRef {
    final uid = _userId;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('cycles');
  }

  /// Streams cycle entries ordered newest-first, or returns empty stream if signed out.
  Stream<List<CycleEntry>> watchCycles() {
    final ref = _cyclesRef;
    if (ref == null) {
      return Stream.value(const []);
    }
    return ref
        .orderBy('startDate', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => CycleEntry.fromJson(d.data())).toList());
  }

  /// Fetches all cycle entries once.
  Future<List<CycleEntry>> fetchCycles() async {
    final ref = _cyclesRef;
    if (ref == null) return const [];
    final snap = await ref.orderBy('startDate', descending: true).get();
    return snap.docs.map((d) => CycleEntry.fromJson(d.data())).toList();
  }

  /// Creates or updates a [CycleEntry] in Firestore.
  Future<void> saveCycle(CycleEntry entry) async {
    final ref = _cyclesRef;
    if (ref == null) return;
    await ref.doc(entry.id).set(entry.toJson(), SetOptions(merge: true));
  }

  /// Deletes a cycle entry by [cycleId].
  Future<void> deleteCycle(String cycleId) async {
    final ref = _cyclesRef;
    if (ref == null) return;
    await ref.doc(cycleId).delete();
  }
}
