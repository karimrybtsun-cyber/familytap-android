import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/family_task.dart';
import 'firestore_task_sync.dart';
import 'firebase_bootstrap.dart';

/// Local-first task store. UI updates synchronously; SQLite persists changes.
class TaskStore extends ChangeNotifier {
  TaskStore();

  Database? _database;
  final List<FamilyTask> _tasks = [];
  bool _ready = false;
  String? _activeFamilyId;
  StreamSubscription<List<FamilyTask>>? _remoteSubscription;
  FirestoreTaskSync? _remote;
  FirestoreTaskSync get _remoteSync => _remote ??= FirestoreTaskSync();
  bool _applyingRemote = false;
  bool _hasLinkedFamilyBefore = false;
  String? get activeFamilyId => _activeFamilyId;

  bool get isReady => _ready;
  List<FamilyTask> get tasks => List.unmodifiable(_tasks);

  Future<void> initialize() async {
    if (_ready) return;
    final dbPath = await getDatabasesPath();
    _database = await openDatabase(
      p.join(dbPath, 'familytap.db'),
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE tasks (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            author TEXT NOT NULL,
            assignee TEXT NOT NULL,
            created_at TEXT NOT NULL,
            due_at TEXT,
            status TEXT NOT NULL,
            repeat_rule TEXT NOT NULL DEFAULT 'none'
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute("ALTER TABLE tasks ADD COLUMN repeat_rule TEXT NOT NULL DEFAULT 'none'");
        }
      },
    );

    final rows = await _database!.query('tasks', orderBy: 'created_at DESC');
    _tasks
      ..clear()
      ..addAll(rows.map(FamilyTask.fromMap));


    final prefs = await SharedPreferences.getInstance();
    _activeFamilyId = prefs.getString('active_family_id');
    _hasLinkedFamilyBefore = prefs.getBool('has_linked_family_before') ?? (_activeFamilyId != null);
    _ready = true;
    if (_activeFamilyId != null && FirebaseBootstrap.isInitialized && FirebaseAuth.instance.currentUser != null) {
      try {
        await _connectRemote(_activeFamilyId!, migrateLocal: true);
      } catch (error) {
        debugPrint('Could not restore active family sync: $error');
      }
    }
    notifyListeners();
  }


  Future<void> selectFamily(String? familyId) async {
    final previousFamilyId = _activeFamilyId;
    _activeFamilyId = familyId;
    final prefs = await SharedPreferences.getInstance();
    if (familyId == null) {
      await prefs.remove('active_family_id');
      await _remoteSubscription?.cancel();
      _remoteSubscription = null;
    } else {
      if (!FirebaseBootstrap.isInitialized || FirebaseAuth.instance.currentUser == null) {
        throw StateError('Сначала войдите через Google.');
      }
      await prefs.setString('active_family_id', familyId);
      final migrateLocal = !_hasLinkedFamilyBefore || previousFamilyId == familyId;
      _hasLinkedFamilyBefore = true;
      await prefs.setBool('has_linked_family_before', true);
      await _connectRemote(familyId, migrateLocal: migrateLocal);
    }
    notifyListeners();
  }

  Future<void> _connectRemote(String familyId, {required bool migrateLocal}) async {
    await _remoteSubscription?.cancel();
    try {
      final remoteTasks = await _remoteSync.fetchTasks(familyId);
      if (remoteTasks.isEmpty && _tasks.isNotEmpty && migrateLocal) {
        // First connection: preserve existing local tasks by uploading them.
        await _remoteSync.putTasks(familyId, List<FamilyTask>.from(_tasks));
      } else if (remoteTasks.isNotEmpty) {
        // Merge local-only records into the shared family before rendering it.
        final remoteIds = remoteTasks.map((task) => task.id).toSet();
        final localOnly = _tasks.where((task) => !remoteIds.contains(task.id)).toList();
        if (localOnly.isNotEmpty) await _remoteSync.putTasks(familyId, localOnly);
        await _replaceLocal([...remoteTasks, ...localOnly]);
      } else if (remoteTasks.isEmpty && !migrateLocal) {
        await _replaceLocal([]);
      }
      _remoteSubscription = _remoteSync.watchTasks(familyId).listen((tasks) {
        if (_activeFamilyId != familyId) return;
        _replaceLocal(tasks);
      }, onError: (Object error) {
        debugPrint('Family task sync stream failed: $error');
      });
    } catch (error) {
      debugPrint('Family task sync unavailable: $error');
      rethrow;
    }
  }

  Future<void> _replaceLocal(List<FamilyTask> tasks) async {
    final database = _database;
    if (database == null) return;
    _applyingRemote = true;
    try {
      await database.transaction((txn) async {
        await txn.delete('tasks');
        for (final task in tasks) {
          await txn.insert('tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
      _tasks
        ..clear()
        ..addAll(tasks..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
      notifyListeners();
    } finally {
      _applyingRemote = false;
    }
  }

  Future<void> _pushTask(FamilyTask task) async {
    final familyId = _activeFamilyId;
    if (_applyingRemote || familyId == null || !FirebaseBootstrap.isInitialized || FirebaseAuth.instance.currentUser == null) return;
    try {
      await _remoteSync.putTask(familyId, task);
    } catch (error) {
      debugPrint('Could not sync task ${task.id}: $error');
    }
  }

  Future<void> _pushDelete(String taskId) async {
    final familyId = _activeFamilyId;
    if (_applyingRemote || familyId == null || !FirebaseBootstrap.isInitialized || FirebaseAuth.instance.currentUser == null) return;
    try {
      await _remoteSync.deleteTask(familyId, taskId);
    } catch (error) {
      debugPrint('Could not delete remote task $taskId: $error');
    }
  }

  Future<void> add({
    required String title,
    required String author,
    required String assignee,
    DateTime? dueAt,
    RepeatRule repeatRule = RepeatRule.none,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;

    final task = FamilyTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: cleanTitle,
      author: author,
      assignee: assignee,
      createdAt: DateTime.now(),
      dueAt: dueAt,
      repeatRule: repeatRule,
    );

    _tasks.insert(0, task);
    notifyListeners(); // Immediate feedback; disk write happens afterwards.
    try {
      await _database?.insert('tasks', task.toMap());
      await _pushTask(task);
    } catch (_) {
      _tasks.removeWhere((item) => item.id == task.id);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> update(FamilyTask updated) async {
    final index = _tasks.indexWhere((task) => task.id == updated.id);
    if (index < 0 || updated.title.trim().isEmpty) return;
    final previous = _tasks[index];
    final clean = updated.copyWith(title: updated.title.trim());
    _tasks[index] = clean;
    notifyListeners();
    try {
      await _database?.update('tasks', clean.toMap(), where: 'id = ?', whereArgs: [clean.id]);
      await _pushTask(clean);
    } catch (_) {
      _tasks[index] = previous;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> delete(String id) async {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index < 0) return;
    final removed = _tasks.removeAt(index);
    notifyListeners();
    try {
      await _database?.delete('tasks', where: 'id = ?', whereArgs: [id]);
      await _pushDelete(id);
    } catch (_) {
      final restoreIndex = index > _tasks.length ? _tasks.length : index;
      _tasks.insert(restoreIndex, removed);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleCompleted(String id) async {
    final index = _tasks.indexWhere((task) => task.id == id);
    if (index < 0) return;

    final previous = _tasks[index];
    final completing = previous.status == TaskStatus.pending;
    final updated = previous.copyWith(
      status: completing ? TaskStatus.completed : TaskStatus.pending,
    );

    // Повторяющиеся задачи: выполнение создаёт следующее вхождение,
    // отмена выполнения — убирает его, чтобы не плодить дубли.
    FamilyTask? nextTask;
    FamilyTask? removedSpawned;
    final nextDueAt = previous.nextOccurrence();
    if (nextDueAt != null) {
      final spawnedId = '${previous.id}_${nextDueAt.microsecondsSinceEpoch}';
      if (completing) {
        if (!_tasks.any((task) => task.id == spawnedId)) {
          nextTask = FamilyTask(
            id: spawnedId,
            title: previous.title,
            author: previous.author,
            assignee: previous.assignee,
            createdAt: DateTime.now(),
            dueAt: nextDueAt,
            repeatRule: previous.repeatRule,
          );
        }
      } else {
        final spawnedIndex = _tasks.indexWhere((task) => task.id == spawnedId);
        if (spawnedIndex >= 0 && _tasks[spawnedIndex].status == TaskStatus.pending) {
          removedSpawned = _tasks[spawnedIndex];
        }
      }
    }

    _tasks[index] = updated;
    if (nextTask != null) _tasks.insert(0, nextTask);
    if (removedSpawned != null) {
      final rid = removedSpawned.id;
      _tasks.removeWhere((task) => task.id == rid);
    }
    notifyListeners(); // UI реагирует в том же кадре.

    try {
      final database = _database;
      if (database != null) {
        await database.transaction((txn) async {
          await txn.update(
            'tasks',
            {'status': updated.status.name},
            where: 'id = ?',
            whereArgs: [id],
          );
          if (nextTask != null) {
            await txn.insert('tasks', nextTask.toMap());
          }
          if (removedSpawned != null) {
            await txn.delete('tasks', where: 'id = ?', whereArgs: [removedSpawned.id]);
          }
        });
      }
      await _pushTask(updated);
      if (nextTask != null) await _pushTask(nextTask);
      if (removedSpawned != null) await _pushDelete(removedSpawned.id);
    } catch (_) {
      final currentIndex = _tasks.indexWhere((task) => task.id == id);
      if (currentIndex >= 0) _tasks[currentIndex] = previous;
      if (nextTask != null) {
        final nid = nextTask.id;
        _tasks.removeWhere((task) => task.id == nid);
      }
      if (removedSpawned != null && !_tasks.any((task) => task.id == removedSpawned!.id)) {
        _tasks.insert(0, removedSpawned);
      }
      notifyListeners();
      rethrow;
    }
  }

  @override
  void dispose() {
    _remoteSubscription?.cancel();
    final database = _database;
    if (database != null) unawaited(database.close());
    super.dispose();
  }
}
