import 'package:flutter_test/flutter_test.dart';
import 'package:familytap/models/family_task.dart';

void main() {
  group('FamilyTask persistence mapping', () {
    test('round trips a task with a due date', () {
      final task = FamilyTask(
        id: 'task-1',
        title: 'Купить молоко',
        author: 'Карим',
        assignee: 'Мама',
        createdAt: DateTime(2026, 12, 24, 9, 15),
        dueAt: DateTime(2026, 12, 25, 10, 30),
        status: TaskStatus.completed,
      );

      final restored = FamilyTask.fromMap(task.toMap());

      expect(restored.id, task.id);
      expect(restored.title, task.title);
      expect(restored.author, task.author);
      expect(restored.assignee, task.assignee);
      expect(restored.createdAt, task.createdAt);
      expect(restored.dueAt, task.dueAt);
      expect(restored.status, TaskStatus.completed);
    });

    test('unknown stored status safely defaults to pending', () {
      final restored = FamilyTask.fromMap({
        'id': 'task-2',
        'title': 'Тест',
        'author': 'Карим',
        'assignee': 'Не назначен',
        'created_at': '2026-12-24T09:00:00.000',
        'due_at': null,
        'status': 'unexpected',
      });

      expect(restored.status, TaskStatus.pending);
      expect(restored.dueAt, isNull);
    });
  });

  group('Recurring task dates', () {
    test('daily repeat advances by one day', () {
      final task = FamilyTask(
        id: 'daily', title: 'Полить цветы', author: 'Мама',
        assignee: 'Мама', createdAt: DateTime(2026, 12, 24),
        dueAt: DateTime(2026, 12, 24, 9), repeatRule: RepeatRule.daily,
      );
      expect(task.nextOccurrence(), DateTime(2026, 12, 25, 9));
    });

    test('monthly repeat clamps to the last day of shorter month', () {
      final task = FamilyTask(
        id: 'monthly', title: 'Оплатить интернет', author: 'Карим',
        assignee: 'Карим', createdAt: DateTime(2027, 1, 31),
        dueAt: DateTime(2027, 1, 31, 18, 30), repeatRule: RepeatRule.monthly,
      );
      expect(task.nextOccurrence(), DateTime(2027, 2, 28, 18, 30));
    });

    test('repeat rule is preserved by database mapping', () {
      final task = FamilyTask(
        id: 'weekly', title: 'Вынести мусор', author: 'Папа',
        assignee: 'Папа', createdAt: DateTime(2026, 12, 24),
        dueAt: DateTime(2026, 12, 25, 20), repeatRule: RepeatRule.weekly,
      );
      final mapped = task.toMap();
      expect(mapped['repeat_rule'], 'weekly');
      final restored = FamilyTask.fromMap(mapped);
      expect(restored.repeatRule, RepeatRule.weekly);
      expect(restored.toMap()['repeat_rule'], 'weekly');
    });

    test('legacy rows without repeat_rule default to none', () {
      final restored = FamilyTask.fromMap({
        'id': 'legacy',
        'title': 'Старая задача',
        'author': 'Карим',
        'assignee': 'Карим',
        'created_at': '2026-12-24T09:00:00.000',
        'due_at': null,
        'status': 'pending',
      });
      expect(restored.repeatRule, RepeatRule.none);
    });
  });

}
