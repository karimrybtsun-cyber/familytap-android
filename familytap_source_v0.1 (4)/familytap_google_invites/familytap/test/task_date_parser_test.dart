import 'package:flutter_test/flutter_test.dart';
import 'package:familytap/services/task_date_parser.dart';
import 'package:familytap/models/family_task.dart';

void main() {
  group('TaskDateParser', () {
    final parser = TaskDateParser();
    final now = DateTime(2026, 12, 23, 9, 0);

    test('parses tomorrow and explicit time', () {
      final result = parser.parse('Купить молоко завтра в 10:30', now: now);
      expect(result.text, 'Купить молоко');
      expect(result.dateTime, DateTime(2026, 12, 24, 10, 30));
    });

    test('does not invent time when no explicit time exists', () {
      final result = parser.parse('Купить хлеб завтра', now: now);
      expect(result.text, 'Купить хлеб завтра');
      expect(result.dateTime, isNull);
    });


    test('parses a short hour without minutes when a date is stated', () {
      final result = parser.parse('Купить молоко завтра в 10', now: now);
      expect(result.text, 'Купить молоко');
      expect(result.dateTime, DateTime(2026, 12, 24, 10));
    });

    test('does not assign a date to a bare clock time', () {
      final result = parser.parse('Позвонить в 10', now: now);
      expect(result.text, 'Позвонить');
      expect(result.dateTime, isNull);
    });

    test('parses relative hours in Russian words', () {
      final result = parser.parse('Проверить духовку через два часа', now: now);
      expect(result.text, 'Проверить духовку');
      expect(result.dateTime, DateTime(2026, 12, 23, 11));
    });

    test('parses one hour from now', () {
      final result = parser.parse('Проверить духовку через час', now: now);
      expect(result.text, 'Проверить духовку');
      expect(result.dateTime, DateTime(2026, 12, 23, 10));
    });

    test('parses a weekly weekday recurrence', () {
      final result = parser.parse('Уборка каждую субботу', now: now);
      expect(result.text, 'Уборка');
      expect(result.repeatRule, RepeatRule.weekly);
      expect(result.dateTime, DateTime(2026, 12, 26, 9));
    });

    test('supports day after tomorrow', () {
      final result = parser.parse('Позвонить послезавтра в 08:15', now: now);
      expect(result.dateTime, DateTime(2026, 12, 25, 8, 15));
    });

    test('parses time followed by punctuation', () {
      final result = parser.parse('Встреча завтра в 10:30, не опаздывать', now: now);
      expect(result.text, 'Встреча, не опаздывать');
      expect(result.dateTime, DateTime(2026, 12, 24, 10, 30));
    });

    test('parses a clock time before punctuation without a preposition', () {
      final result = parser.parse('Встреча завтра 10:30, не опаздывать', now: now);
      expect(result.text, 'Встреча, не опаздывать');
      expect(result.dateTime, DateTime(2026, 12, 24, 10, 30));
    });

    test('parses a one-time weekday with explicit time', () {
      final result = parser.parse('Тренировка в пятницу в 18:30', now: now);
      expect(result.text, 'Тренировка');
      expect(result.dateTime, DateTime(2026, 12, 25, 18, 30));
    });

    test('does not silently assign a time to a weekday without one', () {
      final result = parser.parse('Встреча в пятницу', now: now);
      expect(result.text, 'Встреча в пятницу');
      expect(result.dateTime, isNull);
    });

    test('does not parse an invalid hour', () {
      final result = parser.parse('Позвонить завтра в 25:90', now: now);
      expect(result.dateTime, isNull);
      expect(result.text, 'Позвонить завтра в 25:90');
    });
  });
}
