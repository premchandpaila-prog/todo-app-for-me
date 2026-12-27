import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import 'event_color_picker.dart';
import 'reminder_picker_sheet.dart';
import 'time_block_editor_sheet.dart';

Future<void> showTaskEditorSheet({
  required BuildContext context,
  required VesperStore store,
  TodoTask? existingTask,
  DateTime? initialDueDate,
  String? initialCategoryId,
  ValueChanged<TodoTask>? onStartFocus,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TaskEditorSheet(
      store: store,
      existingTask: existingTask,
      initialDueDate: initialDueDate,
      initialCategoryId: initialCategoryId,
      onStartFocus: onStartFocus,
    ),
  );
}

class _TaskEditorSheet extends StatefulWidget {
  const _TaskEditorSheet({
    required this.store,
    this.existingTask,
    this.initialDueDate,
    this.initialCategoryId,
    this.onStartFocus,
  });

  final VesperStore store;
  final TodoTask? existingTask;
  final DateTime? initialDueDate;
  final String? initialCategoryId;
  final ValueChanged<TodoTask>? onStartFocus;

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> {
  final _uuid = const Uuid();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  final TextEditingController _subtaskCtrl = TextEditingController();

  DateTime? _dueDate;
  bool _hasDueTime = false;
  late TaskPriority _priority;
  late String _categoryId;
  String? _colorHex;
  int? _reminderMinutesBefore;
  late List<Subtask> _subtasks;

  bool get _isEditing => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTask;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _notesCtrl = TextEditingController(text: t?.notes ?? '');
    _dueDate = t?.dueDate ?? widget.initialDueDate;
    _hasDueTime = t?.hasDueTime ?? false;
    _priority = t?.priority ?? TaskPriority.medium;
    _categoryId = t?.categoryId ??
        widget.initialCategoryId ??
        (widget.store.categories.isNotEmpty
            ? widget.store.categories.first.id
            : 'personal');
    _colorHex = t?.colorHex;
    _reminderMinutesBefore = t?.reminderMinutesBefore;
    _subtasks = t != null ? List<Subtask>.from(t.subtasks) : [];
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _subtaskCtrl.dispose();
    super.dispose();
  }

  void _setQuickDate(int daysFromToday) {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, now.day)
        .add(Duration(days: daysFromToday));
    setState(() {
      if (_hasDueTime && _dueDate != null) {
        _dueDate = DateTime(
          target.year,
          target.month,
          target.day,
          _dueDate!.hour,
          _dueDate!.minute,
        );
      } else {
        _dueDate = target;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    setState(() {
      if (_hasDueTime && _dueDate != null) {
        _dueDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _dueDate!.hour,
          _dueDate!.minute,
        );
      } else {
        _dueDate = picked;
      }
    });
  }

  Future<void> _pickTime() async {
    final initial = _dueDate != null && _hasDueTime
        ? TimeOfDay.fromDateTime(_dueDate!)
        : const TimeOfDay(hour: 18, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final base = _dueDate ?? DateTime.now();
    setState(() {
      _dueDate = DateTime(
        base.year,
        base.month,
        base.day,
        picked.hour,
        picked.minute,
      );
      _hasDueTime = true;
    });
  }

  void _addSubtask() {
    final text = _subtaskCtrl.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _subtasks.add(Subtask(id: _uuid.v4(), title: text));
      _subtaskCtrl.clear();
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      HapticFeedback.vibrate();
      return;
    }
    HapticFeedback.mediumImpact();

    if (_isEditing) {
      final updated = widget.existingTask!.copyWith(
        title: title,
        notes: _notesCtrl.text.trim(),
        dueDate: _dueDate,
        clearDueDate: _dueDate == null,
        hasDueTime: _hasDueTime,
        priority: _priority,
        categoryId: _categoryId,
        colorHex: _colorHex,
        clearColor: _colorHex == null,
        reminderMinutesBefore: _reminderMinutesBefore,
        clearReminder: _reminderMinutesBefore == null,
        subtasks: _subtasks,
      );
      await widget.store.updateTask(updated);
    } else {
      await widget.store.addTask(
        title: title,
        notes: _notesCtrl.text.trim(),
        dueDate: _dueDate,
        hasDueTime: _hasDueTime,
        priority: _priority,
        categoryId: _categoryId,
        colorHex: _colorHex,
        reminderMinutesBefore: _reminderMinutesBefore,
        subtasks: _subtasks,
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!_isEditing) return;
    HapticFeedback.heavyImpact();
    final removed = await widget.store.deleteTask(widget.existingTask!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (removed != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.store.restoreTask(removed),
          ),
        ),
      );
    }
  }

  bool _isSameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final nextWeek = today.add(const Duration(days: 7));

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 36),
      decoration: const BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: VesperColors.hairlineStrong, width: 1),
          left: BorderSide(color: VesperColors.hairline, width: 1),
          right: BorderSide(color: VesperColors.hairline, width: 1),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VesperColors.hairlineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    _isEditing ? 'EDIT TASK' : 'NEW TASK',
                    style: VesperText.label(
                      size: 11,
                      letterSpacing: 1.5,
                      color: VesperColors.amber,
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing &&
                      !widget.existingTask!.isCompleted &&
                      widget.onStartFocus != null)
                    TextButton.icon(
                      onPressed: () {
                        final task = widget.existingTask!;
                        Navigator.of(context).pop();
                        widget.onStartFocus!(task);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: VesperColors.amberLight,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded,
                          size: 16),
                      label: Text(
                        'Focus',
                        style: VesperText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ),
                  if (_isEditing)
                    IconButton(
                      onPressed: _delete,
                      tooltip: 'Delete task',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: VesperColors.terracotta,
                        size: 20,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Title input
              TextField(
                controller: _titleCtrl,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                style: VesperText.sans(
                  size: 19,
                  weight: FontWeight.w600,
                  color: VesperColors.textPrimary,
                  letterSpacing: -0.3,
                ),
                decoration: InputDecoration(
                  hintText: 'What needs your focus?',
                  hintStyle: VesperText.sans(
                    size: 19,
                    weight: FontWeight.w400,
                    color: VesperColors.textTertiary,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),

              // Notes input
              TextField(
                controller: _notesCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                minLines: 1,
                style: VesperText.sans(
                  size: 14,
                  color: VesperColors.textSecondary,
                ),
                decoration: InputDecoration(
                  hintText: 'Add notes or context…',
                  hintStyle: VesperText.sans(
                    size: 14,
                    color: VesperColors.textDisabled,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: VesperColors.divider, height: 1),
              ),

              // Due Date Section
              Text('SCHEDULE', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _QuickChip(
                      label: 'Today',
                      selected: _isSameDay(_dueDate, today),
                      onTap: () => _setQuickDate(0),
                    ),
                    const SizedBox(width: 8),
                    _QuickChip(
                      label: 'Tomorrow',
                      selected: _isSameDay(_dueDate, tomorrow),
                      onTap: () => _setQuickDate(1),
                    ),
                    const SizedBox(width: 8),
                    _QuickChip(
                      label: 'Next Week',
                      selected: _isSameDay(_dueDate, nextWeek),
                      onTap: () => _setQuickDate(7),
                    ),
                    const SizedBox(width: 8),
                    _QuickChip(
                      icon: Icons.calendar_today_rounded,
                      label: _dueDate != null &&
                              !_isSameDay(_dueDate, today) &&
                              !_isSameDay(_dueDate, tomorrow) &&
                              !_isSameDay(_dueDate, nextWeek)
                          ? DateFormat('MMM d').format(_dueDate!)
                          : 'Date',
                      selected: _dueDate != null &&
                          !_isSameDay(_dueDate, today) &&
                          !_isSameDay(_dueDate, tomorrow) &&
                          !_isSameDay(_dueDate, nextWeek),
                      onTap: _pickDate,
                    ),
                    const SizedBox(width: 8),
                    _QuickChip(
                      icon: Icons.schedule_rounded,
                      label: _hasDueTime && _dueDate != null
                          ? DateFormat('h:mm a').format(_dueDate!)
                          : 'Time',
                      selected: _hasDueTime,
                      onTap: _pickTime,
                    ),
                    if (_dueDate != null) ...[
                      const SizedBox(width: 8),
                      _QuickChip(
                        icon: Icons.close_rounded,
                        label: 'Clear',
                        selected: false,
                        muted: true,
                        onTap: () => setState(() {
                          _dueDate = null;
                          _hasDueTime = false;
                        }),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Priority Section
              Text('PRIORITY', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Row(
                  children: TaskPriority.values.map((p) {
                    final selected = _priority == p;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _priority = p);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? VesperColors.surfaceRaised
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: selected
                                ? Border.all(color: VesperColors.hairlineStrong)
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 6.5,
                                height: 6.5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: selected
                                      ? p.color
                                      : p.color.withValues(alpha: 0.45),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                p.label,
                                style: VesperText.sans(
                                  size: 13,
                                  weight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? VesperColors.textPrimary
                                      : VesperColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 18),

              // Optional List (Category) Dropdown — preserves all existing Lists & task associations
              Row(
                children: [
                  Text('LIST (OPTIONAL)', style: VesperText.label(size: 10.5)),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () async {
                      final ctrl = TextEditingController();
                      final name = await showDialog<String>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: VesperColors.surfaceElevated,
                          title: Text(
                            'New task list',
                            style: VesperText.sans(
                              size: 16,
                              weight: FontWeight.w600,
                              color: VesperColors.textPrimary,
                            ),
                          ),
                          content: TextField(
                            controller: ctrl,
                            autofocus: true,
                            textCapitalization: TextCapitalization.sentences,
                            style: VesperText.sans(
                              size: 14,
                              color: VesperColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Work, Personal, Study…',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                final t = ctrl.text.trim();
                                if (t.isNotEmpty) Navigator.of(ctx).pop(t);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: VesperColors.amber,
                                foregroundColor: const Color(0xFF171B10),
                                elevation: 0,
                              ),
                              child: const Text('Create'),
                            ),
                          ],
                        ),
                      );
                      ctrl.dispose();
                      if (name != null && mounted) {
                        await widget.store.addCategory(
                          name: name,
                          colorHex: VesperColors.colorToHex(VesperColors.amber),
                          iconKey: 'star',
                        );
                        if (!mounted) return;
                        setState(() {
                          if (widget.store.categories.isNotEmpty) {
                            _categoryId = widget.store.categories.last.id;
                          }
                        });
                      }
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: VesperColors.amberLight,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 15),
                    label: Text(
                      'New',
                      style: VesperText.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: VesperColors.amberLight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey(_categoryId),
                initialValue: widget.store.categories
                        .any((c) => c.id == _categoryId)
                    ? _categoryId
                    : 'general',
                dropdownColor: VesperColors.surfaceRaised,
                style: VesperText.sans(
                  size: 13.5,
                  color: VesperColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                items: [
                  if (!widget.store.categories.any((c) => c.id == 'general'))
                    const DropdownMenuItem<String>(
                      value: 'general',
                      child: Text('General (None)'),
                    ),
                  ...widget.store.categories.map(
                    (cat) => DropdownMenuItem<String>(
                      value: cat.id,
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cat.color,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Text(cat.name),
                        ],
                      ),
                    ),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    HapticFeedback.selectionClick();
                    setState(() => _categoryId = val);
                  }
                },
              ),

              const SizedBox(height: 18),

              // Subtasks Section
              Row(
                children: [
                  Text('CHECKLIST', style: VesperText.label(size: 10.5)),
                  if (_subtasks.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${_subtasks.where((s) => s.isCompleted).length}/${_subtasks.length}',
                      style: VesperText.mono(
                        size: 11,
                        color: VesperColors.amberMuted,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Column(
                  children: [
                    ..._subtasks.asMap().entries.map((entry) {
                      final i = entry.key;
                      final sub = entry.value;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _subtasks[i] = sub.copyWith(
                                      isCompleted: !sub.isCompleted);
                                });
                              },
                              child: Icon(
                                sub.isCompleted
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 18,
                                color: sub.isCompleted
                                    ? VesperColors.amber
                                    : VesperColors.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                sub.title,
                                style: VesperText.sans(
                                  size: 13.5,
                                  color: sub.isCompleted
                                      ? VesperColors.textTertiary
                                      : VesperColors.textPrimary,
                                  decoration: sub.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: VesperColors.textTertiary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _subtasks.removeAt(i)),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: VesperColors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    Row(
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: VesperColors.amberMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _subtaskCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            onSubmitted: (_) => _addSubtask(),
                            style: VesperText.sans(
                              size: 13.5,
                              color: VesperColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Add a step…',
                              hintStyle: VesperText.sans(
                                size: 13.5,
                                color: VesperColors.textTertiary,
                              ),
                              filled: false,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 8),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _addSubtask,
                          style: TextButton.styleFrom(
                            foregroundColor: VesperColors.amber,
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Add',
                            style: VesperText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: VesperColors.amber,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Event Colour Section (synced with linked Timeline blocks)
              Text('COLOUR', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              EventColorPicker(
                selectedColorHex: _colorHex,
                fallbackColor: widget.store.categoryById(_categoryId).color,
                onChanged: (hex) => setState(() => _colorHex = hex),
              ),

              const SizedBox(height: 18),

              // Reminder Section
              Text('REMINDER', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              ReminderSelector(
                selectedMinutes: _reminderMinutesBefore,
                onChanged: (mins) =>
                    setState(() => _reminderMinutesBefore = mins),
              ),

              if (_isEditing) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text('WORK SESSIONS', style: VesperText.label(size: 10.5)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        final task = widget.existingTask!;
                        final targetDate = _dueDate ?? DateTime.now();
                        Navigator.of(context).pop();
                        showTimeBlockEditorSheet(
                          context: context,
                          store: widget.store,
                          selectedDate: targetDate,
                          initialDurationMinutes: 60,
                          initialLinkedTask: task,
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: VesperColors.amberLight,
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 15),
                      label: Text(
                        'Schedule',
                        style: VesperText.sans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (_) {
                    final sessions =
                        widget.store.timeBlocksForTask(widget.existingTask!.id);
                    if (sessions.isEmpty) {
                      return Text(
                        'No Timeline work sessions scheduled yet.',
                        style: VesperText.sans(
                          size: 12,
                          color: VesperColors.textTertiary,
                        ),
                      );
                    }
                    return Column(
                      children: sessions.map((b) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: VesperColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: b.resolvedColor(
                                      widget.store.categoryById(b.categoryId),
                                      linkedTask: widget.existingTask,
                                    ),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${DateFormat('MMM d').format(b.date)} · ${b.timeRangeLabel}',
                                    style: VesperText.mono(
                                      size: 11.5,
                                      color: VesperColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Text(
                                  b.durationLabel,
                                  style: VesperText.mono(
                                    size: 11,
                                    color: VesperColors.amberLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],

              const SizedBox(height: 22),

              // Primary Save button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VesperColors.amber,
                    foregroundColor: VesperColors.oled,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _isEditing ? 'Save Changes' : 'Create Task',
                    style: VesperText.sans(
                      size: 15,
                      weight: FontWeight.w700,
                      color: VesperColors.oled,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.muted = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? VesperColors.amberSoftStrong
              : VesperColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? VesperColors.amber.withValues(alpha: 0.55)
                : VesperColors.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? VesperColors.amberLight
                    : muted
                        ? VesperColors.textTertiary
                        : VesperColors.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: VesperText.sans(
                size: 12.5,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? VesperColors.amberLight
                    : muted
                        ? VesperColors.textTertiary
                        : VesperColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
