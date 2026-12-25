import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';

Future<void> showTimeBlockEditorSheet({
  required BuildContext context,
  required VesperStore store,
  required DateTime selectedDate,
  TimeBlock? existingBlock,
  int? initialStartMinutes,
  int? initialDurationMinutes,
  ValueChanged<TimeBlock>? onStartFocus,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TimeBlockEditorSheet(
      store: store,
      selectedDate: selectedDate,
      existingBlock: existingBlock,
      initialStartMinutes: initialStartMinutes,
      initialDurationMinutes: initialDurationMinutes,
      onStartFocus: onStartFocus,
    ),
  );
}

class _TimeBlockEditorSheet extends StatefulWidget {
  const _TimeBlockEditorSheet({
    required this.store,
    required this.selectedDate,
    this.existingBlock,
    this.initialStartMinutes,
    this.initialDurationMinutes,
    this.onStartFocus,
  });

  final VesperStore store;
  final DateTime selectedDate;
  final TimeBlock? existingBlock;
  final int? initialStartMinutes;
  final int? initialDurationMinutes;
  final ValueChanged<TimeBlock>? onStartFocus;

  @override
  State<_TimeBlockEditorSheet> createState() => _TimeBlockEditorSheetState();
}

class _TimeBlockEditorSheetState extends State<_TimeBlockEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _customHoursCtrl;
  late final TextEditingController _customMinsCtrl;

  late DateTime _date;
  late int _startMinutes;
  late int _durationMinutes;
  late String _categoryId;
  String? _linkedTaskId;
  int? _reminderMinutesBefore;
  late RecurrenceRule _recurrence;
  bool _showCustomDuration = false;
  bool _titleError = false;

  static const List<int> _quickDurations = <int>[15, 30, 45, 60, 90, 120];
  static const List<int?> _reminderOptions = <int?>[
    null,
    0,
    5,
    10,
    15,
    30,
    60,
  ];

  bool get _isEditing => widget.existingBlock != null;
  int get _maxDurationMinutes =>
      (1440 - _startMinutes).clamp(TimeBlock.minDurationMinutes, 1440);
  bool get _isCustomDuration => !_quickDurations.contains(_durationMinutes);

  @override
  void initState() {
    super.initState();
    final b = widget.existingBlock;
    _titleCtrl = TextEditingController(text: b?.title ?? '');
    _notesCtrl = TextEditingController(text: b?.notes ?? '');
    _date = b != null
        ? DateTime(b.date.year, b.date.month, b.date.day)
        : DateTime(
            widget.selectedDate.year,
            widget.selectedDate.month,
            widget.selectedDate.day,
          );

    if (b != null) {
      _startMinutes = b.startMinutes.clamp(0, TimeBlock.maxStartMinutes);
      _durationMinutes = b.durationMinutes
          .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
    } else if (widget.initialStartMinutes != null) {
      _startMinutes =
          widget.initialStartMinutes!.clamp(0, TimeBlock.maxStartMinutes);
      _durationMinutes = (widget.initialDurationMinutes ?? 60)
          .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
    } else {
      final now = DateTime.now();
      final nextSlot = TimeBlock.snapTo15(now.hour * 60 + now.minute + 15);
      _startMinutes = nextSlot.clamp(0, TimeBlock.maxStartMinutes);
      _durationMinutes = (widget.initialDurationMinutes ?? 60)
          .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
    }

    _customHoursCtrl = TextEditingController(
      text: (_durationMinutes ~/ 60).toString(),
    );
    _customMinsCtrl = TextEditingController(
      text: (_durationMinutes % 60).toString(),
    );
    _showCustomDuration = _isCustomDuration;

    _categoryId = b?.categoryId ??
        (widget.store.categories.isNotEmpty
            ? widget.store.categories.first.id
            : 'work');
    _linkedTaskId = b?.taskId;
    _reminderMinutesBefore = b != null ? b.reminderMinutesBefore : 10;
    _recurrence = b?.recurrence ?? RecurrenceRule.none;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    _customHoursCtrl.dispose();
    _customMinsCtrl.dispose();
    super.dispose();
  }

  int get _endMinutes => (_startMinutes + _durationMinutes).clamp(0, 1440);

  void _syncCustomDurationFields() {
    final h = (_durationMinutes ~/ 60).toString();
    final m = (_durationMinutes % 60).toString();
    if (_customHoursCtrl.text != h) {
      _customHoursCtrl.text = h;
    }
    if (_customMinsCtrl.text != m) {
      _customMinsCtrl.text = m;
    }
  }

  void _setDuration(int minutes, {bool syncFields = true}) {
    final clamped = TimeBlock.snapTo5(minutes)
        .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
    setState(() {
      _durationMinutes = clamped;
      if (syncFields) {
        _syncCustomDurationFields();
      }
    });
  }

  void _applyCustomInputs() {
    final hours = int.tryParse(_customHoursCtrl.text.trim()) ?? 0;
    final mins = int.tryParse(_customMinsCtrl.text.trim()) ?? 0;
    final total = TimeBlock.snapTo5(hours * 60 + mins)
        .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
    setState(() {
      _durationMinutes = total;
    });
  }

  String _reminderOptionLabel(int? minutes) {
    if (minutes == null) return 'None';
    if (minutes == 0) return 'At start';
    if (minutes < 60) return '${minutes}m';
    return '1h';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickStartTime() async {
    final initial = TimeOfDay(
      hour: (_startMinutes ~/ 60).clamp(0, 23),
      minute: _startMinutes % 60,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    HapticFeedback.selectionClick();
    final snappedStart = TimeBlock.snapTo5(picked.hour * 60 + picked.minute)
        .clamp(0, TimeBlock.maxStartMinutes);
    setState(() {
      _startMinutes = snappedStart;
      if (_durationMinutes > _maxDurationMinutes) {
        _durationMinutes = TimeBlock.snapTo5(_maxDurationMinutes)
            .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
        _syncCustomDurationFields();
      }
    });
  }

  Future<void> _pickEndTime() async {
    final currentEnd = _endMinutes >= 1440 ? 1435 : _endMinutes;
    final initial = TimeOfDay(
      hour: (currentEnd ~/ 60).clamp(0, 23),
      minute: currentEnd % 60,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    HapticFeedback.selectionClick();
    var endMins = picked.hour * 60 + picked.minute;
    if (endMins == 0) {
      endMins = 1440;
    } else {
      endMins = TimeBlock.snapTo5(endMins);
    }
    if (endMins <= _startMinutes) {
      setState(() {
        _durationMinutes = TimeBlock.minDurationMinutes;
        _syncCustomDurationFields();
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 2200),
          content: Text(
            'End time must be after start time — set to minimum 5m duration.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _durationMinutes = TimeBlock.snapTo5(endMins - _startMinutes)
          .clamp(TimeBlock.minDurationMinutes, _maxDurationMinutes);
      _syncCustomDurationFields();
    });
  }

  Future<void> _pickLinkedTask() async {
    final activeTasks = widget.store.queryTasks(
      isCompleted: false,
      sort: TaskSort.priority,
    );
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.62,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: VesperColors.surfaceBase,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: VesperColors.hairlineStrong),
            left: BorderSide(color: VesperColors.hairline),
            right: BorderSide(color: VesperColors.hairline),
          ),
        ),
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
                  'LINK TO TASK',
                  style: VesperText.label(
                    size: 11,
                    letterSpacing: 1.5,
                    color: VesperColors.amber,
                  ),
                ),
                const Spacer(),
                if (_linkedTaskId != null)
                  TextButton(
                    onPressed: () {
                      setState(() => _linkedTaskId = null);
                      Navigator.of(ctx).pop();
                    },
                    child: Text(
                      'Standalone',
                      style: VesperText.sans(
                        size: 12.5,
                        color: VesperColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (activeTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 26),
                child: Center(
                  child: Text(
                    'No active tasks available to link.',
                    style: VesperText.sans(
                      size: 13.5,
                      color: VesperColors.textTertiary,
                    ),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: activeTasks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final task = activeTasks[idx];
                    final cat = widget.store.categoryById(task.categoryId);
                    final selected = _linkedTaskId == task.id;
                    return Material(
                      color: selected
                          ? VesperColors.amberSoft
                          : VesperColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _linkedTaskId = task.id;
                            if (_titleCtrl.text.trim().isEmpty) {
                              _titleCtrl.text = task.title;
                            }
                            _categoryId = task.categoryId;
                          });
                          Navigator.of(ctx).pop();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? VesperColors.amber.withValues(alpha: 0.45)
                                  : VesperColors.hairline,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: cat.color,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VesperText.sans(
                                    size: 13.5,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 17,
                                  color: VesperColors.amberLight,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      HapticFeedback.vibrate();
      setState(() => _titleError = true);
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 1800),
          content: Text('Please enter a title for this time block.'),
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();

    if (_isEditing) {
      final updated = widget.existingBlock!.copyWith(
        title: title,
        notes: _notesCtrl.text.trim(),
        date: _date,
        startMinutes: _startMinutes,
        durationMinutes: _durationMinutes,
        categoryId: _categoryId,
        taskId: _linkedTaskId,
        clearTaskId: _linkedTaskId == null,
        reminderMinutesBefore: _reminderMinutesBefore,
        clearReminder: _reminderMinutesBefore == null,
        recurrence: _recurrence,
      );
      await widget.store.updateTimeBlock(updated);
    } else {
      await widget.store.addTimeBlock(
        title: title,
        notes: _notesCtrl.text.trim(),
        date: _date,
        startMinutes: _startMinutes,
        durationMinutes: _durationMinutes,
        categoryId: _categoryId,
        taskId: _linkedTaskId,
        reminderMinutesBefore: _reminderMinutesBefore,
        recurrence: _recurrence,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _duplicate() async {
    if (!_isEditing) return;
    HapticFeedback.lightImpact();
    final created = await widget.store.duplicateTimeBlock(
      widget.existingBlock!.id,
      _date,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    if (created != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Duplicated to ${TimeBlock.formatMinutes(created.startMinutes)}',
          ),
        ),
      );
    }
  }

  Future<void> _toggleComplete() async {
    if (!_isEditing) return;
    HapticFeedback.lightImpact();
    await widget.store.toggleTimeBlockCompleted(
      widget.existingBlock!.id,
      _date,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!_isEditing) return;
    HapticFeedback.heavyImpact();
    final removed =
        await widget.store.deleteTimeBlock(widget.existingBlock!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (removed != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.store.restoreTimeBlock(removed),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final linkedTask = widget.store.taskById(_linkedTaskId);
    final isDone = _isEditing && widget.existingBlock!.isCompletedOn(_date);
    final overlaps = widget.store.findOverlapsForCandidate(
      date: _date,
      startMinutes: _startMinutes,
      durationMinutes: _durationMinutes,
      excludeId: widget.existingBlock?.id,
    );

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 32),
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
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

              // Sheet Header + Action Icons
              Row(
                children: [
                  Text(
                    _isEditing ? 'EDIT TIME BLOCK' : 'NEW TIME BLOCK',
                    style: VesperText.label(
                      size: 11,
                      letterSpacing: 1.5,
                      color: VesperColors.amber,
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing && widget.onStartFocus != null)
                    TextButton.icon(
                      onPressed: () {
                        final block = widget.existingBlock!;
                        Navigator.of(context).pop();
                        widget.onStartFocus!(block);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: VesperColors.amberLight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 16,
                      ),
                      label: Text(
                        'Focus',
                        style: VesperText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ),
                  if (_isEditing) ...[
                    IconButton(
                      tooltip: isDone ? 'Mark active' : 'Mark completed',
                      onPressed: _toggleComplete,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        isDone
                            ? Icons.replay_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 19,
                        color: VesperColors.sage,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Duplicate block',
                      onPressed: _duplicate,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: VesperColors.textSecondary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete block',
                      onPressed: _delete,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: VesperColors.terracotta,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // Title input
              TextField(
                controller: _titleCtrl,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (_titleError) {
                    setState(() => _titleError = false);
                  }
                },
                style: VesperText.sans(
                  size: 19,
                  weight: FontWeight.w600,
                  color: VesperColors.textPrimary,
                  letterSpacing: -0.3,
                ),
                decoration: InputDecoration(
                  hintText: 'Block title or activity…',
                  hintStyle: VesperText.sans(
                    size: 19,
                    weight: FontWeight.w400,
                    color: _titleError
                        ? VesperColors.terracotta.withValues(alpha: 0.85)
                        : VesperColors.textTertiary,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
              if (_titleError)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Title is required',
                    style: VesperText.sans(
                      size: 11.5,
                      color: VesperColors.terracotta,
                    ),
                  ),
                ),

              // Notes input
              TextField(
                controller: _notesCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                minLines: 1,
                style: VesperText.sans(
                  size: 13.5,
                  color: VesperColors.textSecondary,
                ),
                decoration: InputDecoration(
                  hintText: 'Add notes or session intention…',
                  hintStyle: VesperText.sans(
                    size: 13.5,
                    color: VesperColors.textDisabled,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),

              const SizedBox(height: 12),

              // Linked task pill
              GestureDetector(
                onTap: _pickLinkedTask,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: linkedTask != null
                        ? VesperColors.amberSoft
                        : VesperColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: linkedTask != null
                          ? VesperColors.amber.withValues(alpha: 0.45)
                          : VesperColors.hairline,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        linkedTask != null
                            ? Icons.link_rounded
                            : Icons.add_link_rounded,
                        size: 16,
                        color: linkedTask != null
                            ? VesperColors.amberLight
                            : VesperColors.textTertiary,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          linkedTask != null
                              ? 'Linked: ${linkedTask.title}'
                              : 'Link to an existing task (optional)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VesperText.sans(
                            size: 12.5,
                            weight: FontWeight.w500,
                            color: linkedTask != null
                                ? VesperColors.amberLight
                                : VesperColors.textSecondary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: VesperColors.textTertiary,
                      ),
                    ],
                  ),
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: VesperColors.divider, height: 1),
              ),

              // Time & Date Section
              Row(
                children: [
                  Text('TIME & DATE', style: VesperText.label(size: 10.5)),
                  const Spacer(),
                  Text(
                    TimeBlock.formatDuration(_durationMinutes),
                    style: VesperText.mono(
                      size: 11.5,
                      color: VesperColors.amberLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: _SelectorTile(
                      label: 'Start',
                      value: TimeBlock.formatMinutes(_startMinutes),
                      icon: Icons.schedule_rounded,
                      onTap: _pickStartTime,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: _SelectorTile(
                      label: 'End',
                      value: TimeBlock.formatMinutes(_endMinutes),
                      icon: Icons.timelapse_rounded,
                      onTap: _pickEndTime,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: _SelectorTile(
                      label: 'Date',
                      value: DateFormat('MMM d').format(_date),
                      icon: Icons.calendar_today_rounded,
                      onTap: _pickDate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ..._quickDurations.map((mins) {
                      final enabled = mins <= _maxDurationMinutes;
                      final selected =
                          !_showCustomDuration && _durationMinutes == mins;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: enabled
                              ? () {
                                  HapticFeedback.selectionClick();
                                  _showCustomDuration = false;
                                  _setDuration(mins);
                                }
                              : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? VesperColors.amberSoftStrong
                                  : VesperColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: selected
                                    ? VesperColors.amber.withValues(alpha: 0.55)
                                    : VesperColors.hairline,
                              ),
                            ),
                            child: Text(
                              TimeBlock.formatDuration(mins),
                              style: VesperText.mono(
                                size: 11.5,
                                color: !enabled
                                    ? VesperColors.textDisabled
                                    : selected
                                        ? VesperColors.amberLight
                                        : VesperColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _showCustomDuration = !_showCustomDuration;
                          _syncCustomDurationFields();
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: (_showCustomDuration || _isCustomDuration)
                              ? VesperColors.amberSoftStrong
                              : VesperColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: (_showCustomDuration || _isCustomDuration)
                                ? VesperColors.amber.withValues(alpha: 0.55)
                                : VesperColors.hairline,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 13,
                              color: (_showCustomDuration || _isCustomDuration)
                                  ? VesperColors.amberLight
                                  : VesperColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Custom',
                              style: VesperText.mono(
                                size: 11.5,
                                color:
                                    (_showCustomDuration || _isCustomDuration)
                                        ? VesperColors.amberLight
                                        : VesperColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_showCustomDuration) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: VesperColors.amber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'CUSTOM DURATION',
                            style: VesperText.label(
                              size: 9.5,
                              letterSpacing: 1.0,
                              color: VesperColors.amber,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Min 5m · 5m step',
                            style: VesperText.sans(
                              size: 10.5,
                              color: VesperColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _CustomUnitInput(
                              label: 'Hours',
                              controller: _customHoursCtrl,
                              onDecrement: () {
                                HapticFeedback.selectionClick();
                                _setDuration(_durationMinutes - 60);
                              },
                              onIncrement: () {
                                HapticFeedback.selectionClick();
                                _setDuration(_durationMinutes + 60);
                              },
                              onChanged: (_) => _applyCustomInputs(),
                              onSubmitted: (_) => _syncCustomDurationFields(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CustomUnitInput(
                              label: 'Minutes',
                              controller: _customMinsCtrl,
                              onDecrement: () {
                                HapticFeedback.selectionClick();
                                _setDuration(_durationMinutes - 5);
                              },
                              onIncrement: () {
                                HapticFeedback.selectionClick();
                                _setDuration(_durationMinutes + 5);
                              },
                              onChanged: (_) => _applyCustomInputs(),
                              onSubmitted: (_) => _syncCustomDurationFields(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              // Live overlap warning
              if (overlaps.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: VesperColors.terracottaSoft,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: VesperColors.terracotta.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 17,
                        color: VesperColors.terracotta,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          overlaps.length == 1
                              ? 'Overlaps with "${overlaps.first.title}" (${overlaps.first.timeRangeLabel})'
                              : 'Overlaps with ${overlaps.length} scheduled blocks',
                          style: VesperText.sans(
                            size: 12,
                            weight: FontWeight.w500,
                            color: VesperColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // Category Section
              Text('CATEGORY', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: widget.store.categories.map((cat) {
                    final selected = _categoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _categoryId = cat.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? cat.color.withValues(alpha: 0.16)
                                : VesperColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? cat.color.withValues(alpha: 0.55)
                                  : VesperColors.hairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: cat.color,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                cat.name,
                                style: VesperText.sans(
                                  size: 12.5,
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

              // Recurrence Section
              Text('REPEAT', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Row(
                  children: RecurrenceRule.values.map((rule) {
                    final selected = _recurrence == rule;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _recurrence = rule);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? VesperColors.surfaceRaised
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: selected
                                ? Border.all(color: VesperColors.hairlineStrong)
                                : null,
                          ),
                          child: Text(
                            rule.label,
                            style: VesperText.sans(
                              size: 12,
                              weight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected
                                  ? VesperColors.textPrimary
                                  : VesperColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 18),

              // Reminder Section
              Text('REMINDER', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _reminderOptions.map((mins) {
                    final selected = _reminderMinutesBefore == mins;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _reminderMinutesBefore = mins);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? VesperColors.amberSoftStrong
                                : VesperColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: selected
                                  ? VesperColors.amber.withValues(alpha: 0.5)
                                  : VesperColors.hairline,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (mins != null) ...[
                                Icon(
                                  Icons.notifications_none_rounded,
                                  size: 13.5,
                                  color: selected
                                      ? VesperColors.amberLight
                                      : VesperColors.textTertiary,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                _reminderOptionLabel(mins),
                                style: VesperText.sans(
                                  size: 12,
                                  weight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? VesperColors.amberLight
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
                    _isEditing ? 'Save Time Block' : 'Add Time Block',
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

class _SelectorTile extends StatelessWidget {
  const _SelectorTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: VesperColors.surfaceElevated,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: VesperColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: VesperColors.amberMuted),
                const SizedBox(width: 4),
                Text(
                  label.toUpperCase(),
                  style: VesperText.label(
                    size: 9,
                    letterSpacing: 0.9,
                    color: VesperColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VesperText.mono(
                size: 12,
                weight: FontWeight.w500,
                color: VesperColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomUnitInput extends StatelessWidget {
  const _CustomUnitInput({
    required this.label,
    required this.controller,
    required this.onDecrement,
    required this.onIncrement,
    required this.onChanged,
    required this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              label.toUpperCase(),
              style: VesperText.label(
                size: 8.5,
                letterSpacing: 0.9,
                color: VesperColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              _StepperIconButton(
                icon: Icons.remove_rounded,
                onTap: onDecrement,
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  style: VesperText.mono(
                    size: 14,
                    weight: FontWeight.w600,
                    color: VesperColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 4),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
              _StepperIconButton(
                icon: Icons.add_rounded,
                onTap: onIncrement,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  const _StepperIconButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(
            icon,
            size: 16,
            color: VesperColors.amberLight,
          ),
        ),
      ),
    );
  }
}

