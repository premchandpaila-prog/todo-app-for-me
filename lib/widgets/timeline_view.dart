import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import 'time_block_editor_sheet.dart';
import 'vesper_checkbox.dart';
import 'vesper_mascot.dart';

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

class _TimelineViewState extends State<TimelineView>
    with WidgetsBindingObserver {
  static const double _hourHeight = 80.0;
  static const double _gutterWidth = 68.0;
  static const double _timelineTopPad = 16.0;
  static const double _timelineBottomPad = 136.0;
  static const int _weekPageCenter = 520;

  static final DateFormat _monthFormat = DateFormat('MMMM yyyy');
  static final DateFormat _time12Format = DateFormat('h:mm a');

  final ScrollController _scrollCtrl = ScrollController();
  late final PageController _weekPageCtrl;
  late final ValueNotifier<DateTime> _nowNotifier;
  late final DateTime _anchorMonday;
  Timer? _clockTimer;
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
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    _nowNotifier = ValueNotifier<DateTime>(now);
    final today = DateTime(now.year, now.month, now.day);
    _anchorMonday = today.subtract(Duration(days: today.weekday - 1));
    _weekPageCtrl = PageController(
      initialPage: _weekPageForDate(widget.selectedDate),
    );

    _scheduleNextMinuteTick();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollNearCurrentTime(animate: false);
    });
  }

  void _scheduleNextMinuteTick() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    final millisUntilNextMinute =
        ((60 - now.second) * 1000) - now.millisecond + 25;
    _clockTimer = Timer(
      Duration(milliseconds: millisUntilNextMinute.clamp(100, 60100)),
      () {
        if (!mounted) return;
        _nowNotifier.value = DateTime.now();
        _scheduleNextMinuteTick();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _nowNotifier.value = DateTime.now();
      _scheduleNextMinuteTick();
    }
  }

  @override
  void didUpdateWidget(covariant TimelineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      final targetPage = _weekPageForDate(widget.selectedDate);
      if (_weekPageCtrl.hasClients) {
        final currentPage = _weekPageCtrl.page?.round() ?? _weekPageCenter;
        if (currentPage != targetPage) {
          final reduced = MediaQuery.disableAnimationsOf(context);
          if (reduced) {
            _weekPageCtrl.jumpToPage(targetPage);
          } else {
            _weekPageCtrl.animateToPage(
              targetPage,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            );
          }
        }
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _nowNotifier.dispose();
    _weekPageCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  DateTime get _now => _nowNotifier.value;

  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isViewingToday => _isSameDay(widget.selectedDate, _now);

  int _weekPageForDate(DateTime date) {
    final target = _dayOnly(date);
    final diffDays = target.difference(_anchorMonday).inDays;
    final weekOffset = (diffDays / 7).floor();
    return _weekPageCenter + weekOffset;
  }

  DateTime _mondayForPage(int page) {
    final weekOffset = page - _weekPageCenter;
    return _anchorMonday.add(Duration(days: weekOffset * 7));
  }

  void _scrollNearCurrentTime({bool animate = true}) {
    if (!mounted || !_scrollCtrl.hasClients) return;
    final now = _nowNotifier.value;
    final targetMinute = _isViewingToday
        ? (now.hour * 60 + now.minute - 90).clamp(0, 1200)
        : 8 * 60;
    final targetOffset = ((targetMinute / 60.0) * _hourHeight)
        .clamp(0.0, _scrollCtrl.position.maxScrollExtent);

    if (animate) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      if (reduced) {
        _scrollCtrl.jumpTo(targetOffset);
      } else {
        _scrollCtrl.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    } else if (!_hasAutoScrolled) {
      _scrollCtrl.jumpTo(targetOffset);
      _hasAutoScrolled = true;
    }
  }

  Future<void> _pickDate() async {
    final now = _now;
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.selectedDate,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    widget.onSelectedDateChanged(_dayOnly(picked));
  }

  void _jumpToToday() {
    HapticFeedback.selectionClick();
    final now = _now;
    widget.onSelectedDateChanged(_dayOnly(now));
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

  void _openAddForGap(FreeTimeGap gap) {
    HapticFeedback.selectionClick();
    final start = TimeBlock.snapTo15(gap.startMinutes)
        .clamp(0, TimeBlock.maxStartMinutes);
    final available = (gap.endMinutes - start).clamp(15, 1440 - start);
    final suggestedDuration = available.clamp(15, 60);
    showTimeBlockEditorSheet(
      context: context,
      store: widget.store,
      selectedDate: widget.selectedDate,
      initialStartMinutes: start,
      initialDurationMinutes: suggestedDuration,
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
    final maxStart =
        (1440 - _dragOriginDuration).clamp(0, TimeBlock.maxStartMinutes);
    final nextStart = TimeBlock.snapTo15((_dragOriginStart + deltaMins).round())
        .clamp(0, maxStart);

    if (nextStart != _lastHapticMinute) {
      HapticFeedback.selectionClick();
      _lastHapticMinute = nextStart;
    }
    setState(() {
      _previewStartMinutes = nextStart;
    });
  }

  Future<void> _endDrag(TimeBlock block) async {
    final previousStart = block.startMinutes;
    final nextStart = _previewStartMinutes;
    setState(() {
      _activeBlockId = null;
      _isResizing = false;
      _previewStartMinutes = null;
      _previewDurationMinutes = null;
    });
    if (nextStart == null || nextStart == previousStart) return;
    HapticFeedback.lightImpact();

    final updated = block.copyWith(startMinutes: nextStart);
    await widget.store.updateTimeBlock(updated);
    if (!mounted) return;
    final overlaps = widget.store.findOverlapsForCandidate(
      date: widget.selectedDate,
      startMinutes: updated.startMinutes,
      durationMinutes: updated.durationMinutes,
      excludeId: updated.id,
    );
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2800),
        content: Text(
          overlaps.isEmpty
              ? 'Moved "${block.title}" to ${TimeBlock.formatMinutes(nextStart)}'
              : 'Moved "${block.title}" to ${TimeBlock.formatMinutes(nextStart)} (overlaps ${overlaps.length})',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            widget.store.updateTimeBlock(
              block.copyWith(startMinutes: previousStart),
            );
          },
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
    final maxDur =
        (1440 - _dragOriginStart).clamp(TimeBlock.minDurationMinutes, 1440);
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
    final previousDur = block.durationMinutes;
    final nextDur = _previewDurationMinutes;
    setState(() {
      _activeBlockId = null;
      _isResizing = false;
      _previewStartMinutes = null;
      _previewDurationMinutes = null;
    });
    if (nextDur == null || nextDur == previousDur) return;
    HapticFeedback.lightImpact();
    await widget.store.updateTimeBlock(block.copyWith(durationMinutes: nextDur));
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2800),
        content: Text(
          'Resized "${block.title}" to ${TimeBlock.formatDuration(nextDur)}',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            widget.store.updateTimeBlock(
              block.copyWith(durationMinutes: previousDur),
            );
          },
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

  _BlockVisualState _visualStateFor({
    required TimeBlock block,
    required DateTime selectedDate,
    required DateTime now,
    required bool isCompleted,
    required bool isActiveFocus,
  }) {
    // Completed strictly takes precedence over active/now/overdue styling
    if (isCompleted) return _BlockVisualState.completed;
    if (isActiveFocus) return _BlockVisualState.activeFocus;

    final selectedDay = _dayOnly(selectedDate);
    final today = _dayOnly(now);
    final startMins = _effectiveStart(block);
    final endMins = startMins + _effectiveDuration(block);
    final nowMins = now.hour * 60 + now.minute;

    if (selectedDay.isBefore(today)) {
      return _BlockVisualState.overdue;
    }
    if (selectedDay.isAfter(today)) {
      return _BlockVisualState.upcoming;
    }
    if (nowMins >= startMins && nowMins < endMins) {
      return _BlockVisualState.now;
    }
    if (endMins <= nowMins) {
      return _BlockVisualState.overdue;
    }
    return _BlockVisualState.upcoming;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final date = widget.selectedDate;
    final blocks = store.timeBlocksForDate(date);
    final completedCount = blocks.where((b) => b.isCompletedOn(date)).length;
    final progress = blocks.isEmpty
        ? 0.0
        : (completedCount / blocks.length).clamp(0.0, 1.0);
    final plannedMins = VesperStore.plannedMinutesFromBlocks(blocks);
    final overlappingIds = VesperStore.overlappingBlockIdsFromBlocks(blocks);
    final placedBlocks = _computeLayout(blocks);
    final freeGaps =
        VesperStore.freeTimeGapsFromBlocks(blocks, minGapMinutes: 20);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    final isToday = _isViewingToday;
    final gridHeight = _hourHeight * 24 + _timelineTopPad + _timelineBottomPad;
    final monthTitle = _monthFormat.format(date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Compact Premium Timeline Header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: Align(
                        key: ValueKey(monthTitle),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          monthTitle,
                          style: VesperText.serif(
                            size: 27,
                            letterSpacing: -0.35,
                            height: 1.08,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!isToday) ...[
                    Material(
                      color: VesperColors.amberSoft,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: _jumpToToday,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: VesperColors.amber.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'Today',
                            style: VesperText.sans(
                              size: 11.5,
                              weight: FontWeight.w600,
                              color: VesperColors.amberLight,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  _CompactHeaderButton(
                    icon: Icons.calendar_today_rounded,
                    tooltip: 'Pick date',
                    onTap: _pickDate,
                  ),
                  const SizedBox(width: 6),
                  _CompactHeaderButton(
                    icon: Icons.add_rounded,
                    tooltip: 'Add time block',
                    accent: true,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      showTimeBlockEditorSheet(
                        context: context,
                        store: store,
                        selectedDate: date,
                        onStartFocus: widget.onStartFocus,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Horizontally swipeable weekly date selector
              SizedBox(
                height: 62,
                child: PageView.builder(
                  controller: _weekPageCtrl,
                  onPageChanged: (page) {
                    final monday = _mondayForPage(page);
                    final offset = widget.selectedDate.weekday - 1;
                    final nextDate = monday.add(Duration(days: offset));
                    if (!_isSameDay(nextDate, widget.selectedDate)) {
                      HapticFeedback.selectionClick();
                      widget.onSelectedDateChanged(nextDate);
                    }
                  },
                  itemBuilder: (context, page) {
                    final monday = _mondayForPage(page);
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (i) {
                        final day = monday.add(Duration(days: i));
                        final selected = _isSameDay(day, date);
                        final dayIsToday = _isSameDay(day, _now);
                        final hasBlocks = store.hasTimeBlocksOnDate(day);
                        return Expanded(
                          child: _WeekDayChip(
                            date: day,
                            selected: selected,
                            isToday: dayIsToday,
                            hasActivity: hasBlocks,
                            reducedMotion: reducedMotion,
                            onTap: () {
                              if (!selected) {
                                HapticFeedback.selectionClick();
                                widget.onSelectedDateChanged(day);
                              }
                            },
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),

              // Minimal Dynamic Daily Progress Section
              if (blocks.isNotEmpty) ...[
                const SizedBox(height: 10),
                _DailyProgressStrip(
                  completedCount: completedCount,
                  totalCount: blocks.length,
                  plannedMinutes: plannedMins,
                  overlapCount: overlappingIds.length,
                  progress: progress,
                  reducedMotion: reducedMotion,
                ),
              ],
            ],
          ),
        ),

        const Divider(color: VesperColors.divider, height: 1),

        // Scrollable chronological timeline grid
        Expanded(
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollCtrl,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final trackWidth = math.max(
                      120.0,
                      constraints.maxWidth - _gutterWidth - 14,
                    );

                    return SizedBox(
                      height: gridHeight,
                      width: constraints.maxWidth,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Empty-slot tap detector + refined chronological grid
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (details) =>
                                  _onTapEmptySlot(details.localPosition.dy),
                              child: RepaintBoundary(
                                child: ValueListenableBuilder<DateTime>(
                                  valueListenable: _nowNotifier,
                                  builder: (_, now, _) => CustomPaint(
                                    painter: _TimelineGridPainter(
                                      hourHeight: _hourHeight,
                                      gutterWidth: _gutterWidth,
                                      topPadding: _timelineTopPad,
                                      highlightHour: isToday ? now.hour : -1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Hourly labels on the left
                          for (var hour = 0; hour <= 23; hour++)
                            Positioned(
                              left: 0,
                              top: _timelineTopPad + hour * _hourHeight - 7,
                              height: 14,
                              width: _gutterWidth - 16,
                              child: ValueListenableBuilder<DateTime>(
                                valueListenable: _nowNotifier,
                                builder: (_, now, _) => Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    TimeBlock.formatHourLabel(hour),
                                    textAlign: TextAlign.right,
                                    style: VesperText.mono(
                                      size: 10,
                                      weight: isToday && hour == now.hour
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isToday && hour == now.hour
                                          ? VesperColors.amberLight
                                          : VesperColors.textTertiary,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Intelligent free-time gap cards between scheduled blocks
                          for (final gap in freeGaps)
                            _buildFreeTimeGapCard(
                              gap: gap,
                              trackWidth: trackWidth,
                            ),

                          // Positioned time blocks
                          for (final placed in placedBlocks)
                            _buildBlockCard(
                              context: context,
                              placed: placed,
                              trackWidth: trackWidth,
                              isOverlapping:
                                  overlappingIds.contains(placed.block.id),
                              reducedMotion: reducedMotion,
                            ),

                          // Live current-time indicator (only today, isolated rebuilds)
                          if (isToday)
                            ValueListenableBuilder<DateTime>(
                              valueListenable: _nowNotifier,
                              builder: (_, now, _) {
                                final nowMinutes = now.hour * 60 +
                                    now.minute +
                                    (now.second / 60.0);
                                final nowTop = _timelineTopPad +
                                    (nowMinutes / 60.0) * _hourHeight;
                                const indicatorHeight = 18.0;
                                return Positioned(
                                  left: 2,
                                  right: 12,
                                  top: nowTop - (indicatorHeight / 2),
                                  height: indicatorHeight,
                                  child: IgnorePointer(
                                    child: Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        // 12-hour neon-lime time badge
                                        Positioned(
                                          left: 0,
                                          width: _gutterWidth - 16,
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: VesperColors.amber,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                _time12Format.format(now),
                                                maxLines: 1,
                                                style: VesperText.mono(
                                                  size: 8.0,
                                                  weight: FontWeight.w700,
                                                  color:
                                                      const Color(0xFF171B10),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        // Horizontal green line starting at rail node
                                        Positioned(
                                          left: _gutterWidth - 10,
                                          right: 0,
                                          child: Container(
                                            height: 1.5,
                                            color: VesperColors.amber,
                                          ),
                                        ),
                                        // Glowing circular node centered on the vertical rail
                                        Positioned(
                                          left: _gutterWidth - 14,
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: VesperColors.amber,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: VesperColors.amber
                                                      .withValues(alpha: 0.45),
                                                  blurRadius: 8,
                                                  spreadRadius: 1,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Subtle Vesper Mascot empty state when day has zero scheduled blocks
              if (blocks.isEmpty)
                Center(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(32, 0, 32, 92),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 26,
                    ),
                    decoration: BoxDecoration(
                      color: VesperColors.surfaceBase.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: VesperColors.hairlineStrong),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const VesperMascot(size: 56),
                        const SizedBox(height: 14),
                        Text(
                          'Your day is wide open.',
                          textAlign: TextAlign.center,
                          style: VesperText.serif(size: 24, height: 1.1),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add a time block to start planning.',
                          textAlign: TextAlign.center,
                          style: VesperText.sans(
                            size: 13,
                            color: VesperColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 42,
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
                              foregroundColor: const Color(0xFF171B10),
                              elevation: 0,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: Text(
                              'Add Time Block',
                              style: VesperText.sans(
                                size: 13,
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
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFreeTimeGapCard({
    required FreeTimeGap gap,
    required double trackWidth,
  }) {
    final top = _timelineTopPad + (gap.startMinutes / 60.0) * _hourHeight + 2;
    final rawHeight = (gap.durationMinutes / 60.0) * _hourHeight - 4;
    final height = math.max(rawHeight, 24.0);
    final isCompact = height < 44;

    return Positioned(
      top: top,
      left: _gutterWidth,
      width: trackWidth,
      height: height,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openAddForGap(gap),
          borderRadius: BorderRadius.circular(12),
          child: CustomPaint(
            painter: const _DashedBorderPainter(
              color: VesperColors.hairlineStrong,
              radius: 12,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: isCompact ? 2 : 8,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.add_rounded,
                    size: 14,
                    color: VesperColors.textTertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      gap.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VesperText.mono(
                        size: 10.5,
                        color: VesperColors.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBlockCard({
    required BuildContext context,
    required _PlacedBlock placed,
    required double trackWidth,
    required bool isOverlapping,
    required bool reducedMotion,
  }) {
    final block = placed.block;
    final category = widget.store.categoryById(block.categoryId);
    final isDragging = _activeBlockId == block.id;
    final isCompleted = block.isCompletedOn(widget.selectedDate);
    final isActiveFocus =
        !isCompleted && widget.store.activeFocusBlockId == block.id;
    final startMins = _effectiveStart(block);
    final durMins = _effectiveDuration(block);

    final top = _timelineTopPad + (startMins / 60.0) * _hourHeight;
    final rawHeight = (durMins / 60.0) * _hourHeight - 3;
    final height = math.max(rawHeight, 26.0);
    final gap = placed.laneCount > 1 ? 6.0 : 0.0;
    final laneWidth =
        (trackWidth - gap * (placed.laneCount - 1)) / placed.laneCount;
    final left = _gutterWidth + placed.lane * (laneWidth + gap);

    final isCompact = height < 52;
    final isTiny = height < 32;
    final linkedTask = widget.store.taskById(block.taskId);
    final eventColor = block.resolvedColor(category, linkedTask: linkedTask);

    return AnimatedPositioned(
      duration: isDragging || reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      top: top,
      left: left,
      width: math.max(54.0, laneWidth),
      height: height,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: _nowNotifier,
        builder: (_, now, _) {
          final visualState = _visualStateFor(
            block: block,
            selectedDate: widget.selectedDate,
            now: now,
            isCompleted: isCompleted,
            isActiveFocus: isActiveFocus,
          );

          final Color bgColor;
          final Color leftBarColor;

          switch (visualState) {
            case _BlockVisualState.completed:
              bgColor = Color.alphaBlend(
                eventColor.withValues(alpha: 0.055),
                VesperColors.surfaceBase,
              );
              leftBarColor = VesperColors.darkerAccent(eventColor, 0.35)
                  .withValues(alpha: 0.36);
            case _BlockVisualState.activeFocus:
              bgColor = Color.alphaBlend(
                eventColor.withValues(alpha: 0.25),
                VesperColors.surfaceElevated,
              );
              leftBarColor = VesperColors.darkerAccent(eventColor, 0.14);
            case _BlockVisualState.now:
              bgColor = Color.alphaBlend(
                eventColor.withValues(alpha: 0.21),
                VesperColors.surfaceElevated,
              );
              leftBarColor = VesperColors.darkerAccent(eventColor, 0.18);
            case _BlockVisualState.overdue:
              bgColor = Color.alphaBlend(
                eventColor.withValues(alpha: 0.13),
                VesperColors.surfaceElevated,
              );
              leftBarColor = VesperColors.darkerAccent(eventColor, 0.24);
            case _BlockVisualState.upcoming:
              bgColor = Color.alphaBlend(
                eventColor.withValues(alpha: 0.16),
                VesperColors.surfaceElevated,
              );
              leftBarColor = VesperColors.darkerAccent(eventColor, 0.22);
          }

          return GestureDetector(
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
            child: AnimatedContainer(
              duration: isDragging || reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(isTiny ? 9 : 14),
                boxShadow: isDragging
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.48),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: Stack(
                children: [
                  // Thick 6px darker, saturated vertical colour accent bar
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 6.0,
                    child: ColoredBox(color: leftBarColor),
                  ),

                  // Main card content
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      13,
                      isTiny ? 2 : (isCompact ? 5 : 8),
                      6,
                      isTiny ? 2 : 7,
                    ),
                    child: Row(
                      crossAxisAlignment: isCompact
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      children: [
                        if (!isTiny && laneWidth >= 170) ...[
                          Container(
                            width: 24,
                            height: 24,
                            margin: EdgeInsets.only(
                              top: isCompact ? 0 : 1,
                              right: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isCompleted
                                  ? VesperColors.surfaceRaised
                                  : eventColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              category.icon,
                              size: 13.5,
                              color: isCompleted
                                  ? VesperColors.textTertiary
                                  : eventColor,
                            ),
                          ),
                        ],

                        // Title, time range, status pill & metadata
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
                                          decorationColor:
                                              VesperColors.textTertiary,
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
                                            maxLines: height > 98 ? 2 : 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: VesperText.sans(
                                              size: isCompact ? 12.2 : 13.5,
                                              weight: FontWeight.w600,
                                              color: isCompleted
                                                  ? VesperColors.textTertiary
                                                  : VesperColors.textPrimary,
                                              decoration: isCompleted
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              decorationColor:
                                                  VesperColors.textTertiary,
                                              height: 1.18,
                                            ),
                                          ),
                                        ),
                                        if (visualState ==
                                            _BlockVisualState.activeFocus)
                                          const _StatusPill(
                                            label: 'FOCUSING',
                                            color: VesperColors.amber,
                                          )
                                        else if (visualState ==
                                            _BlockVisualState.now)
                                          const _StatusPill(
                                            label: 'NOW',
                                            color: VesperColors.amber,
                                          )
                                        else if (visualState ==
                                            _BlockVisualState.overdue)
                                          Container(
                                            width: 6,
                                            height: 6,
                                            margin:
                                                const EdgeInsets.only(left: 5),
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: VesperColors.terracotta,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            isDragging || height >= 54
                                                ? '${TimeBlock.formatMinutes(startMins)} – ${TimeBlock.formatMinutes((startMins + durMins).clamp(0, 1440))} · ${TimeBlock.formatDuration(durMins)}'
                                                : '${TimeBlock.formatMinutes(startMins)} – ${TimeBlock.formatMinutes((startMins + durMins).clamp(0, 1440))}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: VesperText.mono(
                                              size: 9.8,
                                              color: isDragging
                                                  ? VesperColors.amberLight
                                                  : isOverlapping
                                                      ? VesperColors.terracotta
                                                      : VesperColors
                                                          .textSecondary,
                                            ),
                                          ),
                                        ),
                                        if (block.recurrence !=
                                            RecurrenceRule.none) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.repeat_rounded,
                                            size: 11,
                                            color: VesperColors.textTertiary,
                                          ),
                                        ],
                                        if (block.reminderMinutesBefore !=
                                            null) ...[
                                          const SizedBox(width: 3),
                                          const Icon(
                                            Icons.notifications_none_rounded,
                                            size: 11,
                                            color: VesperColors.textTertiary,
                                          ),
                                        ],
                                        if (linkedTask != null) ...[
                                          const SizedBox(width: 3),
                                          const Icon(
                                            Icons.link_rounded,
                                            size: 11.5,
                                            color: VesperColors.amberMuted,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (height > 96 &&
                                        block.notes.isNotEmpty) ...[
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

                        // Compact Focus button & existing VesperCheckbox
                        if (!isTiny) ...[
                          if (!isCompleted && !isCompact)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                widget.onStartFocus(block);
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  isActiveFocus
                                      ? Icons.graphic_eq_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 17,
                                  color: VesperColors.amberLight,
                                ),
                              ),
                            ),
                          VesperCheckbox(
                            checked: isCompleted,
                            size: isCompact ? 18 : 20,
                            ringColor: visualState == _BlockVisualState.overdue
                                ? VesperColors.terracotta
                                : VesperColors.hairlineStrong,
                            onChanged: () {
                              widget.store.toggleTimeBlockCompleted(
                                block.id,
                                widget.selectedDate,
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Bottom resize handle (15-min snap)
                  if (!isTiny)
                    Positioned(
                      left: 18,
                      right: 18,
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
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: isDragging && _isResizing
                                  ? VesperColors.amberLight
                                  : VesperColors.hairlineStrong,
                              borderRadius: BorderRadius.circular(2),
                            ),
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
    );
  }
}

enum _BlockVisualState { completed, activeFocus, now, overdue, upcoming }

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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.42), width: 0.8),
      ),
      child: Text(
        label,
        style: VesperText.label(
          size: 8,
          letterSpacing: 0.9,
          color: VesperColors.amberLight,
        ),
      ),
    );
  }
}

class _CompactHeaderButton extends StatelessWidget {
  const _CompactHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: accent ? VesperColors.amber : VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: accent ? null : Border.all(color: VesperColors.hairline),
            ),
            child: Icon(
              icon,
              size: accent ? 19 : 16,
              color: accent
                  ? const Color(0xFF171B10)
                  : VesperColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekDayChip extends StatelessWidget {
  const _WeekDayChip({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.hasActivity,
    required this.reducedMotion,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final bool isToday;
  final bool hasActivity;
  final bool reducedMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dayLetter = DateFormat('E').format(date).substring(0, 1);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 38,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? VesperColors.amber
                  : isToday
                      ? VesperColors.surfaceElevated
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: !selected && isToday
                  ? Border.all(color: VesperColors.amber.withValues(alpha: 0.35))
                  : null,
            ),
            child: Column(
              children: [
                Text(
                  dayLetter,
                  style: VesperText.label(
                    size: 9.5,
                    letterSpacing: 0.4,
                    color: selected
                        ? const Color(0xFF171B10)
                        : VesperColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${date.day}',
                  style: VesperText.mono(
                    size: 13.5,
                    weight: selected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selected
                        ? const Color(0xFF171B10)
                        : VesperColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hasActivity
                  ? (selected ? VesperColors.amberLight : VesperColors.amber)
                  : Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyProgressStrip extends StatelessWidget {
  const _DailyProgressStrip({
    required this.completedCount,
    required this.totalCount,
    required this.plannedMinutes,
    required this.overlapCount,
    required this.progress,
    required this.reducedMotion,
  });

  final int completedCount;
  final int totalCount;
  final int plannedMinutes;
  final int overlapCount;
  final double progress;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$completedCount/$totalCount completed',
              style: VesperText.sans(
                size: 11.5,
                weight: FontWeight.w600,
                color: VesperColors.textSecondary,
              ),
            ),
            Text(
              ' · ${TimeBlock.formatDuration(plannedMinutes)} planned',
              style: VesperText.sans(
                size: 11.5,
                color: VesperColors.textTertiary,
              ),
            ),
            if (overlapCount > 0)
              Text(
                ' · $overlapCount overlap',
                style: VesperText.sans(
                  size: 11,
                  color: VesperColors.terracotta,
                ),
              ),
            const Spacer(),
            Text(
              '$pct%',
              style: VesperText.mono(
                size: 11.5,
                weight: FontWeight.w600,
                color: VesperColors.amberLight,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: TweenAnimationBuilder<double>(
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            tween: Tween<double>(begin: 0, end: progress),
            builder: (_, val, _) => LinearProgressIndicator(
              value: val,
              minHeight: 3,
              backgroundColor: VesperColors.hairlineStrong,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(VesperColors.amber),
            ),
          ),
        ),
      ],
    );
  }
}

class _TimelineGridPainter extends CustomPainter {
  const _TimelineGridPainter({
    required this.hourHeight,
    required this.gutterWidth,
    required this.topPadding,
    required this.highlightHour,
  });

  final double hourHeight;
  final double gutterWidth;
  final double topPadding;
  final int highlightHour;

  @override
  void paint(Canvas canvas, Size size) {
    final railX = gutterWidth - 8;
    final railPaint = Paint()
      ..color = VesperColors.hairlineStrong.withValues(alpha: 0.65)
      ..strokeWidth = 1.0;

    final hourLinePaint = Paint()
      ..color = VesperColors.hairline.withValues(alpha: 0.55)
      ..strokeWidth = 0.7;

    final nodePaint = Paint()..color = VesperColors.hairlineStrong;
    final activeNodePaint = Paint()..color = VesperColors.amber;

    final startY = topPadding;
    final endY = topPadding + 24 * hourHeight;

    // Subtle vertical connecting timeline rail
    canvas.drawLine(Offset(railX, startY), Offset(railX, endY), railPaint);

    final startX = gutterWidth;
    final endX = size.width - 12;

    for (var hour = 0; hour <= 24; hour++) {
      final y = topPadding + hour * hourHeight;
      canvas.drawLine(Offset(startX, y), Offset(endX, y), hourLinePaint);

      if (hour < 24) {
        final isActive = hour == highlightHour;
        canvas.drawCircle(
          Offset(railX, y),
          isActive ? 3.2 : 2.1,
          isActive ? activeNodePaint : nodePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TimelineGridPainter oldDelegate) =>
      oldDelegate.hourHeight != hourHeight ||
      oldDelegate.gutterWidth != gutterWidth ||
      oldDelegate.topPadding != topPadding ||
      oldDelegate.highlightHour != highlightHour;
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dash = 4.0;
    const gap = 4.0;

    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final next = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
