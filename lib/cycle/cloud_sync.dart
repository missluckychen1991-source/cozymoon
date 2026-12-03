import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/firebase_ready.dart';
import 'cycle_models.dart';
import 'cycle_store.dart';

/// Her private cloud copy in Firestore, at users/{uid}/cycleDays/{yyyy-mm-dd}.
///
/// She signs in anonymously (no email, no name). Firestore rules only let
/// that same account read or write these documents, and nothing is ever
/// shared. Firestore also keeps its own offline cache on the phone.
class FirestoreCycleCloud implements CycleCloud {
  @override
  bool get available => firebaseReady;

  Future<CollectionReference<Map<String, dynamic>>> _days() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('cycleDays');
  }

  @override
  Future<List<DayLog>> fetchAll() async {
    final snap = await (await _days()).get();
    return [
      for (final d in snap.docs)
        if (DayLog.fromJson(d.data()) case final log?) log,
    ];
  }

  @override
  Future<void> put(DayLog log) async =>
      (await _days()).doc(log.key).set(log.toJson());

  @override
  Future<void> remove(String dayKey) async =>
      (await _days()).doc(dayKey).delete();

  @override
  Future<void> deleteEverything() async {
    final days = await _days();
    while (true) {
      final snap = await days.limit(400).get();
      if (snap.docs.isEmpty) break;
      final batch = FirebaseFirestore.instance.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }
}
