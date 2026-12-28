import '../models/family_task.dart';

class ParsedTaskDate {
  const ParsedTaskDate({required this.text, this.dateTime, this.repeatRule = RepeatRule.none});

  final String text;
  final DateTime? dateTime;
  final RepeatRule repeatRule;
}

class TaskDateParser {
  // Keep the two supported forms separate. This avoids ambiguous capture
  // groups in an alternation and does not rely on ASCII word boundaries for
  // the Cyrillic preposition «в».
  static final RegExp _timeWithPrepositionPattern = RegExp(
    r'(?:^|\s)в\s+([01]?\d|2[0-3])(?::([0-5]\d))?(?=$|[\s,.;!?])',
    caseSensitive: false,
  );
  static final RegExp _clockTimePattern = RegExp(
    r'(?:^|\s)([01]?\d|2[0-3]):([0-5]\d)(?=$|[\s,.;!?])',
  );
  static final RegExp _relativeHours = RegExp(
    r'через\s+(\d+|час|один|одна|два|две|три|четыре|пять|шесть|семь|восемь|девять|десять|одиннадцать|двенадцать)\s+час(?:а|ов)?|через\s+час(?=$|[\s,.;!?])',
    caseSensitive: false,
  );
  static const Map<String, int> _hourWords = {'час': 1, 'один': 1, 'одна': 1, 'два': 2, 'две': 2, 'три': 3, 'четыре': 4, 'пять': 5, 'шесть': 6, 'семь': 7, 'восемь': 8, 'девять': 9, 'десять': 10, 'одиннадцать': 11, 'двенадцать': 12};
  static final Map<String, int> _weekdays = {
    'понедельник': DateTime.monday,
    'вторник': DateTime.tuesday,
    'среду': DateTime.wednesday,
    'среда': DateTime.wednesday,
    'четверг': DateTime.thursday,
    'пятницу': DateTime.friday,
    'пятница': DateTime.friday,
    'субботу': DateTime.saturday,
    'суббота': DateTime.saturday,
    'воскресенье': DateTime.sunday,
  };

  ParsedTaskDate parse(String input, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    var result = input.trim();
    if (result.isEmpty) return ParsedTaskDate(text: result);

    var repeatRule = RepeatRule.none;
    DateTime? date;
    int? hour;
    int minute = 0;

    final relative = _relativeHours.firstMatch(result);
    if (relative != null) {
      final rawHours = relative.group(1)?.toLowerCase() ?? 'час';
      final hours = int.tryParse(rawHours) ?? _hourWords[rawHours];
      if (hours != null && hours > 0 && hours <= 24 * 30) {
        final target = reference.add(Duration(hours: hours));
        date = DateTime(target.year, target.month, target.day, target.hour, target.minute);
      }
      result = result.replaceRange(relative.start, relative.end, ' ');
    } else {
      final recurringDay = RegExp(
        r'кажд(?:ый|ую|ое)\s+(понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье)',
        caseSensitive: false,
      ).firstMatch(result);
      if (recurringDay != null) {
        repeatRule = RepeatRule.weekly;
        final weekday = _weekdays[recurringDay.group(1)!.toLowerCase()];
        if (weekday != null) {
          var daysAhead = (weekday - reference.weekday) % 7;
          if (daysAhead == 0) daysAhead = 7;
          final next = reference.add(Duration(days: daysAhead));
          date = DateTime(next.year, next.month, next.day, 9);
        }
        result = result.replaceRange(recurringDay.start, recurringDay.end, ' ');
      } else if (RegExp(r'каждый\s+день|ежедневно', caseSensitive: false).hasMatch(result)) {
        repeatRule = RepeatRule.daily;
        date = DateTime(reference.year, reference.month, reference.day, 9);
        result = result.replaceAll(RegExp(r'каждый\s+день|ежедневно', caseSensitive: false), ' ');
      }

      final dayPatterns = <RegExp, int>{
        RegExp(r'послезавтра', caseSensitive: false): 2,
        RegExp(r'завтра', caseSensitive: false): 1,
        RegExp(r'сегодня', caseSensitive: false): 0,
      };
      for (final entry in dayPatterns.entries) {
        final match = entry.key.firstMatch(result);
        if (match != null) {
          final d = reference.add(Duration(days: entry.value));
          date = DateTime(d.year, d.month, d.day, 9);
          result = result.replaceRange(match.start, match.end, ' ');
          break;
        }
      }

      // A weekday without a recurrence marker is a one-time date.
      // Keep it in the title unless an explicit time is also supplied,
      // matching the parser's no-invented-date/time policy.
      final weekdayMatch = RegExp(
        r'(?:^|\s)в\s+(понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье)(?=$|\s|[,.;!?])',
        caseSensitive: false,
      ).firstMatch(result);
      if (weekdayMatch != null) {
        final weekday = _weekdays[weekdayMatch.group(1)!.toLowerCase()];
        if (weekday != null) {
          var daysAhead = (weekday - reference.weekday) % 7;
          if (daysAhead == 0) daysAhead = 7;
          final next = reference.add(Duration(days: daysAhead));
          date = DateTime(next.year, next.month, next.day, 9);
          result = result.replaceRange(weekdayMatch.start, weekdayMatch.end, ' ');
        }
      }

      final timeMatch = _timeWithPrepositionPattern.firstMatch(result) ??
          _clockTimePattern.firstMatch(result);
      if (timeMatch == null && repeatRule == RepeatRule.none) {
        // A date word without an explicit time is deliberately left in the
        // title: we do not silently assign a default hour or date.
        return ParsedTaskDate(text: input.trim());
      }
      if (timeMatch != null) {
        hour = int.parse(timeMatch.group(1)!);
        minute = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
        result = result.replaceRange(timeMatch.start, timeMatch.end, ' ');
        if (date != null) {
          date = DateTime(date.year, date.month, date.day, hour, minute);
        }
      }
    }

    result = result
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAllMapped(
          RegExp(r'\s+([,.;!?])'),
          (match) => match.group(1)!,
        )
        .replaceAll(RegExp(r'^[,.;:–—-]+|[,.;:–—-]+$'), '')
        .trim();

    // A bare clock time does not imply a date. Never silently schedule it for today.
    return ParsedTaskDate(text: result, dateTime: date, repeatRule: repeatRule);
  }
}
