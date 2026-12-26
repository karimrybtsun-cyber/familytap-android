import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/family_task.dart';

/// Real-time task stream and writes for one selected family.
/// Each recurring occurrence has its own stable document ID.
class FirestoreTaskSync {
  FirestoreTaskSync({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _tasks(String familyId) =>
      _db.collection('families').doc(familyId).collection('tasks');

  void _requireMember() {
    if (_auth.currentUser == null) throw StateError('Сначала войдите через Google.');
  }

  Stream<List<FamilyTask>> watchTasks(String familyId) {
    _requireMember();
    return _tasks(familyId).orderBy('created_at', descending: true).snapshots().map(
      (snapshot) => snapshot.docs.map((doc) => FamilyTask.fromMap(doc.data())).toList(),
    );
  }

  Future<List<FamilyTask>> fetchTasks(String familyId) async {
    _requireMember();
    final snapshot = await _tasks(familyId).orderBy('created_at', descending: true).get();
    return snapshot.docs.map((doc) => FamilyTask.fromMap(doc.data())).toList();
  }

  Future<void> putTask(String familyId, FamilyTask task) async {
    _requireMember();
    await _tasks(familyId).doc(task.id).set(task.toMap());
  }

  Future<void> putTasks(String familyId, List<FamilyTask> tasks) async {
    _requireMember();
    // Firestore batches are limited to 500 writes. Chunk conservatively.
    for (var start = 0; start < tasks.length; start += 400) {
      final batch = _db.batch();
      for (final task in tasks.skip(start).take(400)) {
        batch.set(_tasks(familyId).doc(task.id), task.toMap());
      }
      await batch.commit();
    }
  }

  Future<void> deleteTask(String familyId, String taskId) async {
    _requireMember();
    await _tasks(familyId).doc(taskId).delete();
  }
}
