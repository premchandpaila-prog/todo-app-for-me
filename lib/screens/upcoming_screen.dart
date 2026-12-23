import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import '../widgets/task_card.dart';
import '../widgets/task_editor_sheet.dart';

class UpcomingScreen extends StatefulWidget {
  const UpcomingScreen({
    super.key,
    required this.store,
    required this.onStartFocus,
  });

  final VesperStore store;
  final ValueChanged<TodoTask> onStartFocus;

  @override
  State<UpcomingScreen> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<UpcomingScreen> {
  DateTime? _selectedDate;

  void _handleDelete(TodoTask task) async {
    final removed = await widget.store.deleteTask(task.id);
    if (!mounted || removed == null) return;
    ScaffoldMessenger.of(context).clearSnackBars();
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

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List<DateTime>.generate(
      14,
      (i) => today.add(Duration(days: i)),
    );

    final activeTasks = store.queryTasks(
      isCompleted: false,
      sort: TaskSort.dueDate,
    );

    // Group tasks chronologically
    final sections = <_DayGroup>[];
    if (_selectedDate != null) {
      final d = _selectedDate!;
      final label = _isSameDay(d, today)
          ? 'Today'
          : _isSameDay(d, today.add(const Duration(days: 1)))
              ? 'Tomorrow'
              : DateFormat('EEEE, MMM d').format(d);
      sections.add(
        _DayGroup(
          label: label,
          date: d,
          tasks: activeTasks.where((t) => t.isDueOn(d)).toList(),
        ),
      );
    } else {
      final overdue =
          activeTasks.where((t) => t.isOverdue && !t.isDueToday).toList();
      if (overdue.isNotEmpty) {
        sections.add(_DayGroup(
          label: 'Overdue',
          accent: VesperColors.terracotta,
          tasks: overdue,
        ));
      }
      for (var i = 0; i < 7; i++) {
        final d = today.add(Duration(days: i));
        final dayTasks = activeTasks.where((t) => t.isDueOn(d)).toList();
        if (dayTasks.isNotEmpty || i <= 2) {
          final label = i == 0
              ? 'Today · ${DateFormat('MMM d').format(d)}'
              : i == 1
                  ? 'Tomorrow · ${DateFormat('MMM d').format(d)}'
                  : DateFormat('EEEE · MMM d').format(d);
          sections.add(_DayGroup(
            label: label,
            date: d,
            accent: i == 0 ? VesperColors.amber : VesperColors.textSecondary,
            tasks: dayTasks,
          ));
        }
      }
      final weekLimit = today.add(const Duration(days: 7));
      final later = activeTasks.where((t) {
        if (t.dueDate == null) return false;
        final dd = DateTime(t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
        return !dd.isBefore(weekLimit);
      }).toList();
      if (later.isNotEmpty) {
        sections.add(_DayGroup(label: 'Later', tasks: later));
      }
      final unscheduled = activeTasks.where((t) => t.dueDate == null).toList();
      if (unscheduled.isNotEmpty) {
        sections.add(_DayGroup(label: 'Someday', tasks: unscheduled));
      }
    }

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('MMMM yyyy').format(now).toUpperCase(),
                          style: VesperText.label(
                            size: 11,
                            letterSpacing: 1.8,
                            color: VesperColors.amber,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Upcoming',
                          style: VesperText.serif(size: 38, height: 1.02),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedDate != null)
                    TextButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedDate = null);
                      },
                      child: Text(
                        'Show all',
                        style: VesperText.sans(
                          size: 13,
                          weight: FontWeight.w600,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Horizontal 14-day calendar strip
          SliverToBoxAdapter(
            child: SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                physics: const BouncingScrollPhysics(),
                itemCount: days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final date = days[index];
                  final isToday = index == 0;
                  final isSelected = _selectedDate != null &&
                      _isSameDay(_selectedDate!, date);
                  final count = store.activeCountForDate(date);
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedDate = isSelected ? null : date;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 50,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? VesperColors.amber
                            : isToday
                                ? VesperColors.surfaceRaised
                                : VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isSelected
                              ? VesperColors.amber
                              : isToday
                                  ? VesperColors.amberMuted
                                  : VesperColors.hairline,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            DateFormat('E').format(date).substring(0, 2).toUpperCase(),
                            style: VesperText.label(
                              size: 9.5,
                              letterSpacing: 0.7,
                              color: isSelected
                                  ? VesperColors.oled.withValues(alpha: 0.75)
                                  : VesperColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${date.day}',
                            style: VesperText.mono(
                              size: 16,
                              weight: FontWeight.w600,
                              color: isSelected
                                  ? VesperColors.oled
                                  : VesperColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              count.clamp(0, 3),
                              (_) => Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? VesperColors.oled
                                      : VesperColors.amber,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 18)),

          // Grouped task sections
          for (final group in sections) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 16, 10),
                child: Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: group.accent ?? VesperColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      group.label,
                      style: VesperText.sans(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: group.accent == VesperColors.terracotta
                            ? VesperColors.terracotta
                            : VesperColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${group.tasks.length}',
                      style: VesperText.mono(
                        size: 11,
                        color: VesperColors.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    if (group.date != null)
                      IconButton(
                        tooltip: 'Schedule task on ${group.label}',
                        onPressed: () => showTaskEditorSheet(
                          context: context,
                          store: store,
                          initialDueDate: group.date,
                          onStartFocus: widget.onStartFocus,
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 30, minHeight: 30),
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 19,
                          color: VesperColors.amberMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (group.tasks.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: VesperColors.surfaceBase,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: VesperColors.divider),
                    ),
                    child: Text(
                      'Nothing scheduled yet.',
                      style: VesperText.sans(
                        size: 12.5,
                        color: VesperColors.textDisabled,
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  itemCount: group.tasks.length,
                  itemBuilder: (context, idx) {
                    final task = group.tasks[idx];
                    return TaskCard(
                      task: task,
                      category: store.categoryById(task.categoryId),
                      onToggle: () => store.toggleTaskCompleted(task.id),
                      onDelete: () => _handleDelete(task),
                      onToggleSubtask: (subId) =>
                          store.toggleSubtask(task.id, subId),
                      onStartFocus: () => widget.onStartFocus(task),
                      onTap: () => showTaskEditorSheet(
                        context: context,
                        store: store,
                        existingTask: task,
                        onStartFocus: widget.onStartFocus,
                      ),
                    );
                  },
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 4)),
          ],

          const SliverToBoxAdapter(child: SizedBox(height: 112)),
        ],
      ),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayGroup {
  const _DayGroup({
    required this.label,
    required this.tasks,
    this.date,
    this.accent,
  });

  final String label;
  final List<TodoTask> tasks;
  final DateTime? date;
  final Color? accent;
}
