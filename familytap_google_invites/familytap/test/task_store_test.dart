import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:familytap/models/family_task.dart';
import 'package:familytap/services/task_store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('TaskStore recurring behaviour', () {
    late TaskStore store;

    setUp(() async {
      final dir = await databaseFactory.getDatabasesPath();
      await databaseFactory.deleteDatabase('$dir/familytap.db');
      store = TaskStore();
      await store.initialize();
    });

    tearDown(() => store.dispose());

    test('completing a daily task spawns exactly one next occurrence', () async {
      await store.add(
        title: 'Полить цветы',
        author: 'Я',
        assignee: 'Вся семья',
        dueAt: DateTime(2026, 12, 24, 9),
        repeatRule: RepeatRule.daily,
      );
      final original = store.tasks.first;
      await store.toggleCompleted(original.id);

      final spawned = store.tasks.where((t) => t.id != original.id).toList();
      expect(spawned.length, 1);
      expect(spawned.first.dueAt, DateTime(2026, 12, 25, 9));
      expect(spawned.first.status, TaskStatus.pending);
    });

    test('undoing completion removes the spawned copy (no duplicates)', () async {
      await store.add(
        title: 'Вынести мусор',
        author: 'Я',
        assignee: 'Вся семья',
        dueAt: DateTime(2026, 12, 24, 20),
        repeatRule: RepeatRule.daily,
      );
      final original = store.tasks.first;
      await store.toggleCompleted(original.id);
      expect(store.tasks.length, 2);

      await store.toggleCompleted(original.id);
      expect(store.tasks.length, 1);
      expect(store.tasks.first.status, TaskStatus.pending);
    });


    test('undoing a later Saturday leaves the previous Saturday completed', () async {
      await store.add(
        title: 'Уборка',
        author: 'Я',
        assignee: 'Вся семья',
        dueAt: DateTime(2026, 12, 19, 9),
        repeatRule: RepeatRule.weekly,
      );
      final firstSaturday = store.tasks.first;
      await store.toggleCompleted(firstSaturday.id);
      final secondSaturday = store.tasks.firstWhere((t) => t.id != firstSaturday.id);
      await store.toggleCompleted(secondSaturday.id);
      final thirdSaturday = store.tasks.firstWhere((t) => t.id != firstSaturday.id && t.id != secondSaturday.id);
      expect(firstSaturday.dueAt, DateTime(2026, 12, 19, 9));
      expect(store.tasks.firstWhere((t) => t.id == firstSaturday.id).status, TaskStatus.completed);
      await store.toggleCompleted(secondSaturday.id);
      expect(store.tasks.firstWhere((t) => t.id == firstSaturday.id).status, TaskStatus.completed);
      expect(store.tasks.firstWhere((t) => t.id == secondSaturday.id).status, TaskStatus.pending);
      expect(store.tasks.any((t) => t.id == thirdSaturday.id), isFalse);
    });

    test('completing twice does not duplicate the next occurrence', () async {
      await store.add(
        title: 'Зарядка',
        author: 'Я',
        assignee: 'Вся семья',
        dueAt: DateTime(2026, 12, 24, 8),
        repeatRule: RepeatRule.daily,
      );
      final original = store.tasks.first;
      await store.toggleCompleted(original.id);
      await store.toggleCompleted(original.id);
      await store.toggleCompleted(original.id);
      expect(store.tasks.length, 2);
    });



    test('updating a task changes its title', () async {
      await store.add(title: 'Старое название', author: 'Я', assignee: 'Вся семья');
      final task = store.tasks.first;
      await store.update(task.copyWith(title: 'Новое название'));
      expect(store.tasks.single.title, 'Новое название');
    });

    test('deleting a task removes it from the in-memory list', () async {
      await store.add(title: 'Удалить меня', author: 'Я', assignee: 'Вся семья');
      final task = store.tasks.first;
      await store.delete(task.id);
      expect(store.tasks, isEmpty);
    });

    test('non-recurring task never spawns copies', () async {
      await store.add(title: 'Купить хлеб', author: 'Я', assignee: 'Вся семья');
      final original = store.tasks.first;
      await store.toggleCompleted(original.id);
      expect(store.tasks.length, 1);
      expect(store.tasks.first.status, TaskStatus.completed);
    });
  });
}
