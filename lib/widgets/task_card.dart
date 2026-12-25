import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/todo_models.dart';
import '../theme/vesper_motion.dart';
import '../theme/vesper_theme.dart';
import 'vesper_checkbox.dart';

class TaskCard extends StatefulWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.category,
    required this.onToggle,
    required this.onDelete,
    required this.onTap,
    required this.onToggleSubtask,
    this.onStartFocus,
    this.showCategory = true,
  });

  final TodoTask task;
  final TaskCategory category;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onTap;
  final ValueChanged<String> onToggleSubtask;
  final VoidCallback? onStartFocus;
  final bool showCategory;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _subtasksExpanded = false;

  String _formatDue(TodoTask task) {
    final due = task.dueDate;
    if (due == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    final diff = dueDay.difference(today).inDays;

    String dayLabel;
    if (diff == 0) {
      dayLabel = 'Today';
    } else if (diff == 1) {
      dayLabel = 'Tomorrow';
    } else if (diff == -1) {
      dayLabel = 'Yesterday';
    } else if (diff > 1 && diff < 7) {
      dayLabel = DateFormat('EEE').format(due);
    } else {
      dayLabel = DateFormat('MMM d').format(due);
    }

    if (task.hasDueTime) {
      final time = DateFormat('h:mm a').format(due);
      return '$dayLabel · $time';
    }
    return dayLabel;
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final overdue = task.isOverdue;
    final hasMeta = task.dueDate != null ||
        widget.showCategory ||
        task.hasSubtasks ||
        task.focusMinutesSpent > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('task_${task.id}'),
        direction: DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            HapticFeedback.mediumImpact();
            widget.onToggle();
            return false; // Keep smoothly in list with animated completion
          } else {
            HapticFeedback.heavyImpact();
            return true;
          }
        },
        onDismissed: (direction) {
          if (direction == DismissDirection.endToStart) {
            widget.onDelete();
          }
        },
        background: _SwipeReveal(
          alignment: Alignment.centerLeft,
          color: task.isCompleted
              ? VesperColors.surfaceRaised
              : VesperColors.sageSoft,
          iconColor:
              task.isCompleted ? VesperColors.textSecondary : VesperColors.sage,
          icon: task.isCompleted
              ? Icons.replay_rounded
              : Icons.check_circle_outline_rounded,
          label: task.isCompleted ? 'Restore' : 'Complete',
        ),
        secondaryBackground: const _SwipeReveal(
          alignment: Alignment.centerRight,
          color: VesperColors.terracottaSoft,
          iconColor: VesperColors.terracotta,
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
        ),
        child: VesperPressable(
          scaleDown: 0.985,
          onTap: widget.onTap,
          child: Material(
            color: Colors.transparent,
            child: AnimatedContainer(
              duration: VesperMotion.duration(context, VesperMotion.fast),
              curve: VesperMotion.standard,
              padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
              decoration: BoxDecoration(
                color: task.isCompleted
                    ? VesperColors.surfaceBase
                    : VesperColors.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: task.isCompleted
                      ? VesperColors.divider
                      : VesperColors.hairline,
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      VesperCheckbox(
                        checked: task.isCompleted,
                        ringColor: task.priority == TaskPriority.high
                            ? VesperColors.terracotta
                            : task.priority == TaskPriority.medium
                                ? VesperColors.amberMuted
                                : VesperColors.hairlineStrong,
                        onChanged: widget.onToggle,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.title,
                                style: VesperText.sans(
                                  size: 15,
                                  weight: FontWeight.w500,
                                  color: task.isCompleted
                                      ? VesperColors.textTertiary
                                      : VesperColors.textPrimary,
                                  decoration: task.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: VesperColors.textTertiary,
                                  height: 1.32,
                                ),
                              ),
                              if (task.notes.isNotEmpty &&
                                  !task.isCompleted) ...[
                                const SizedBox(height: 3),
                                Text(
                                  task.notes,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VesperText.sans(
                                    size: 12.5,
                                    color: VesperColors.textTertiary,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                              if (hasMeta) ...[
                                const SizedBox(height: 9),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (task.dueDate != null)
                                      _MetaItem(
                                        icon: overdue
                                            ? Icons.error_outline_rounded
                                            : Icons.schedule_rounded,
                                        text: _formatDue(task),
                                        color: overdue
                                            ? VesperColors.terracotta
                                            : task.isCompleted
                                                ? VesperColors.textDisabled
                                                : VesperColors.textSecondary,
                                      ),
                                    if (widget.showCategory)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: task.isCompleted
                                                  ? VesperColors.textDisabled
                                                  : widget.category.color,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            widget.category.name,
                                            style: VesperText.sans(
                                              size: 11.5,
                                              weight: FontWeight.w500,
                                              color: task.isCompleted
                                                  ? VesperColors.textDisabled
                                                  : VesperColors.textTertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (!task.isCompleted &&
                                        task.priority == TaskPriority.high)
                                      Text(
                                        'HIGH',
                                        style: VesperText.label(
                                          size: 9.5,
                                          letterSpacing: 0.9,
                                          color: VesperColors.terracotta,
                                        ),
                                      ),
                                    if (task.hasSubtasks)
                                      GestureDetector(
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setState(() => _subtasksExpanded =
                                              !_subtasksExpanded);
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _subtasksExpanded
                                                  ? Icons
                                                      .keyboard_arrow_up_rounded
                                                  : Icons.checklist_rounded,
                                              size: 13.5,
                                              color: VesperColors.amberMuted,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${task.completedSubtaskCount}/${task.subtasks.length}',
                                              style: VesperText.mono(
                                                size: 11,
                                                color: VesperColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (task.focusMinutesSpent > 0)
                                      _MetaItem(
                                        icon: Icons.timelapse_rounded,
                                        text: '${task.focusMinutesSpent}m',
                                        color: VesperColors.amberMuted,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (!task.isCompleted && widget.onStartFocus != null)
                        IconButton(
                          tooltip: 'Focus on task',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            widget.onStartFocus!();
                          },
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            Icons.play_arrow_rounded,
                            size: 18,
                            color: VesperColors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                  AnimatedCrossFade(
                    firstChild: const SizedBox.shrink(),
                    secondChild: task.hasSubtasks
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(40, 10, 4, 2),
                            child: Column(
                              children: task.subtasks.map((sub) {
                                return InkWell(
                                  onTap: () => widget.onToggleSubtask(sub.id),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 5),
                                    child: Row(
                                      children: [
                                        Icon(
                                          sub.isCompleted
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                  .radio_button_unchecked_rounded,
                                          size: 15,
                                          color: sub.isCompleted
                                              ? VesperColors.amber
                                              : VesperColors.textTertiary,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            sub.title,
                                            style: VesperText.sans(
                                              size: 13,
                                              color: sub.isCompleted
                                                  ? VesperColors.textTertiary
                                                  : VesperColors.textSecondary,
                                              decoration: sub.isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              decorationColor:
                                                  VesperColors.textTertiary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          )
                        : const SizedBox.shrink(),
                    crossFadeState: _subtasksExpanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 220),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: VesperText.sans(
            size: 11.5,
            weight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SwipeReveal extends StatelessWidget {
  const _SwipeReveal({
    required this.alignment,
    required this.color,
    required this.iconColor,
    required this.icon,
    required this.label,
  });

  final Alignment alignment;
  final Color color;
  final Color iconColor;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLeft) ...[
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: VesperText.sans(
                size: 13,
                weight: FontWeight.w600,
                color: iconColor,
              ),
            ),
          ] else ...[
            Text(
              label,
              style: VesperText.sans(
                size: 13,
                weight: FontWeight.w600,
                color: iconColor,
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, color: iconColor, size: 20),
          ],
        ],
      ),
    );
  }
}
