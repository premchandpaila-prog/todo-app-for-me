import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';

class TaskViewFilter {
  const TaskViewFilter({
    this.sort = TaskSort.manual,
    this.priority,
    this.showCompleted = true,
  });

  final TaskSort sort;
  final TaskPriority? priority;
  final bool showCompleted;

  bool get hasActiveFilters =>
      sort != TaskSort.manual || priority != null || !showCompleted;

  TaskViewFilter copyWith({
    TaskSort? sort,
    TaskPriority? priority,
    bool clearPriority = false,
    bool? showCompleted,
  }) {
    return TaskViewFilter(
      sort: sort ?? this.sort,
      priority: clearPriority ? null : (priority ?? this.priority),
      showCompleted: showCompleted ?? this.showCompleted,
    );
  }
}

Future<TaskViewFilter?> showFilterSortSheet({
  required BuildContext context,
  required TaskViewFilter current,
}) {
  return showModalBottomSheet<TaskViewFilter>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _FilterSortSheet(current: current),
  );
}

class _FilterSortSheet extends StatefulWidget {
  const _FilterSortSheet({required this.current});

  final TaskViewFilter current;

  @override
  State<_FilterSortSheet> createState() => _FilterSortSheetState();
}

class _FilterSortSheetState extends State<_FilterSortSheet> {
  late TaskViewFilter _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.current;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: VesperColors.hairlineStrong),
          left: BorderSide(color: VesperColors.hairline),
          right: BorderSide(color: VesperColors.hairline),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
                'Display & Sort',
                style: VesperText.sans(
                  size: 18,
                  weight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _draft = const TaskViewFilter());
                },
                child: Text(
                  'Reset',
                  style: VesperText.sans(
                    size: 13,
                    weight: FontWeight.w500,
                    color: VesperColors.amberMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('SORT BY', style: VesperText.label(size: 10.5)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: TaskSort.values.map((s) {
              final selected = _draft.sort == s;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _draft = _draft.copyWith(sort: s));
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                      Icon(
                        s.icon,
                        size: 14,
                        color: selected
                            ? VesperColors.amberLight
                            : VesperColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.label,
                        style: VesperText.sans(
                          size: 12.5,
                          weight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected
                              ? VesperColors.amberLight
                              : VesperColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Text('FILTER BY PRIORITY', style: VesperText.label(size: 10.5)),
          const SizedBox(height: 10),
          Row(
            children: [
              _PriorityFilterChip(
                label: 'All',
                dotColor: VesperColors.textTertiary,
                selected: _draft.priority == null,
                onTap: () =>
                    setState(() => _draft = _draft.copyWith(clearPriority: true)),
              ),
              const SizedBox(width: 8),
              ...TaskPriority.values.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _PriorityFilterChip(
                    label: p.label,
                    dotColor: p.color,
                    selected: _draft.priority == p,
                    onTap: () =>
                        setState(() => _draft = _draft.copyWith(priority: p)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: VesperColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VesperColors.hairline),
            ),
            child: Row(
              children: [
                Text(
                  'Show completed tasks',
                  style: VesperText.sans(
                    size: 14,
                    weight: FontWeight.w500,
                    color: VesperColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Switch(
                  value: _draft.showCompleted,
                  activeThumbColor: VesperColors.oled,
                  activeTrackColor: VesperColors.amber,
                  inactiveThumbColor: VesperColors.textSecondary,
                  inactiveTrackColor: VesperColors.surfaceRaised,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _draft = _draft.copyWith(showCompleted: v));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop(_draft);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: VesperColors.amber,
                foregroundColor: VesperColors.oled,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: Text(
                'Apply',
                style: VesperText.sans(
                  size: 14.5,
                  weight: FontWeight.w700,
                  color: VesperColors.oled,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityFilterChip extends StatelessWidget {
  const _PriorityFilterChip({
    required this.label,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? VesperColors.surfaceRaised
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
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: VesperText.sans(
                size: 12.5,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? VesperColors.textPrimary
                    : VesperColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
