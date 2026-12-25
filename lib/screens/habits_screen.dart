import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';
import '../widgets/daily_progress_ring.dart';
import '../widgets/habit_editor_sheet.dart';
import '../widgets/vesper_mascot.dart';

class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key, required this.store});

  final VesperStore store;

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isToday => _isSameDay(_selectedDate, DateTime.now());

  void _shiftDay(int delta) {
    HapticFeedback.selectionClick();
    final d = _selectedDate;
    final next = DateTime(d.year, d.month, d.day + delta);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (next.isAfter(today)) return;
    setState(() => _selectedDate = next);
  }

  String _mascotMessage(double progress, int totalDue, int streak) {
    if (totalDue == 0) {
      return 'Rest day energy. Tap + to plant a new habit.';
    }
    if (progress >= 1.0) {
      return 'All habits complete! You crushed it today.';
    }
    if (progress >= 0.5) {
      return 'More than halfway there — keep the momentum glowing.';
    }
    if (streak >= 3) {
      return '$streak-day streak alive. One tap keeps it rolling.';
    }
    return 'Small steps build calm, unstoppable consistency.';
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final dueHabits = store.habitsDueOn(_selectedDate);
    final allHabits = store.habits;
    final completedToday = store.habitsCompletedCountOn(_selectedDate);
    final progress = store.dailyHabitProgress(_selectedDate);
    final pct = (progress * 100).round();

    final weeklyPct = (store.habitCompletionRateForDays(7, _selectedDate) * 100)
        .round();
    final monthlyPct =
        (store.habitCompletionRateForDays(30, _selectedDate) * 100).round();
    final bestStreak = store.bestCurrentHabitStreak;
    final longestStreak = store.bestLongestHabitStreak;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateLabel = _isToday
        ? 'Today · ${DateFormat('MMM d').format(_selectedDate)}'
        : _isSameDay(_selectedDate, today.subtract(const Duration(days: 1)))
            ? 'Yesterday · ${DateFormat('MMM d').format(_selectedDate)}'
            : DateFormat('EEE, MMM d').format(_selectedDate);

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          // Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CONSISTENCY',
                          style: VesperText.label(
                            size: 11,
                            letterSpacing: 1.8,
                            color: VesperColors.amber,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Habits',
                          style: VesperText.serif(size: 38, height: 1.02),
                        ),
                      ],
                    ),
                  ),
                  DailyProgressRing(
                    progress: progress,
                    label: '$pct%',
                    size: 50,
                    strokeWidth: 2.8,
                  ),
                ],
              ),
            ),
          ),

          // Mascot encouragement / celebration banner
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                decoration: BoxDecoration(
                  color: progress >= 1.0 && dueHabits.isNotEmpty
                      ? VesperColors.amberSoftStrong
                      : VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: progress >= 1.0 && dueHabits.isNotEmpty
                        ? VesperColors.amber.withValues(alpha: 0.5)
                        : VesperColors.hairline,
                  ),
                ),
                child: Row(
                  children: [
                    VesperMascot(
                      size: 52,
                      animate: true,
                      celebrate: progress >= 1.0 && dueHabits.isNotEmpty,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            progress >= 1.0 && dueHabits.isNotEmpty
                                ? 'PERFECT DAY'
                                : '$completedToday OF ${dueHabits.length} DONE',
                            style: VesperText.label(
                              size: 10,
                              letterSpacing: 1.3,
                              color: VesperColors.amber,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _mascotMessage(
                              progress,
                              dueHabits.length,
                              bestStreak,
                            ),
                            style: VesperText.sans(
                              size: 13,
                              weight: FontWeight.w500,
                              color: VesperColors.textPrimary,
                              height: 1.32,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Day selector strip (automatic daily reset while keeping full history)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Row(
                children: [
                  _MiniIconBtn(
                    icon: Icons.chevron_left_rounded,
                    onTap: () => _shiftDay(-1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: VesperColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VesperColors.hairline),
                      ),
                      child: Text(
                        dateLabel,
                        style: VesperText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: VesperColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MiniIconBtn(
                    icon: Icons.chevron_right_rounded,
                    enabled: !_isToday,
                    onTap: () => _shiftDay(1),
                  ),
                ],
              ),
            ),
          ),

          // Streaks & Weekly/Monthly Stats Grid
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: 'STREAK',
                      value: '${bestStreak}d',
                      accent: VesperColors.amber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatTile(
                      label: 'LONGEST',
                      value: '${longestStreak}d',
                      accent: VesperColors.sand,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatTile(
                      label: '7 DAYS',
                      value: '$weeklyPct%',
                      accent: VesperColors.sage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatTile(
                      label: '30 DAYS',
                      value: '$monthlyPct%',
                      accent: VesperColors.slate,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Habit list
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 2, 20, 10),
              child: Row(
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: VesperColors.amber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'CHECK-INS',
                    style: VesperText.label(
                      size: 11,
                      letterSpacing: 1.4,
                      color: VesperColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${allHabits.length}',
                    style: VesperText.mono(
                      size: 11,
                      color: VesperColors.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      showHabitEditorSheet(context: context, store: store);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: VesperColors.amber,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      'New',
                      style: VesperText.sans(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: VesperColors.amber,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (allHabits.isEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceBase,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Column(
                  children: [
                    const VesperMascot(size: 74, animate: true),
                    const SizedBox(height: 14),
                    Text(
                      'Start your first ritual',
                      style: VesperText.serif(size: 24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Add daily, weekly, or custom habits and watch your streak heatmap light up.',
                      textAlign: TextAlign.center,
                      style: VesperText.sans(
                        size: 13,
                        color: VesperColors.textTertiary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.builder(
                itemCount: allHabits.length,
                itemBuilder: (context, idx) {
                  final habit = allHabits[idx];
                  final done = habit.isCompletedOn(_selectedDate);
                  final scheduledToday = habit.isScheduledOn(_selectedDate);
                  final streak = habit.currentStreak(_selectedDate);
                  final weekCount = habit.completedInWeekOf(_selectedDate);
                  return _HabitCard(
                    habit: habit,
                    selectedDate: _selectedDate,
                    done: done,
                    scheduled: scheduledToday,
                    streak: streak,
                    weekCount: weekCount,
                    onToggle: () async {
                      HapticFeedback.lightImpact();
                      await store.toggleHabitOnDate(habit.id, _selectedDate);
                      if (!context.mounted) return;
                      if (!done &&
                          store.dailyHabitProgress(_selectedDate) >= 1.0 &&
                          store.habitsDueOn(_selectedDate).isNotEmpty) {
                        HapticFeedback.heavyImpact();
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            duration: Duration(milliseconds: 2400),
                            content: Text(
                              'Every habit complete today! Amazing consistency.',
                            ),
                          ),
                        );
                      }
                    },
                    onTap: () => showHabitEditorSheet(
                      context: context,
                      store: store,
                      existingHabit: habit,
                    ),
                  );
                },
              ),
            ),

          // Calendar Heatmap (12 weeks = 84 days)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
              child: _HabitHeatmapCard(
                store: store,
                selectedDate: _selectedDate,
                onSelectDate: (d) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDate = d);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    required this.habit,
    required this.selectedDate,
    required this.done,
    required this.scheduled,
    required this.streak,
    required this.weekCount,
    required this.onToggle,
    required this.onTap,
  });

  final Habit habit;
  final DateTime selectedDate;
  final bool done;
  final bool scheduled;
  final int streak;
  final int weekCount;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = habit.color;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            decoration: BoxDecoration(
              color: done
                  ? Color.alphaBlend(
                      accent.withValues(alpha: 0.08),
                      VesperColors.surfaceBase,
                    )
                  : VesperColors.surfaceElevated,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: done
                    ? accent.withValues(alpha: 0.35)
                    : VesperColors.hairline,
              ),
            ),
            child: Row(
              children: [
                // One-tap completion button
                GestureDetector(
                  onTap: onToggle,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? accent
                          : accent.withValues(alpha: 0.14),
                      border: Border.all(
                        color: done
                            ? accent
                            : accent.withValues(alpha: 0.4),
                        width: 1.4,
                      ),
                    ),
                    child: Icon(
                      done ? Icons.check_rounded : habit.icon,
                      size: done ? 21 : 18,
                      color: done ? const Color(0xFF171B10) : accent,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VesperText.sans(
                          size: 14.5,
                          weight: FontWeight.w600,
                          color: done
                              ? VesperColors.textSecondary
                              : VesperColors.textPrimary,
                          decoration: done ? TextDecoration.lineThrough : null,
                          decorationColor: VesperColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 9,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            habit.frequency == HabitFrequency.weekly
                                ? '$weekCount/${habit.weeklyTarget} this week'
                                : (scheduled
                                    ? habit.scheduleLabel
                                    : '${habit.scheduleLabel} · Rest day'),
                            style: VesperText.sans(
                              size: 11.5,
                              color: VesperColors.textTertiary,
                            ),
                          ),
                          if (habit.reminderLabel != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 11.5,
                                  color: VesperColors.textTertiary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  habit.reminderLabel!,
                                  style: VesperText.mono(
                                    size: 10.5,
                                    color: VesperColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Streak badge + mini 7-day dots
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 13.5,
                          color: streak > 0
                              ? VesperColors.amber
                              : VesperColors.textDisabled,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          habit.frequency == HabitFrequency.weekly
                              ? '${streak}w'
                              : '$streak',
                          style: VesperText.mono(
                            size: 12,
                            weight: FontWeight.w600,
                            color: streak > 0
                                ? VesperColors.amberLight
                                : VesperColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(7, (i) {
                        final day =
                            selectedDate.subtract(Duration(days: 6 - i));
                        final completed = habit.isCompletedOn(day);
                        return Container(
                          width: 5.5,
                          height: 5.5,
                          margin: const EdgeInsets.only(left: 2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: completed
                                ? accent
                                : VesperColors.hairlineStrong,
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HabitHeatmapCard extends StatelessWidget {
  const _HabitHeatmapCard({
    required this.store,
    required this.selectedDate,
    required this.onSelectDate,
  });

  final VesperStore store;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;

  Color _colorForIntensity(double value) {
    if (value <= 0.001) return VesperColors.surfaceRaised;
    if (value < 0.35) return VesperColors.amber.withValues(alpha: 0.25);
    if (value < 0.7) return VesperColors.amber.withValues(alpha: 0.55);
    if (value < 1.0) return VesperColors.amber.withValues(alpha: 0.80);
    return VesperColors.amber;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const totalWeeks = 12;
    const totalDays = totalWeeks * 7; // 84 days
    final intensities = store.habitHeatmapIntensities(totalDays, today);

    // Align oldest column start to the Monday ending on or after today's week
    final endSunday = today.add(Duration(days: 7 - today.weekday));
    final startMonday = endSunday.subtract(const Duration(days: totalDays - 1));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'CONSISTENCY HEATMAP',
                style: VesperText.label(
                  size: 10.5,
                  letterSpacing: 1.3,
                  color: VesperColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'Last 12 weeks',
                style: VesperText.mono(
                  size: 10.5,
                  color: VesperColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 4.0;
              final cellSize = ((constraints.maxWidth - gap * (totalWeeks - 1)) /
                      totalWeeks)
                  .clamp(12.0, 26.0);

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(totalWeeks, (weekIdx) {
                    return Padding(
                      padding: EdgeInsets.only(
                        right: weekIdx == totalWeeks - 1 ? 0 : gap,
                      ),
                      child: Column(
                        children: List.generate(7, (dayIdx) {
                          final date = startMonday.add(
                            Duration(days: weekIdx * 7 + dayIdx),
                          );
                          final isFuture = date.isAfter(today);
                          final isSelected = date.year == selectedDate.year &&
                              date.month == selectedDate.month &&
                              date.day == selectedDate.day;
                          final val = isFuture
                              ? 0.0
                              : (intensities[Habit.dateKey(date)] ?? 0.0);

                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: dayIdx == 6 ? 0 : gap,
                            ),
                            child: GestureDetector(
                              onTap: isFuture ? null : () => onSelectDate(date),
                              child: Container(
                                width: cellSize,
                                height: cellSize,
                                decoration: BoxDecoration(
                                  color: isFuture
                                      ? Colors.transparent
                                      : _colorForIntensity(val),
                                  borderRadius: BorderRadius.circular(5),
                                  border: isSelected
                                      ? Border.all(
                                          color: VesperColors.textPrimary,
                                          width: 1.5,
                                        )
                                      : isFuture
                                          ? Border.all(
                                              color: VesperColors.hairline
                                                  .withValues(alpha: 0.35),
                                            )
                                          : null,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Less',
                style: VesperText.sans(
                  size: 10.5,
                  color: VesperColors.textTertiary,
                ),
              ),
              const SizedBox(width: 6),
              for (final level in const [0.0, 0.25, 0.55, 0.8, 1.0])
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 3.5),
                  decoration: BoxDecoration(
                    color: _colorForIntensity(level),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(width: 3),
              Text(
                'More',
                style: VesperText.sans(
                  size: 10.5,
                  color: VesperColors.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
      decoration: BoxDecoration(
        color: VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: VesperText.mono(
              size: 15,
              weight: FontWeight.w600,
              color: accent,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VesperText.label(
              size: 8.6,
              letterSpacing: 0.7,
              color: VesperColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.icon,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VesperColors.surfaceElevated,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: VesperColors.hairline),
          ),
          child: Icon(
            icon,
            size: 19,
            color: enabled
                ? VesperColors.textSecondary
                : VesperColors.textDisabled,
          ),
        ),
      ),
    );
  }
}
