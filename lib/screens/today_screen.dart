import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_motion.dart';
import '../theme/vesper_theme.dart';
import '../widgets/daily_progress_ring.dart';
import '../widgets/filter_sort_sheet.dart';
import '../widgets/task_card.dart';
import '../widgets/task_editor_sheet.dart';
import '../widgets/timeline_view.dart';
import '../widgets/vesper_mascot.dart';

enum TodayViewMode { tasks, timeline }

class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.store,
    required this.onStartFocus,
    this.onStartFocusBlock,
    this.mode = TodayViewMode.tasks,
    this.onModeChanged,
    this.timelineDate,
    this.onTimelineDateChanged,
  });

  final VesperStore store;
  final ValueChanged<TodoTask> onStartFocus;
  final ValueChanged<TimeBlock>? onStartFocusBlock;
  final TodayViewMode mode;
  final ValueChanged<TodayViewMode>? onModeChanged;
  final DateTime? timelineDate;
  final ValueChanged<DateTime>? onTimelineDateChanged;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchOpen = false;
  String _searchQuery = '';
  String? _selectedCategoryId;
  TaskViewFilter _filter = const TaskViewFilter();
  bool _showCompletedSection = false;
  bool _showOverdueSection = true;
  late DateTime _localTimelineDate;
  late TodayViewMode _localMode;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _localTimelineDate = DateTime(now.year, now.month, now.day);
    _localMode = widget.mode;
  }

  TodayViewMode get _activeMode =>
      widget.onModeChanged != null ? widget.mode : _localMode;

  DateTime get _activeTimelineDate =>
      widget.timelineDate ?? _localTimelineDate;

  void _setMode(TodayViewMode mode) {
    if (_activeMode == mode) return;
    HapticFeedback.selectionClick();
    if (widget.onModeChanged != null) {
      widget.onModeChanged!(mode);
    } else {
      setState(() => _localMode = mode);
    }
  }

  void _setTimelineDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (widget.onTimelineDateChanged != null) {
      widget.onTimelineDateChanged!(normalized);
    } else {
      setState(() => _localTimelineDate = normalized);
    }
  }

  void _handleStartFocusBlock(TimeBlock block) {
    if (widget.onStartFocusBlock != null) {
      widget.onStartFocusBlock!(block);
      return;
    }
    final linked = widget.store.taskById(block.taskId);
    if (linked != null) {
      widget.onStartFocus(linked);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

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

  void _handleToggle(TodoTask task) async {
    final wasDone = task.isCompleted;
    await widget.store.toggleTaskCompleted(task.id);
    if (!mounted) return;
    if (!wasDone) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2200),
          content: Text('Completed "${task.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.store.toggleTaskCompleted(task.id),
          ),
        ),
      );
    }
  }

  Future<void> _openFilterSheet() async {
    final next = await showFilterSortSheet(context: context, current: _filter);
    if (next != null) {
      setState(() => _filter = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final allMatching = store.queryTasks(
      search: _searchQuery,
      categoryId: _selectedCategoryId,
      priority: _filter.priority,
      sort: _filter.sort,
    );

    final now = DateTime.now();
    final isSearching = _searchQuery.trim().isNotEmpty;

    final overdueTasks = allMatching
        .where((t) => !t.isCompleted && t.isOverdue && !t.isDueToday)
        .toList();

    final todayActive = isSearching
        ? allMatching.where((t) => !t.isCompleted).toList()
        : allMatching
            .where((t) => !t.isCompleted && t.isDueToday)
            .toList();

    final completedTasks = isSearching
        ? allMatching.where((t) => t.isCompleted).toList()
        : allMatching.where((t) {
            if (!t.isCompleted) return false;
            final completedToday = t.completedAt != null &&
                t.completedAt!.year == now.year &&
                t.completedAt!.month == now.month &&
                t.completedAt!.day == now.day;
            return t.isDueToday || completedToday;
          }).toList();

    final totalToday = store.todayTotalCount;
    final doneToday = store.todayCompletedCount;
    final progress = totalToday == 0 ? 0.0 : doneToday / totalToday;

    final isTimeline = _activeMode == TodayViewMode.timeline;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Shared top header & segmented switch
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const VesperMascot(size: 22),
                    const SizedBox(width: 7),
                    Text(
                      'VESPER',
                      style: VesperText.label(
                        size: 11,
                        letterSpacing: 2.2,
                        color: VesperColors.amber,
                      ),
                    ),
                    const Spacer(),
                    if (!isTimeline) ...[
                      _HeaderIconButton(
                        icon: _searchOpen
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        active: _searchOpen || _searchQuery.isNotEmpty,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _searchOpen = !_searchOpen;
                            if (!_searchOpen) {
                              _searchCtrl.clear();
                              _searchQuery = '';
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      _HeaderIconButton(
                        icon: Icons.tune_rounded,
                        active: _filter.hasActiveFilters,
                        onTap: _openFilterSheet,
                      ),
                    ] else
                      DailyProgressRing(
                        progress: progress,
                        label: '$doneToday/$totalToday',
                        size: 38,
                        strokeWidth: 2.4,
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Sleek Tasks | Timeline segmented control
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: VesperColors.hairline),
                  ),
                  child: Row(
                    children: [
                      _TodaySegmentTab(
                        label: 'Tasks',
                        icon: Icons.check_circle_outline_rounded,
                        selected: !isTimeline,
                        onTap: () => _setMode(TodayViewMode.tasks),
                      ),
                      _TodaySegmentTab(
                        label: 'Timeline',
                        icon: Icons.view_timeline_outlined,
                        selected: isTimeline,
                        onTap: () => _setMode(TodayViewMode.timeline),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: AnimatedSwitcher(
              duration: VesperMotion.duration(context, VesperMotion.normal),
              switchInCurve: VesperMotion.enter,
              switchOutCurve: VesperMotion.exit,
              transitionBuilder: (child, animation) =>
                  VesperMotion.fadeSlideBuilder(
                child,
                animation,
                beginOffset: Offset(isTimeline ? 0.035 : -0.035, 0),
              ),
              child: isTimeline
                  ? TimelineView(
                      key: const ValueKey('today_timeline_view'),
                      store: store,
                      selectedDate: _activeTimelineDate,
                      onSelectedDateChanged: _setTimelineDate,
                      onStartFocus: _handleStartFocusBlock,
                    )
                  : CustomScrollView(
                      key: const ValueKey('today_tasks_view'),
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      slivers: [
                        // Editorial Greeting Header
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _greeting(),
                                        style: VesperText.serif(
                                          size: 38,
                                          letterSpacing: -0.6,
                                          height: 1.02,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${DateFormat('EEEE, MMMM d').format(now)} · ${todayActive.length} left',
                                        style: VesperText.sans(
                                          size: 13,
                                          color: VesperColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                DailyProgressRing(
                                  progress: progress,
                                  label: '$doneToday/$totalToday',
                                  size: 50,
                                  strokeWidth: 2.8,
                                ),
                              ],
                            ),
                          ),
                        ),

          // Expandable search bar
          SliverToBoxAdapter(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: _searchOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: VesperText.sans(size: 14.5),
                        decoration: InputDecoration(
                          hintText: 'Search all tasks, notes, or lists…',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 19,
                            color: VesperColors.textTertiary,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 17,
                                    color: VesperColors.textTertiary,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),

          // Category filter pills
          SliverToBoxAdapter(
            child: SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                physics: const BouncingScrollPhysics(),
                children: [
                  _CategoryPill(
                    label: 'All',
                    dotColor: VesperColors.amber,
                    selected: _selectedCategoryId == null,
                    onTap: () => setState(() => _selectedCategoryId = null),
                  ),
                  ...store.categories.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _CategoryPill(
                        label: cat.name,
                        dotColor: cat.color,
                        selected: _selectedCategoryId == cat.id,
                        onTap: () => setState(() {
                          _selectedCategoryId =
                              _selectedCategoryId == cat.id ? null : cat.id;
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Active sort/filter badge strip
          if (_filter.hasActiveFilters)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (_filter.sort != TaskSort.manual)
                      _ActiveFilterTag(
                        label: 'Sort: ${_filter.sort.label}',
                        onClear: () => setState(
                          () => _filter = _filter.copyWith(sort: TaskSort.manual),
                        ),
                      ),
                    if (_filter.priority != null)
                      _ActiveFilterTag(
                        label: '${_filter.priority!.label} Priority',
                        onClear: () => setState(
                          () => _filter = _filter.copyWith(clearPriority: true),
                        ),
                      ),
                    if (!_filter.showCompleted)
                      _ActiveFilterTag(
                        label: 'Completed hidden',
                        onClear: () => setState(
                          () => _filter = _filter.copyWith(showCompleted: true),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 16)),

          // Overdue Section (hidden while actively searching globally)
          if (!isSearching && overdueTasks.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(
                label: 'Overdue',
                count: overdueTasks.length,
                accent: VesperColors.terracotta,
                expanded: _showOverdueSection,
                onTap: () => setState(
                  () => _showOverdueSection = !_showOverdueSection,
                ),
              ),
            ),
            if (_showOverdueSection)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  itemCount: overdueTasks.length,
                  itemBuilder: (context, index) {
                    final task = overdueTasks[index];
                    return TaskCard(
                      task: task,
                      category: store.categoryById(task.categoryId),
                      onToggle: () => _handleToggle(task),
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
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
          ],

          // Today / Search Results Section Header
          SliverToBoxAdapter(
            child: _SectionHeader(
              label: isSearching ? 'Results' : 'Today',
              count: todayActive.length,
              accent: VesperColors.amber,
            ),
          ),

          if (todayActive.isEmpty)
            SliverToBoxAdapter(
              child: _EmptyCalmCard(
                icon: isSearching
                    ? Icons.search_off_rounded
                    : Icons.nights_stay_outlined,
                title: isSearching ? 'No matching tasks' : 'Clear horizon',
                subtitle: isSearching
                    ? 'Try another keyword or clear active filters.'
                    : 'Everything scheduled for today is complete. Tap + to capture a new thought.',
              ),
            )
          else if (!isSearching &&
              _filter.sort == TaskSort.manual &&
              _selectedCategoryId == null &&
              _filter.priority == null)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverReorderableList(
                itemCount: todayActive.length,
                onReorderItem: (oldIdx, newIdx) {
                  HapticFeedback.selectionClick();
                  store.reorderTaskSubset(todayActive, oldIdx, newIdx);
                },
                proxyDecorator: (child, index, animation) {
                  return Material(
                    color: Colors.transparent,
                    elevation: 10,
                    shadowColor: Colors.black,
                    child: child,
                  );
                },
                itemBuilder: (context, index) {
                  final task = todayActive[index];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey('reorder_${task.id}'),
                    index: index,
                    child: TaskCard(
                      task: task,
                      category: store.categoryById(task.categoryId),
                      onToggle: () => _handleToggle(task),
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
                    ),
                  );
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                itemCount: todayActive.length,
                itemBuilder: (context, index) {
                  final task = todayActive[index];
                  return TaskCard(
                    task: task,
                    category: store.categoryById(task.categoryId),
                    onToggle: () => _handleToggle(task),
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

          // Completed Section
          if (_filter.showCompleted && completedTasks.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SizedBox(height: 10)),
            SliverToBoxAdapter(
              child: _SectionHeader(
                label: 'Completed',
                count: completedTasks.length,
                accent: VesperColors.sage,
                expanded: _showCompletedSection,
                onTap: () => setState(
                  () => _showCompletedSection = !_showCompletedSection,
                ),
              ),
            ),
            if (_showCompletedSection)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList.builder(
                  itemCount: completedTasks.length,
                  itemBuilder: (context, index) {
                    final task = completedTasks[index];
                    return TaskCard(
                      task: task,
                      category: store.categoryById(task.categoryId),
                      onToggle: () => _handleToggle(task),
                      onDelete: () => _handleDelete(task),
                      onToggleSubtask: (subId) =>
                          store.toggleSubtask(task.id, subId),
                      onTap: () => showTaskEditorSheet(
                        context: context,
                        store: store,
                        existingTask: task,
                      ),
                    );
                  },
                ),
              ),
          ],

          const SliverToBoxAdapter(child: SizedBox(height: 112)),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodaySegmentTab extends StatelessWidget {
  const _TodaySegmentTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? VesperColors.surfaceRaised : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            border: selected
                ? Border.all(color: VesperColors.hairlineStrong)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? VesperColors.amberLight
                    : VesperColors.textTertiary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: VesperText.sans(
                  size: 12.5,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? VesperColors.textPrimary
                      : VesperColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? VesperColors.amberSoftStrong : VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? VesperColors.amber.withValues(alpha: 0.45)
                  : VesperColors.hairline,
            ),
          ),
          child: Icon(
            icon,
            size: 19,
            color: active ? VesperColors.amberLight : VesperColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? VesperColors.surfaceRaised
              : VesperColors.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? VesperColors.hairlineStrong : VesperColors.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? dotColor : dotColor.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(width: 7),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.count,
    required this.accent,
    this.expanded,
    this.onTap,
  });

  final String label;
  final int count;
  final Color accent;
  final bool? expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Padding(
      padding: const EdgeInsets.fromLTRB(22, 2, 20, 10),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
          ),
          const SizedBox(width: 8),
          Text(
            label.toUpperCase(),
            style: VesperText.label(
              size: 11,
              letterSpacing: 1.4,
              color: VesperColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: VesperText.mono(
              size: 11,
              color: VesperColors.textTertiary,
            ),
          ),
          const Spacer(),
          if (expanded != null)
            Icon(
              expanded!
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: VesperColors.textTertiary,
            ),
        ],
      ),
    );
    if (onTap == null) return child;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: child,
    );
  }
}

class _ActiveFilterTag extends StatelessWidget {
  const _ActiveFilterTag({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onClear,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: VesperColors.amberSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: VesperText.sans(
                size: 11.5,
                weight: FontWeight.w500,
                color: VesperColors.amberLight,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(
              Icons.close_rounded,
              size: 13,
              color: VesperColors.amberLight,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCalmCard extends StatelessWidget {
  const _EmptyCalmCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: VesperColors.surfaceBase,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: VesperColors.amberSoft,
            ),
            child: Icon(icon, color: VesperColors.amber, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: VesperText.serif(size: 24, color: VesperColors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: VesperText.sans(
              size: 13,
              color: VesperColors.textTertiary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
