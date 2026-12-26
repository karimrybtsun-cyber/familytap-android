import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FamilySummary {
  const FamilySummary({required this.id, required this.name, required this.role});
  final String id;
  final String name;
  final String role;
}

/// Firestore-backed family spaces and one-time invitation codes.
/// All membership changes are committed atomically with invite redemption.
class FamilyRepository {
  FamilyRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final Random _random = Random.secure();

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Сначала войдите через Google.');
    return uid;
  }

  Future<String> createFamily({required String name, required String memberName}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Укажите название семьи.');
    final user = _auth.currentUser;
    if (user == null) throw StateError('Сначала войдите через Google.');

    final family = _db.collection('families').doc();
    final member = family.collection('members').doc(user.uid);
    final batch = _db.batch();
    batch.set(family, {
      'name': cleanName,
      'ownerId': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(member, {
      'uid': user.uid,
      'email': user.email,
      'photoUrl': user.photoURL,
      'displayName': memberName.trim().isEmpty ? 'Организатор' : memberName.trim(),
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('users').doc(user.uid).collection('families').doc(family.id), {
      'familyId': family.id,
      'name': cleanName,
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return family.id;
  }

  Future<String> createInvite(String familyId, {Duration validity = const Duration(hours: 24)}) async {
    if (validity < const Duration(minutes: 1) || validity > const Duration(days: 7)) {
      throw ArgumentError('Срок приглашения должен быть от 1 минуты до 7 дней.');
    }
    final uid = _uid;
    final family = _db.collection('families').doc(familyId);
    final member = await family.collection('members').doc(uid).get();
    if (!member.exists) throw StateError('Вы не состоите в этой семье.');

    final familySnapshot = await family.get();
    final familyName = familySnapshot.data()?['name'] as String? ?? 'Семья';

    final expiresAt = Timestamp.fromDate(DateTime.now().add(validity));
    for (var attempt = 0; attempt < 8; attempt++) {
      final code = List.generate(10, (_) => _alphabet[_random.nextInt(_alphabet.length)]).join();
      final invite = _db.collection('familyInvites').doc(code);
      final created = await _db.runTransaction<bool>((transaction) async {
        final existing = await transaction.get(invite);
        if (existing.exists) return false;
        transaction.set(invite, {
          'familyId': familyId,
          'familyName': familyName,
          'createdBy': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'expiresAt': expiresAt,
          'consumedBy': null,
          'consumedAt': null,
        });
        return true;
      });
      if (created) return code;
    }
    throw StateError('Не удалось создать уникальное приглашение. Повторите попытку.');
  }

  Future<String> joinWithInvite(String rawCode, {required String memberName}) async {
    final uid = _uid;
    final code = rawCode.trim().toUpperCase();
    if (code.length != 10 || code.split('').any((c) => !_alphabet.contains(c))) {
      throw const FormatException('Проверьте код приглашения.');
    }

    final inviteRef = _db.collection('familyInvites').doc(code);
    return _db.runTransaction<String>((transaction) async {
      final inviteSnapshot = await transaction.get(inviteRef);
      final data = inviteSnapshot.data();
      if (!inviteSnapshot.exists || data == null) {
        throw StateError('Приглашение не найдено.');
      }
      if (data['consumedBy'] != null) throw StateError('Это приглашение уже использовано.');
      final expiresAt = data['expiresAt'] as Timestamp?;
      if (expiresAt == null || !expiresAt.toDate().isAfter(DateTime.now())) {
        throw StateError('Срок действия приглашения истёк.');
      }

      final familyId = data['familyId'] as String;
      final familyRef = _db.collection('families').doc(familyId);
      final familyName = data['familyName'] as String? ?? 'Семья';
      final memberRef = familyRef.collection('members').doc(uid);
      final existingMember = await transaction.get(memberRef);
      if (existingMember.exists) throw StateError('Вы уже состоите в этой семье.');

      transaction.set(memberRef, {
        'uid': uid,
        'email': _auth.currentUser?.email,
        'photoUrl': _auth.currentUser?.photoURL,
        'displayName': memberName.trim().isEmpty ? 'Участник' : memberName.trim(),
        'role': 'member',
        'inviteCode': code,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(_db.collection('users').doc(uid).collection('families').doc(familyId), {
        'familyId': familyId,
        'name': familyName,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(inviteRef, {
        'consumedBy': uid,
        'consumedAt': FieldValue.serverTimestamp(),
      });
      return familyId;
    });
  }

  Stream<List<FamilySummary>> watchMyFamilies() {
    final uid = _uid;
    return _db.collection('users').doc(uid).collection('families')
        .orderBy('joinedAt')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => FamilySummary(
              id: doc.id,
              name: doc.data()['name'] as String? ?? 'Семья',
              role: doc.data()['role'] as String? ?? 'member',
            )).toList());
  }

  Stream<List<Map<String, dynamic>>> watchMembers(String familyId) => _db
      .collection('families')
      .doc(familyId)
      .collection('members')
      .orderBy('joinedAt')
      .snapshots()
      .map((snapshot) => snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList());
}
