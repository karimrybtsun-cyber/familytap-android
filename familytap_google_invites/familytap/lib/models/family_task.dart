enum TaskStatus { pending, completed }

enum RepeatRule { none, daily, weekly, monthly }

class FamilyTask {
  const FamilyTask({
    required this.id,
    required this.title,
    required this.author,
    required this.assignee,
    required this.createdAt,
    this.dueAt,
    this.status = TaskStatus.pending,
    this.repeatRule = RepeatRule.none,
  });

  final String id;
  final String title;
  final String author;
  final String assignee;
  final DateTime createdAt;
  final DateTime? dueAt;
  final TaskStatus status;
  final RepeatRule repeatRule;

  FamilyTask copyWith({TaskStatus? status, DateTime? dueAt, String? title, String? assignee}) => FamilyTask(
        id: id,
        title: title ?? this.title,
        author: author,
        assignee: assignee ?? this.assignee,
        createdAt: createdAt,
        dueAt: dueAt ?? this.dueAt,
        status: status ?? this.status,
        repeatRule: repeatRule,
      );

  DateTime? nextOccurrence() {
    final current = dueAt;
    if (current == null || repeatRule == RepeatRule.none) return null;
    switch (repeatRule) {
      case RepeatRule.none:
        return null;
      case RepeatRule.daily:
        return current.add(const Duration(days: 1));
      case RepeatRule.weekly:
        return current.add(const Duration(days: 7));
      case RepeatRule.monthly:
        final nextMonth = DateTime(current.year, current.month + 1, 1);
        final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
        return DateTime(nextMonth.year, nextMonth.month,
            current.day > lastDay ? lastDay : current.day,
            current.hour, current.minute);
    }
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'author': author,
        'assignee': assignee,
        'created_at': createdAt.toIso8601String(),
        'due_at': dueAt?.toIso8601String(),
        'status': status.name,
        'repeat_rule': repeatRule.name,
      };

  factory FamilyTask.fromMap(Map<String, Object?> map) {
    final storedRepeatRule = map['repeat_rule'];
    final repeatRule = RepeatRule.values.firstWhere(
      (value) => value.name == storedRepeatRule,
      orElse: () => RepeatRule.none,
    );

    return FamilyTask(
        id: map['id']! as String,
        title: map['title']! as String,
        author: map['author']! as String,
        assignee: map['assignee']! as String,
        createdAt: DateTime.parse(map['created_at']! as String),
        dueAt: map['due_at'] == null
            ? null
            : DateTime.parse(map['due_at']! as String),
        status: TaskStatus.values.firstWhere(
          (value) => value.name == map['status'],
          orElse: () => TaskStatus.pending,
        ),
        repeatRule: repeatRule,
      );
  }
}
