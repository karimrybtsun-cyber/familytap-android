import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../models/family_task.dart';
import '../services/task_date_parser.dart';
import '../services/task_store.dart';
import 'family_hub_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/task_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final TaskStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _dark = true;
  DateTime _selectedCalendarDate = DateTime.now();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechAvailable = false;
  bool _isListening = false;

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  String _dateLabel() {
    final now = DateTime.now();
    const months = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
    return '${now.day} ${months[now.month - 1]}';
  }

  Future<void> _addTask({String initialText = ''}) async {
    final titleController = TextEditingController(text: initialText);
    final parser = TaskDateParser();
    DateTime? selectedDue;
    RepeatRule repeatRule = RepeatRule.none;
    final draft = await showModalBottomSheet<_TaskDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navyLight,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, refreshSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 24),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Новое семейное дело', style: TextStyle(color: AppColors.champagne, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text('Например: Купить молоко завтра в 10:00', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Что нужно сделать?'),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDue ?? now,
                        firstDate: DateTime(now.year - 1),
                        lastDate: DateTime(now.year + 5),
                      );
                      if (picked != null) {
                        final time = selectedDue;
                        refreshSheet(() => selectedDue = DateTime(
                          picked.year, picked.month, picked.day,
                          time?.hour ?? 9, time?.minute ?? 0,
                        ));
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded),
                    label: Text(selectedDue == null
                        ? 'Выбрать дату'
                        : 'Дата: ${selectedDue!.day.toString().padLeft(2, '0')}.${selectedDue!.month.toString().padLeft(2, '0')}.${selectedDue!.year}'),
                  ),
                  if (selectedDue != null) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.fromDateTime(selectedDue!),
                        );
                        if (picked != null) {
                          refreshSheet(() => selectedDue = DateTime(
                            selectedDue!.year, selectedDue!.month, selectedDue!.day,
                            picked.hour, picked.minute,
                          ));
                        }
                      },
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text('Время: ${selectedDue!.hour.toString().padLeft(2, '0')}:${selectedDue!.minute.toString().padLeft(2, '0')}'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  DropdownButtonFormField<RepeatRule>(
                    initialValue: repeatRule,
                    decoration: const InputDecoration(labelText: 'Повтор задачи'),
                    items: const [
                      DropdownMenuItem(value: RepeatRule.none, child: Text('Не повторять')),
                      DropdownMenuItem(value: RepeatRule.daily, child: Text('Каждый день')),
                      DropdownMenuItem(value: RepeatRule.weekly, child: Text('Каждую неделю')),
                      DropdownMenuItem(value: RepeatRule.monthly, child: Text('Каждый месяц')),
                    ],
                    onChanged: (value) => refreshSheet(() {
                      repeatRule = value ?? RepeatRule.none;
                      if (repeatRule != RepeatRule.none && selectedDue == null) {
                        final now = DateTime.now();
                        selectedDue = DateTime(now.year, now.month, now.day, 9);
                      }
                    }),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.bronze, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15)),
                      onPressed: () => Navigator.pop(sheetContext, _TaskDraft(titleController.text, selectedDue, repeatRule)),
                      child: const Text('Добавить задачу'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || draft == null || draft.title.trim().isEmpty) {
      titleController.dispose();
      return;
    }
    final parsed = parser.parse(draft.title);
    final dueAt = parsed.dateTime ?? draft.dueAt;
    try {
      await widget.store.add(
        title: parsed.text.isEmpty ? draft.title : parsed.text,
        author: 'Я',
        assignee: 'Вся семья',
        dueAt: dueAt,
        repeatRule: parsed.repeatRule != RepeatRule.none ? parsed.repeatRule : draft.repeatRule,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Задача сохранена на устройстве')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось сохранить задачу. Попробуйте ещё раз.')));
      }
    }
    titleController.dispose();
  }

  Future<void> _editTask(FamilyTask task) async {
    final controller = TextEditingController(text: task.title);
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Изменить задачу'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Название задачи'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text), child: const Text('Сохранить')),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.trim().isEmpty) return;
    try {
      await widget.store.update(task.copyWith(title: title));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось изменить задачу. Старое название восстановлено.')),
        );
      }
    }
  }

  Future<void> _deleteTask(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить задачу?'),
        content: const Text('Задача будет удалена из списка и календаря.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.store.delete(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось удалить задачу. Она восстановлена.')),
        );
      }
    }
  }

  Future<void> _toggleTask(String id) async {
    try {
      await widget.store.toggleCompleted(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить изменение. Статус восстановлен.')),
        );
      }
    }
  }

  Future<void> _showVoiceInfo() async {
    StateSetter? refreshSheet;
    try {
      _speechAvailable = await _speech.initialize(
        onStatus: (status) {
          if (mounted) {
            setState(() => _isListening = status == 'listening');
            refreshSheet?.call(() {});
          }
        },
        onError: (error) {
          if (mounted) {
            setState(() => _isListening = false);
            refreshSheet?.call(() {});
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Ошибка распознавания: ${error.errorMsg}')),
            );
          }
        },
      );
      if (!_speechAvailable || !mounted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Распознавание речи недоступно на этом устройстве.')),
          );
        }
        return;
      }

      String recognizedText = '';
      // Recording starts immediately after the single microphone tap.
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: 'ru_RU',
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
        onResult: (result) {
          recognizedText = result.recognizedWords;
          refreshSheet?.call(() {});
        },
      );
      // The speech plugin initialization/listen call is asynchronous. Do not
      // use this State's BuildContext if the screen was disposed meanwhile.
      if (!mounted) return;
      setState(() => _isListening = true);

      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.navyLight,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, refresh) {
            refreshSheet = refresh;
            return Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_isListening ? Icons.graphic_eq_rounded : Icons.mic_none,
                    size: 44, color: AppColors.champagne),
                const SizedBox(height: 12),
                Text(_isListening ? 'Слушаю…' : 'Запись остановлена',
                    style: const TextStyle(color: Colors.white, fontSize: 18,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(recognizedText.isEmpty ? 'Скажите задачу. Например: «Уборка каждую субботу»' : recognizedText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.champagne)),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isListening ? () async {
                        await _speech.stop();
                        if (mounted) setState(() => _isListening = false);
                        refresh(() {});
                      } : () async {
                        await _speech.listen(
                          listenOptions: stt.SpeechListenOptions(
                            localeId: 'ru_RU',
                            listenFor: const Duration(seconds: 30),
                            pauseFor: const Duration(seconds: 4),
                            partialResults: true,
                            cancelOnError: true,
                            listenMode: stt.ListenMode.dictation,
                          ),
                          onResult: (result) {
                            recognizedText = result.recognizedWords;
                            refresh(() {});
                          },
                        );
                        if (mounted) setState(() => _isListening = true);
                        refresh(() {});
                      },
                      icon: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded),
                      label: Text(_isListening ? 'Остановить' : 'Записать ещё'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: recognizedText.trim().isEmpty
                          ? null
                          : () => Navigator.pop(sheetContext),
                      child: const Text('Продолжить'),
                    ),
                  ),
                ]),
              ],
            ),
          );
          },
        ),
      );
      await _speech.stop();
      refreshSheet = null;
      if (mounted) {
        setState(() => _isListening = false);
        if (recognizedText.trim().isNotEmpty) {
          await _addTask(initialText: recognizedText.trim());
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось запустить микрофон: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedTheme(
      data: _dark ? AppTheme.dark : AppTheme.light,
      duration: const Duration(milliseconds: 220),
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(color: AppColors.bronze.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.family_restroom_rounded, color: Theme.of(context).colorScheme.primary, size: 21),
              ),
              const SizedBox(width: 10),
              const Text('FamilyTap', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _dark ? 'Светлая тема' : 'Тёмная тема',
              onPressed: () => setState(() => _dark = !_dark),
              icon: Icon(_dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            ),
            const SizedBox(width: 5),
          ],
        ),
        body: AnimatedBuilder(
          animation: widget.store,
          builder: (context, _) {
            final tasks = widget.store.tasks;
            final pending = tasks.where((task) => task.status == TaskStatus.pending).toList();
            final completed = tasks.where((task) => task.status == TaskStatus.completed).length;
            return _tab == 0
                ? _buildHome(pending, completed)
                : _tab == 1
                    ? _buildCalendar(tasks)
                    : _buildFamily();
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addTask,
          backgroundColor: AppColors.bronze,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Добавить'),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Главная'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Календарь'),
            NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Семья'),
          ],
        ),
      ),
    );
  }

  Widget _buildHome(List<FamilyTask> pending, int completed) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        Text('СЕМЕЙНОЕ ПРОСТРАНСТВО', style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.8)),
        const SizedBox(height: 10),
        const Text('Всё важное — вместе.', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
        const SizedBox(height: 5),
        Text('${widget.store.activeFamilyId == null ? 'Локальные задачи' : 'Общая семья · синхронизация'} · ${_dateLabel()}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 22),
        _voicePanel(),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Ближайшие дела', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${pending.length} активных', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 12),
        if (pending.isEmpty)
          const _EmptyState(message: 'Пока всё спокойно. Добавьте первое дело.')
        else
          ...pending.map((task) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: TaskCard(task: task, onToggle: () => _toggleTask(task.id), onDelete: () => _deleteTask(task.id), onEdit: () => _editTask(task)),
              )),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(child: Text('Выполнено: $completed', style: const TextStyle(fontWeight: FontWeight.w600))),
                const Text('Отличная работа', style: TextStyle(color: AppColors.muted, fontSize: 11)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _voicePanel() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.navyLight, AppColors.blue], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: AppColors.champagne.withValues(alpha: 0.13)),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Добавить голосом', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                SizedBox(height: 5),
                Text('Нажмите на микрофон и произнесите задачу', style: TextStyle(color: Color(0xFFD0D8E0), fontSize: 11)),
              ]),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 58,
              height: 58,
              child: FilledButton(
                onPressed: _isListening ? () => _speech.stop() : _showVoiceInfo,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.bronze,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded, size: 29),
              ),
            ),
          ],
        ),
      );

  Widget _buildCalendar(List<FamilyTask> tasks) {
    final selected = _selectedCalendarDate;
    final dayTasks = tasks.where((task) {
      final due = task.dueAt;
      return due != null && due.year == selected.year &&
          due.month == selected.month && due.day == selected.day;
    }).toList()
      ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    final markedDates = tasks
        .where((task) => task.dueAt != null)
        .map((task) => DateTime(task.dueAt!.year, task.dueAt!.month, task.dueAt!.day))
        .toSet();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('Семейный календарь', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 6),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('Выберите день, чтобы увидеть планы семьи', style: TextStyle(color: AppColors.muted)),
        ),
        const SizedBox(height: 12),
        Card(
          child: CalendarDatePicker(
            initialDate: selected,
            firstDate: DateTime(DateTime.now().year - 2),
            lastDate: DateTime(DateTime.now().year + 5),
            onDateChanged: (date) => setState(() => _selectedCalendarDate = date),
          ),
        ),
        const SizedBox(height: 14),
        Text('${selected.day.toString().padLeft(2, '0')}.${selected.month.toString().padLeft(2, '0')}.${selected.year}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        if (dayTasks.isEmpty)
          const _EmptyState(message: 'На этот день задач нет.')
        else
          ...dayTasks.map((task) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: TaskCard(task: task, onToggle: () => _toggleTask(task.id), onDelete: () => _deleteTask(task.id), onEdit: () => _editTask(task)),
              )),
        const SizedBox(height: 10),
        Text('Всего запланировано дней: ${markedDates.length}',
            style: const TextStyle(color: AppColors.muted, fontSize: 11)),
      ],
    );
  }

  Widget _buildFamily() => FamilyHubScreen(store: widget.store);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [const Icon(Icons.event_available_outlined, color: AppColors.bronze, size: 30), const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))]),
        ),
      );
}

class _TaskDraft {
  const _TaskDraft(this.title, this.dueAt, this.repeatRule);
  final String title;
  final DateTime? dueAt;
  final RepeatRule repeatRule;
}
