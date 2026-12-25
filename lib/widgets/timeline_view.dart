import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import 'time_block_editor_sheet.dart';

class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.store,
    required this.selectedDate,
    required this.onSelectedDateChanged,
    required this.onStartFocus,
  });

  final VesperStore store;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectedDateChanged;
  final ValueChanged<TimeBlock> onStartFocus;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  static const double _hourHeight = 76.0;
  static const double _gutterWidth = 58.0;
  static const double _timelineTopPad = 14.0;
  static const double _timelineBottomPad = 132.0;

  final ScrollController _scrollCtrl = ScrollController();
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  bool _hasAutoScrolled = false;

  // Live drag / resize state
  String? _activeBlockId;
  bool _isResizing = false;
  int? _previewStartMinutes;
  int? _previewDurationMinutes;
  double _dragStartDy = 0;
  int _dragOriginStart = 0;
  int _dragOriginDuration = 0;
  int _lastHapticMinute = -1;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollNearCurrentTime(animate: false);
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isViewingToday => _isSameDay(widget.selectedDate, _now);

  void _scrollNearCurrentTime({bool animate = true}) {
    if (!mounted || !_scrollCtrl.hasClients) return;
    final targetMinute = _isViewingToday
        ? (_now.hour * 60 + _now.minute - 90).clamp(0, 1200)
        : 8 * 60;
    final targetOffset = ((targetMinute / 60.0) * _hourHeight)
        .clamp(0.0, _scrollCtrl.position.maxScrollExtent);

    if (animate) {
      _scrollCtrl.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else if (!_hasAutoScrolled) {
      _scrollCtrl.jumpTo(targetOffset);
      _hasAutoScrolled = true;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.selectedDate,
      firstDate: _now.subtract(const Duration(days: 365)),
      lastDate: _now.add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    final normalized = DateTime(picked.year, picked.month, picked.day);
    widget.onSelectedDateChanged(normalized);
  }

  void _shiftDay(int delta) {
    HapticFeedback.selectionClick();
    final d = widget.selectedDate;
    widget.onSelectedDateChanged(DateTime(d.year, d.month, d.day + delta));
  }

  void _jumpToToday() {
    HapticFeedback.selectionClick();
    final today = DateTime(_now.year, _now.month, _now.day);
    widget.onSelectedDateChanged(today);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollNearCurrentTime(animate: true);
    });
  }

  void _onTapEmptySlot(double localY) {
    final adjustedY = (localY - _timelineTopPad).clamp(0.0, _hourHeight * 24);
    final rawMinutes = ((adjustedY / _hourHeight) * 60).round();
    final snapped = TimeBlock.snapTo15(rawMinutes);
    HapticFeedback.selectionClick();
    showTimeBlockEditorSheet(
      context: context,
      store: widget.store,
      selectedDate: widget.selectedDate,
      initialStartMinutes: snapped,
      onStartFocus: widget.onStartFocus,
    );
  }

  void _beginDrag(TimeBlock block, LongPressStartDetails details) {
    HapticFeedback.mediumImpact();
    setState(() {
      _activeBlockId = block.id;
      _isResizing = false;
      _dragStartDy = details.globalPosition.dy;
      _dragOriginStart = block.startMinutes;
      _dragOriginDuration = block.durationMinutes;
      _previewStartMinutes = block.startMinutes;
      _previewDurationMinutes = block.durationMinutes;
      _lastHapticMinute = block.startMinutes;
    });
  }

  void _updateDrag(LongPressMoveUpdateDetails details) {
    if (_activeBlockId == null || _isResizing) return;
    final dy = details.globalPosition.dy - _dragStartDy;
    final deltaMins = (dy / _hourHeight) * 60.0;
    final maxStart = (1440 - _dragOriginDuration).clamp(0, 1425);
    final snappedStart =
        TimeBlock.snapTo15((_dragOriginStart + deltaMins).round())
            .clamp(0, maxStart);

    if (snappedStart != _lastHapticMinute) {
      HapticFeedback.selectionClick();
      _lastHapticMinute = snappedStart;
    }
    setState(() {
      _previewStartMinutes = snappedStart;
    });
  }

  Future<void> _endDrag(TimeBlock block) async {
    final nextStart = _previewStartMinutes;
    setState(() {
      _activeBlockId = null;
      _isResizing = false;
      _previewStartMinutes = null;
      _previewDurationMinutes = null;
    });
    if (nextStart == null || nextStart == block.startMinutes) return;
    HapticFeedback.lightImpact();

    if (block.recurrence == RecurrenceRule.none) {
      await widget.store.updateTimeBlock(block.copyWith(startMinutes: nextStart));
    } else {
      await widget.store.updateTimeBlock(
        block.copyWith(startMinutes: nextStart),
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1900),
        content: Text(
          'Moved "${block.title}" to ${TimeBlock.formatMinutes(nextStart)}',
        ),
      ),
    );
  }

  void _beginResize(TimeBlock block, DragStartDetails details) {
    HapticFeedback.lightImpact();
    setState(() {
      _activeBlockId = block.id;
      _isResizing = true;
      _dragStartDy = details.globalPosition.dy;
      _dragOriginStart = block.startMinutes;
      _dragOriginDuration = block.durationMinutes;
      _previewStartMinutes = block.startMinutes;
      _previewDurationMinutes = block.durationMinutes;
      _lastHapticMinute = block.durationMinutes;
    });
  }

  void _updateResize(DragUpdateDetails details) {
    if (_activeBlockId == null || !_isResizing) return;
    final dy = details.globalPosition.dy - _dragStartDy;
    final deltaMins = (dy / _hourHeight) * 60.0;
    final maxDur = (1440 - _dragOriginStart).clamp(15, 1440);
    final rawDur = (_dragOriginDuration + deltaMins).round();
    final snappedDur = (((rawDur + 7.5) ~/ 15) * 15).clamp(15, maxDur);

    if (snappedDur != _lastHapticMinute) {
      HapticFeedback.selectionClick();
      _lastHapticMinute = snappedDur;
    }
    setState(() {
      _previewDurationMinutes = snappedDur;
    });
  }

  Future<void> _endResize(TimeBlock block) async {
    final nextDur = _previewDurationMinutes;
    setState(() {
      _activeBlockId = null;
      _isResizing = false;
      _previewStartMinutes = null;
      _previewDurationMinutes = null;
    });
    if (nextDur == null || nextDur == block.durationMinutes) return;
    HapticFeedback.lightImpact();
    await widget.store.updateTimeBlock(block.copyWith(durationMinutes: nextDur));
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1900),
        content: Text(
          'Resized "${block.title}" to ${TimeBlock.formatDuration(nextDur)}',
        ),
      ),
    );
  }

  /// Assigns column lanes so overlapping blocks display side-by-side cleanly.
  List<_PlacedBlock> _computeLayout(List<TimeBlock> blocks) {
    if (blocks.isEmpty) return const [];

    final sorted = List<TimeBlock>.from(blocks)
      ..sort((a, b) {
        final s = _effectiveStart(a).compareTo(_effectiveStart(b));
        if (s != 0) return s;
        return _effectiveDuration(b).compareTo(_effectiveDuration(a));
      });

    final placed = <_PlacedBlock>[];
    var cluster = <TimeBlock>[];
    var clusterEnd = -1;

    void flushCluster() {
      if (cluster.isEmpty) return;
      final laneEnds = <int>[];
      final blockLanes = <String, int>{};

      for (final b in cluster) {
        final start = _effectiveStart(b);
        final end = start + _effectiveDuration(b);
        var assignedLane = -1;
        for (var i = 0; i < laneEnds.length; i++) {
          if (laneEnds[i] <= start) {
            assignedLane = i;
            laneEnds[i] = end;
            break;
          }
        }
        if (assignedLane == -1) {
          assignedLane = laneEnds.length;
          laneEnds.add(end);
        }
        blockLanes[b.id] = assignedLane;
      }

      final laneCount = laneEnds.length;
      for (final b in cluster) {
        placed.add(
          _PlacedBlock(
            block: b,
            lane: blockLanes[b.id] ?? 0,
            laneCount: laneCount,
          ),
        );
      }
      cluster = [];
      clusterEnd = -1;
    }

    for (final b in sorted) {
      final start = _effectiveStart(b);
      final end = start + _effectiveDuration(b);
      if (cluster.isEmpty || start < clusterEnd) {
        cluster.add(b);
        if (end > clusterEnd) clusterEnd = end;
      } else {
        flushCluster();
        cluster.add(b);
        clusterEnd = end;
      }
    }
    flushCluster();
    return placed;
  }

  int _effectiveStart(TimeBlock block) =>
      _activeBlockId == block.id && _previewStartMinutes != null
          ? _previewStartMinutes!
          : block.startMinutes;

  int _effectiveDuration(TimeBlock block) =>
      _activeBlockId == block.id && _previewDurationMinutes != null
          ? _previewDurationMinutes!
          : block.durationMinutes;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final date = widget.selectedDate;
    final blocks = store.timeBlocksForDate(date);
    final plannedMins = store.plannedMinutesForDate(date);
    final freeMins = store.freeMinutesForDate(date);
    final overlappingIds = store.overlappingBlockIdsForDate(date);
    final placedBlocks = _computeLayout(blocks);

    final isToday = _isViewingToday;
    final dateLabel = isToday
        ? 'Today · ${DateFormat('MMM d').format(date)}'
        : _isSameDay(date, _now.add(const Duration(days: 1)))
            ? 'Tomorrow · ${DateFormat('MMM d').format(date)}'
            : _isSameDay(date, _now.subtract(const Duration(days: 1)))
                ? 'Yesterday · ${DateFormat('MMM d').format(date)}'
                : DateFormat('EEE, MMM d').format(date);

    final nowMinutes = _now.hour * 60 + _now.minute;
    final nowTop = _timelineTopPad + (nowMinutes / 60.0) * _hourHeight;
    final gridHeight = _hourHeight * 24 + _timelineTopPad + _timelineBottomPad;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline heading + Date navigation + Summary cards + Add button
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Your Timeline',
                      style: VesperText.serif(
                        size: 30,
                        letterSpacing: -0.4,
                        height: 1.05,
                      ),
                    ),
                  ),
                  if (!isToday)
                    TextButton(
                      onPressed: _jumpToToday,
                      style: TextButton.styleFrom(
                        foregroundColor: VesperColors.amberLight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Today',
                        style: VesperText.sans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Date Navigation Pill
              Row(
                children: [
                  _NavArrowButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Previous day',
                    onTap: () => _shiftDay(-1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Material(
                      color: VesperColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(13),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: VesperColors.hairline),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                size: 14,
                                color: VesperColors.amber,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                dateLabel,
                                style: VesperText.sans(
                                  size: 13,
                                  weight: FontWeight.w600,
                                  color: VesperColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _NavArrowButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Next day',
                    onTap: () => _shiftDay(1),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Two compact summary cards: Planned Time & Free Time
              Row(
                children: [
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'PLANNED TIME',
                      value: TimeBlock.formatDuration(plannedMins),
                      subtitle: '${blocks.length} block${blocks.length == 1 ? '' : 's'}',
                      accent: VesperColors.amber,
                      icon: Icons.view_timeline_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryMetricCard(
                      label: 'FREE TIME',
                      value: TimeBlock.formatDuration(freeMins),
                      subtitle: overlappingIds.isNotEmpty
                          ? '${overlappingIds.length} overlap'
                          : 'Available',
                      accent: overlappingIds.isNotEmpty
                          ? VesperColors.terracotta
                          : VesperColors.sage,
                      icon: overlappingIds.isNotEmpty
                          ? Icons.warning_amber_rounded
                          : Icons.hourglass_empty_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Prominent Add Time Block button
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    showTimeBlockEditorSheet(
                      context: context,
                      store: store,
                      selectedDate: date,
                      onStartFocus: widget.onStartFocus,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VesperColors.amber,
                    foregroundColor: VesperColors.oled,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: Text(
                    'Add Time Block',
                    style: VesperText.sans(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: VesperColors.oled,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const Divider(color: VesperColors.divider, height: 1),

        // Scrollable 24-hour timeline grid
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth =
                    math.max(120.0, constraints.maxWidth - _gutterWidth - 16);

                return SizedBox(
                  height: gridHeight,
                  width: constraints.maxWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Empty-slot tap detector + dashed horizontal hour separators
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapUp: (details) =>
                              _onTapEmptySlot(details.localPosition.dy),
                          child: CustomPaint(
                            painter: _TimelineGridPainter(
                              hourHeight: _hourHeight,
                              gutterWidth: _gutterWidth,
                              topPadding: _timelineTopPad,
                            ),
                          ),
                        ),
                      ),

                      // Hourly labels on the left
                      for (var hour = 0; hour <= 23; hour++)
                        Positioned(
                          left: 0,
                          top: _timelineTopPad + hour * _hourHeight - 7,
                          width: _gutterWidth - 8,
                          child: Text(
                            TimeBlock.formatHourLabel(hour),
                            textAlign: TextAlign.right,
                            style: VesperText.mono(
                              size: 10.5,
                              color: isToday && hour == _now.hour
                                  ? VesperColors.amberLight
                                  : VesperColors.textTertiary,
                            ),
                          ),
                        ),

                      // Positioned time blocks
                      for (final placed in placedBlocks)
                        _buildBlockCard(
                          context: context,
                          placed: placed,
                          trackWidth: trackWidth,
                          isOverlapping:
                              overlappingIds.contains(placed.block.id),
                        ),

                      // Real-time current-time horizontal indicator
                      if (isToday)
                        Positioned(
                          left: _gutterWidth - 4,
                          right: 12,
                          top: nowTop - 8,
                          child: IgnorePointer(
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: VesperColors.amber,
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 1.6,
                                    color: VesperColors.amber,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: VesperColors.amber,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    DateFormat('h:mm').format(_now),
                                    style: VesperText.mono(
                                      size: 9.5,
                                      weight: FontWeight.w600,
                                      color: VesperColors.oled,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBlockCard({
    required BuildContext context,
    required _PlacedBlock placed,
    required double trackWidth,
    required bool isOverlapping,
  }) {
    final block = placed.block;
    final category = widget.store.categoryById(block.categoryId);
    final accent = category.color;
    final isActive = _activeBlockId == block.id;
    final isCompleted = block.isCompletedOn(widget.selectedDate);
    final startMins = _effectiveStart(block);
    final durMins = _effectiveDuration(block);

    final top = _timelineTopPad + (startMins / 60.0) * _hourHeight;
    final rawHeight = (durMins / 60.0) * _hourHeight - 3;
    final height = math.max(rawHeight, 22.0);
    final gap = placed.laneCount > 1 ? 5.0 : 0.0;
    final laneWidth =
        (trackWidth - gap * (placed.laneCount - 1)) / placed.laneCount;
    final left = _gutterWidth + placed.lane * (laneWidth + gap);

    final isCompact = height < 46;
    final isTiny = height < 30;
    final linkedTask = widget.store.taskById(block.taskId);

    return AnimatedPositioned(
      duration: isActive
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      top: top,
      left: left,
      width: math.max(48.0, laneWidth),
      height: height,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          showTimeBlockEditorSheet(
            context: context,
            store: widget.store,
            selectedDate: widget.selectedDate,
            existingBlock: block,
            onStartFocus: widget.onStartFocus,
          );
        },
        onLongPressStart: (details) => _beginDrag(block, details),
        onLongPressMoveUpdate: _updateDrag,
        onLongPressEnd: (_) => _endDrag(block),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: isCompleted
                ? VesperColors.surfaceBase
                : Color.alphaBlend(
                    accent.withValues(alpha: isActive ? 0.24 : 0.14),
                    VesperColors.surfaceElevated,
                  ),
            borderRadius: BorderRadius.circular(isTiny ? 8 : 13),
            border: Border.all(
              color: isActive
                  ? VesperColors.amberLight.withValues(alpha: 0.75)
                  : isOverlapping
                      ? VesperColors.terracotta.withValues(alpha: 0.65)
                      : accent.withValues(alpha: isCompleted ? 0.22 : 0.32),
              width: isActive ? 1.4 : 1.0,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              // Vertical category accent bar
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: ColoredBox(
                  color: isCompleted
                      ? accent.withValues(alpha: 0.35)
                      : accent,
                ),
              ),

              // Main content
              Padding(
                padding: EdgeInsets.fromLTRB(
                  10,
                  isTiny ? 2 : (isCompact ? 4 : 7),
                  8,
                  isTiny ? 2 : 7,
                ),
                child: Row(
                  crossAxisAlignment: isCompact
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    // Text stack
                    Expanded(
                      child: isTiny
                          ? Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    block.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: VesperText.sans(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: isCompleted
                                          ? VesperColors.textTertiary
                                          : VesperColors.textPrimary,
                                      decoration: isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  TimeBlock.formatMinutes(startMins),
                                  style: VesperText.mono(
                                    size: 9.5,
                                    color: VesperColors.textSecondary,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        block.title,
                                        maxLines: height > 90 ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VesperText.sans(
                                          size: isCompact ? 12 : 13.5,
                                          weight: FontWeight.w600,
                                          color: isCompleted
                                              ? VesperColors.textTertiary
                                              : VesperColors.textPrimary,
                                          decoration: isCompleted
                                              ? TextDecoration.lineThrough
                                              : null,
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        isActive
                                            ? '${TimeBlock.formatMinutes(startMins)} – ${TimeBlock.formatMinutes((startMins + durMins).clamp(0, 1440))} · ${TimeBlock.formatDuration(durMins)}'
                                            : '${TimeBlock.formatMinutes(startMins)} – ${TimeBlock.formatMinutes((startMins + durMins).clamp(0, 1440))}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VesperText.mono(
                                          size: 10,
                                          color: isActive
                                              ? VesperColors.amberLight
                                              : isOverlapping
                                                  ? VesperColors.terracotta
                                                  : VesperColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (block.recurrence !=
                                        RecurrenceRule.none) ...[
                                      const SizedBox(width: 5),
                                      const Icon(
                                        Icons.repeat_rounded,
                                        size: 11,
                                        color: VesperColors.textTertiary,
                                      ),
                                    ],
                                    if (block.reminderMinutesBefore != null) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.notifications_none_rounded,
                                        size: 11,
                                        color: VesperColors.textTertiary,
                                      ),
                                    ],
                                    if (linkedTask != null) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.link_rounded,
                                        size: 11.5,
                                        color: VesperColors.amberMuted,
                                      ),
                                    ],
                                  ],
                                ),
                                if (height > 92 && block.notes.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    block.notes,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: VesperText.sans(
                                      size: 11.5,
                                      color: VesperColors.textTertiary,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),

                    // Right quick actions
                    if (!isTiny) ...[
                      const SizedBox(width: 4),
                      if (!isCompleted && !isCompact)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onStartFocus(block);
                          },
                          behavior: HitTestBehavior.opaque,
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 17,
                              color: VesperColors.amberLight,
                            ),
                          ),
                        ),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.store.toggleTimeBlockCompleted(
                            block.id,
                            widget.selectedDate,
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: isCompleted
                                ? VesperColors.amber
                                : accent.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Bottom resize handle
              if (!isTiny)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 0,
                  height: 12,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (d) => _beginResize(block, d),
                    onVerticalDragUpdate: _updateResize,
                    onVerticalDragEnd: (_) => _endResize(block),
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 2.6,
                        decoration: BoxDecoration(
                          color: isActive && _isResizing
                              ? VesperColors.amberLight
                              : accent.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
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

class _PlacedBlock {
  const _PlacedBlock({
    required this.block,
    required this.lane,
    required this.laneCount,
  });

  final TimeBlock block;
  final int lane;
  final int laneCount;
}

class _TimelineGridPainter extends CustomPainter {
  const _TimelineGridPainter({
    required this.hourHeight,
    required this.gutterWidth,
    required this.topPadding,
  });

  final double hourHeight;
  final double gutterWidth;
  final double topPadding;

  @override
  void paint(Canvas canvas, Size size) {
    final hourPaint = Paint()
      ..color = VesperColors.hairlineStrong.withValues(alpha: 0.72)
      ..strokeWidth = 0.8;

    final halfHourPaint = Paint()
      ..color = VesperColors.hairline.withValues(alpha: 0.55)
      ..strokeWidth = 0.6;

    final startX = gutterWidth;
    final endX = size.width - 12;

    for (var hour = 0; hour <= 24; hour++) {
      final y = topPadding + hour * hourHeight;
      _drawDashedLine(canvas, startX, endX, y, hourPaint, dash: 4, gap: 4);

      if (hour < 24) {
        final halfY = y + hourHeight / 2;
        _drawDashedLine(
          canvas,
          startX,
          endX,
          halfY,
          halfHourPaint,
          dash: 2,
          gap: 6,
        );
      }
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    double startX,
    double endX,
    double y,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    var x = startX;
    while (x < endX) {
      final x2 = math.min(x + dash, endX);
      canvas.drawLine(Offset(x, y), Offset(x2, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TimelineGridPainter oldDelegate) =>
      oldDelegate.hourHeight != hourHeight ||
      oldDelegate.gutterWidth != gutterWidth ||
      oldDelegate.topPadding != topPadding;
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accent,
    required this.icon,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VesperText.label(
                    size: 9.2,
                    letterSpacing: 1.0,
                    color: VesperColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: VesperText.mono(
                    size: 16,
                    weight: FontWeight.w600,
                    color: VesperColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: VesperText.sans(
                    size: 10.5,
                    color: accent == VesperColors.terracotta
                        ? VesperColors.terracotta
                        : VesperColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  const _NavArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: VesperColors.hairline),
            ),
            child: Icon(
              icon,
              size: 20,
              color: VesperColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
