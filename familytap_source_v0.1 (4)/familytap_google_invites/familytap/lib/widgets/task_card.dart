import 'package:flutter/material.dart';

import '../models/family_task.dart';
import '../theme/app_theme.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, required this.onToggle, required this.onDelete, required this.onEdit});

  final FamilyTask task;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  String _timeLabel() {
    final due = task.dueAt;
    if (due == null) return 'Без времени';
    final hour = due.hour.toString().padLeft(2, '0');
    final minute = due.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _repeatLabel(RepeatRule rule) => switch (rule) {
        RepeatRule.none => '',
        RepeatRule.daily => 'ежедневно',
        RepeatRule.weekly => 'еженедельно',
        RepeatRule.monthly => 'ежемесячно',
      };

  @override
  Widget build(BuildContext context) {
    final completed = task.status == TaskStatus.completed;
    final colors = Theme.of(context).colorScheme;
    final primaryText = colors.onSurface;
    final secondaryText = colors.onSurfaceVariant;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            IconButton(
              onPressed: onToggle,
              tooltip: completed ? 'Вернуть в активные' : 'Отметить выполненной',
              icon: Icon(
                completed ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: completed ? AppColors.success : colors.primary,
                size: 25,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      color: completed ? secondaryText : primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: completed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${task.assignee} · добавил(а) ${task.author}${task.repeatRule == RepeatRule.none ? '' : ' · ${_repeatLabel(task.repeatRule)}'}',
                    style: TextStyle(color: secondaryText, fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onEdit,
              tooltip: 'Изменить задачу',
              icon: Icon(Icons.edit_outlined, color: secondaryText, size: 19),
            ),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Удалить задачу',
              icon: Icon(Icons.delete_outline_rounded, color: secondaryText, size: 20),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_timeLabel(), style: TextStyle(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
