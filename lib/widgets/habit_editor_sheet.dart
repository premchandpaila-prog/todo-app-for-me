import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';

Future<void> showHabitEditorSheet({
  required BuildContext context,
  required VesperStore store,
  Habit? existingHabit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _HabitEditorSheet(
      store: store,
      existingHabit: existingHabit,
    ),
  );
}

class _HabitEditorSheet extends StatefulWidget {
  const _HabitEditorSheet({
    required this.store,
    this.existingHabit,
  });

  final VesperStore store;
  final Habit? existingHabit;

  @override
  State<_HabitEditorSheet> createState() => _HabitEditorSheetState();
}

class _HabitEditorSheetState extends State<_HabitEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  late HabitFrequency _frequency;
  late Set<int> _weekdays;
  late int _weeklyTarget;
  late String _colorHex;
  late String _iconKey;
  late String _categoryId;
  int? _reminderMinutes;

  bool get _isEditing => widget.existingHabit != null;

  static const List<String> _dayLetters = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  @override
  void initState() {
    super.initState();
    final h = widget.existingHabit;
    _titleCtrl = TextEditingController(text: h?.title ?? '');
    _notesCtrl = TextEditingController(text: h?.notes ?? '');
    _frequency = h?.frequency ?? HabitFrequency.daily;
    _weekdays = h != null ? h.weekdays.toSet() : {1, 2, 3, 4, 5};
    _weeklyTarget = h?.weeklyTarget ?? 3;
    _colorHex = h?.colorHex ?? VesperColors.colorToHex(VesperColors.amber);
    _iconKey = h?.iconKey ?? 'sparkles';
    _categoryId = h?.categoryId ??
        (widget.store.categories.isNotEmpty
            ? widget.store.categories.first.id
            : 'wellness');
    _reminderMinutes = h?.reminderMinutes;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReminderTime() async {
    final initial = _reminderMinutes != null
        ? TimeOfDay(
            hour: (_reminderMinutes! ~/ 60).clamp(0, 23),
            minute: _reminderMinutes! % 60,
          )
        : const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _reminderMinutes = picked.hour * 60 + picked.minute;
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      HapticFeedback.vibrate();
      return;
    }
    if (_frequency == HabitFrequency.custom && _weekdays.isEmpty) {
      HapticFeedback.vibrate();
      return;
    }
    HapticFeedback.mediumImpact();

    final sortedDays = _weekdays.toList()..sort();

    if (_isEditing) {
      final updated = widget.existingHabit!.copyWith(
        title: title,
        notes: _notesCtrl.text.trim(),
        categoryId: _categoryId,
        iconKey: _iconKey,
        colorHex: _colorHex,
        frequency: _frequency,
        weekdays:
            _frequency == HabitFrequency.daily ? const [1, 2, 3, 4, 5, 6, 7] : sortedDays,
        weeklyTarget: _weeklyTarget,
        reminderMinutes: _reminderMinutes,
        clearReminder: _reminderMinutes == null,
      );
      await widget.store.updateHabit(updated);
    } else {
      await widget.store.addHabit(
        title: title,
        notes: _notesCtrl.text.trim(),
        categoryId: _categoryId,
        iconKey: _iconKey,
        colorHex: _colorHex,
        frequency: _frequency,
        weekdays:
            _frequency == HabitFrequency.daily ? const [1, 2, 3, 4, 5, 6, 7] : sortedDays,
        weeklyTarget: _weeklyTarget,
        reminderMinutes: _reminderMinutes,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!_isEditing) return;
    HapticFeedback.heavyImpact();
    final removed = await widget.store.deleteHabit(widget.existingHabit!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (removed != null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.store.restoreHabit(removed),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final accent = VesperColors.hexToColor(_colorHex);

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 32),
      decoration: const BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: VesperColors.hairlineStrong),
          left: BorderSide(color: VesperColors.hairline),
          right: BorderSide(color: VesperColors.hairline),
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
              Row(
                children: [
                  Text(
                    _isEditing ? 'EDIT HABIT' : 'NEW HABIT',
                    style: VesperText.label(
                      size: 11,
                      letterSpacing: 1.5,
                      color: VesperColors.amber,
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing)
                    IconButton(
                      tooltip: 'Delete habit',
                      onPressed: _delete,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: VesperColors.terracotta,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.sentences,
                style: VesperText.sans(
                  size: 19,
                  weight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
                decoration: InputDecoration(
                  hintText: 'Build a habit…',
                  hintStyle: VesperText.sans(
                    size: 19,
                    color: VesperColors.textTertiary,
                  ),
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
              TextField(
                controller: _notesCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                minLines: 1,
                style: VesperText.sans(
                  size: 13.5,
                  color: VesperColors.textSecondary,
                ),
                decoration: InputDecoration(
                  hintText: 'Why does this habit matter?',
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
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: VesperColors.divider, height: 1),
              ),

              // Schedule frequency
              Text('SCHEDULE', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Row(
                  children: HabitFrequency.values.map((freq) {
                    final selected = _frequency == freq;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _frequency = freq);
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
                            freq.label,
                            style: VesperText.sans(
                              size: 12.5,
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

              if (_frequency == HabitFrequency.weekly) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VesperColors.hairline),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'Target per week',
                        style: VesperText.sans(
                          size: 13.5,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => setState(
                          () => _weeklyTarget = (_weeklyTarget - 1).clamp(1, 7),
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.remove_rounded,
                          size: 18,
                          color: VesperColors.textSecondary,
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '$_weeklyTarget×',
                          textAlign: TextAlign.center,
                          style: VesperText.mono(
                            size: 14,
                            color: VesperColors.amberLight,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(
                          () => _weeklyTarget = (_weeklyTarget + 1).clamp(1, 7),
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: VesperColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_frequency == HabitFrequency.custom) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (idx) {
                    final day = idx + 1;
                    final selected = _weekdays.contains(day);
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (selected && _weekdays.length > 1) {
                            _weekdays.remove(day);
                          } else {
                            _weekdays.add(day);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? VesperColors.amber
                              : VesperColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? VesperColors.amber
                                : VesperColors.hairline,
                          ),
                        ),
                        child: Text(
                          _dayLetters[idx],
                          style: VesperText.sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: selected
                                ? const Color(0xFF171B10)
                                : VesperColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],

              const SizedBox(height: 18),

              // Optional Reminder
              Text('REMINDER', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Material(
                      color: _reminderMinutes != null
                          ? VesperColors.amberSoftStrong
                          : VesperColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        onTap: _pickReminderTime,
                        borderRadius: BorderRadius.circular(13),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: _reminderMinutes != null
                                  ? VesperColors.amber.withValues(alpha: 0.5)
                                  : VesperColors.hairline,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notifications_none_rounded,
                                size: 17,
                                color: _reminderMinutes != null
                                    ? VesperColors.amberLight
                                    : VesperColors.textTertiary,
                              ),
                              const SizedBox(width: 9),
                              Text(
                                _reminderMinutes != null
                                    ? TimeBlock.formatMinutes(_reminderMinutes!)
                                    : 'Set daily reminder (optional)',
                                style: VesperText.sans(
                                  size: 13,
                                  weight: FontWeight.w500,
                                  color: _reminderMinutes != null
                                      ? VesperColors.amberLight
                                      : VesperColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_reminderMinutes != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Clear reminder',
                      onPressed: () => setState(() => _reminderMinutes = null),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: VesperColors.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 18),

              // Tone / Color
              Text('TONE', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: VesperColors.categoryPalette.map((c) {
                  final hex = VesperColors.colorToHex(c);
                  final selected = _colorHex == hex;
                  return GestureDetector(
                    onTap: () => setState(() => _colorHex = hex),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c,
                        border: selected
                            ? Border.all(
                                color: VesperColors.textPrimary,
                                width: 2.5,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 18),

              // Icon
              Text('ICON', style: VesperText.label(size: 10.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VesperIcons.byKey.entries.map((e) {
                  final selected = _iconKey == e.key;
                  return GestureDetector(
                    onTap: () => setState(() => _iconKey = e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected
                            ? accent.withValues(alpha: 0.18)
                            : VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: selected
                              ? accent.withValues(alpha: 0.55)
                              : VesperColors.hairline,
                        ),
                      ),
                      child: Icon(
                        e.value,
                        size: 18,
                        color: selected ? accent : VesperColors.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VesperColors.amber,
                    foregroundColor: const Color(0xFF171B10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _isEditing ? 'Save Habit' : 'Create Habit',
                    style: VesperText.sans(
                      size: 15,
                      weight: FontWeight.w700,
                      color: const Color(0xFF171B10),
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
