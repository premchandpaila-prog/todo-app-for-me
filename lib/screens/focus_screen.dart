import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../services/notification_service.dart';
import '../theme/vesper_theme.dart';
import '../widgets/daily_progress_ring.dart';

enum FocusMode {
  focus,
  shortBreak,
  longBreak;

  String get label {
    switch (this) {
      case FocusMode.focus:
        return 'Focus';
      case FocusMode.shortBreak:
        return 'Short Break';
      case FocusMode.longBreak:
        return 'Long Break';
    }
  }

  Color get accent {
    switch (this) {
      case FocusMode.focus:
        return VesperColors.amber;
      case FocusMode.shortBreak:
        return VesperColors.sage;
      case FocusMode.longBreak:
        return VesperColors.slate;
    }
  }
}

class FocusScreen extends StatefulWidget {
  const FocusScreen({
    super.key,
    required this.store,
    this.notificationService,
  });

  final VesperStore store;
  final NotificationService? notificationService;

  @override
  State<FocusScreen> createState() => FocusScreenState();
}

class FocusScreenState extends State<FocusScreen> with WidgetsBindingObserver {
  static const String _timerStateKey = 'vesper_focus_timer_state_v1';

  FocusMode _mode = FocusMode.focus;
  Timer? _timer;
  bool _isRunning = false;
  bool _completingPhase = false;
  late int _totalSeconds;
  late int _remainingSeconds;
  DateTime? _targetEndTime;
  int _completedCycleCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _totalSeconds = _durationForMode(_mode);
    _remainingSeconds = _totalSeconds;
    _restoreTimerState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // Intentionally do NOT cancel the live notification or native completion alarm here:
    // if Flutter rebuilds or disposes the view, an active focus session keeps running.
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reconcileWallClock(fromResume: true);
    }
  }

  Future<void> _persistTimerState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        'mode': _mode.name,
        'isRunning': _isRunning,
        'totalSeconds': _totalSeconds,
        'remainingSeconds': _remainingSeconds,
        'targetEndTimeMillis': _targetEndTime?.millisecondsSinceEpoch,
        'completedCycleCount': _completedCycleCount,
      };
      await prefs.setString(_timerStateKey, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _clearTimerState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_timerStateKey);
    } catch (_) {}
  }

  Future<void> _restoreTimerState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_timerStateKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final modeName = map['mode'] as String?;
      final restoredMode = FocusMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => FocusMode.focus,
      );
      final isRunning = map['isRunning'] == true;
      final totalSeconds =
          (map['totalSeconds'] as num?)?.toInt() ?? _durationForMode(restoredMode);
      final savedRemaining =
          (map['remainingSeconds'] as num?)?.toInt() ?? totalSeconds;
      final endMillis = (map['targetEndTimeMillis'] as num?)?.toInt();
      final cycleCount = (map['completedCycleCount'] as num?)?.toInt() ?? 0;

      if (!mounted) return;
      setState(() {
        _mode = restoredMode;
        _totalSeconds = totalSeconds.clamp(60, 12 * 3600);
        _completedCycleCount = cycleCount;
        if (isRunning && endMillis != null) {
          _targetEndTime = DateTime.fromMillisecondsSinceEpoch(endMillis);
          final left = _computeRemainingSeconds(_targetEndTime!);
          _remainingSeconds = left;
          _isRunning = left > 0;
        } else {
          _targetEndTime = null;
          _remainingSeconds = savedRemaining.clamp(0, _totalSeconds);
          _isRunning = false;
        }
      });

      if (isRunning && endMillis != null) {
        if (_remainingSeconds <= 0) {
          final elapsedPastEnd = DateTime.now().difference(_targetEndTime!);
          await _onPhaseComplete(
            suppressNativeAlert: elapsedPastEnd > const Duration(seconds: 3),
          );
        } else {
          _startUiTicker();
          _syncLiveNotification();
        }
      }
    } catch (_) {}
  }

  int _computeRemainingSeconds(DateTime endTime) {
    final diffMs = endTime.difference(DateTime.now()).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000.0).ceil();
  }

  void _startUiTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_isRunning || _targetEndTime == null) {
        timer.cancel();
        return;
      }
      _reconcileWallClock(fromResume: false);
    });
  }

  void _reconcileWallClock({required bool fromResume}) {
    if (!_isRunning || _targetEndTime == null || _completingPhase) return;
    final left = _computeRemainingSeconds(_targetEndTime!);
    if (left <= 0) {
      _timer?.cancel();
      final pastEnd = DateTime.now().difference(_targetEndTime!);
      _onPhaseComplete(
        suppressNativeAlert: fromResume && pastEnd > const Duration(seconds: 3),
      );
      return;
    }
    if (left != _remainingSeconds && mounted) {
      setState(() => _remainingSeconds = left);
    }
  }

  void handleExternalAction(String action) {
    if (!mounted) return;
    if (action == 'focus_pause' && _isRunning) {
      _pauseTimer();
    } else if (action == 'focus_resume' && !_isRunning && _remainingSeconds > 0) {
      _startOrResumeTimer();
    } else if (action == 'focus_end') {
      _resetTimer();
    }
  }

  String _activeTitle() {
    final task = widget.store.taskById(widget.store.activeFocusTaskId);
    if (task != null) return task.title;
    final block = widget.store.timeBlockById(widget.store.activeFocusBlockId);
    if (block != null) return block.title;
    return _mode == FocusMode.focus ? 'Deep Focus' : _mode.label;
  }

  void _syncLiveNotification() {
    widget.notificationService?.updateFocusNotification(
      title: _activeTitle(),
      remainingSeconds: _remainingSeconds,
      isRunning: _isRunning,
      settings: widget.store.notificationSettings,
      endTimeMillis: _targetEndTime?.millisecondsSinceEpoch,
    );
  }

  void _scheduleCompletionAlarm() {
    final endTime = _targetEndTime;
    if (endTime == null) return;
    final mins = (_totalSeconds / 60).round();
    final isFocus = _mode == FocusMode.focus;
    widget.notificationService?.scheduleFocusCompleteAlarm(
      triggerAtMillis: endTime.millisecondsSinceEpoch,
      title: isFocus ? 'Focus session complete' : 'Break complete',
      body: isFocus
          ? '$mins min logged · Ready for a break.'
          : 'Ready for your next focus session.',
      settings: widget.store.notificationSettings,
    );
  }

  int _durationForMode(FocusMode mode) {
    switch (mode) {
      case FocusMode.focus:
        return widget.store.pomodoroMinutes * 60;
      case FocusMode.shortBreak:
        return widget.store.shortBreakMinutes * 60;
      case FocusMode.longBreak:
        return widget.store.longBreakMinutes * 60;
    }
  }

  void _switchMode(FocusMode next) {
    HapticFeedback.selectionClick();
    _timer?.cancel();
    widget.notificationService?.cancelFocusCompleteAlarm();
    widget.notificationService?.cancelFocusNotification();
    setState(() {
      _mode = next;
      _isRunning = false;
      _targetEndTime = null;
      _totalSeconds = _durationForMode(next);
      _remainingSeconds = _totalSeconds;
    });
    _clearTimerState();
  }

  void _pauseTimer() {
    _timer?.cancel();
    final left = _targetEndTime != null
        ? _computeRemainingSeconds(_targetEndTime!)
        : _remainingSeconds;
    setState(() {
      _isRunning = false;
      _remainingSeconds = left.clamp(0, _totalSeconds);
      _targetEndTime = null;
    });
    widget.notificationService?.cancelFocusCompleteAlarm();
    _syncLiveNotification();
    _persistTimerState();
  }

  void _startOrResumeTimer() {
    final startSeconds =
        _remainingSeconds > 0 ? _remainingSeconds : _durationForMode(_mode);
    final endTime = DateTime.now().add(Duration(seconds: startSeconds));
    setState(() {
      _isRunning = true;
      _remainingSeconds = startSeconds;
      _targetEndTime = endTime;
    });
    _scheduleCompletionAlarm();
    _syncLiveNotification();
    _persistTimerState();
    _startUiTicker();
  }

  void _toggleTimer() {
    HapticFeedback.mediumImpact();
    if (_isRunning) {
      _pauseTimer();
    } else {
      _startOrResumeTimer();
    }
  }

  void _resetTimer() {
    HapticFeedback.lightImpact();
    _timer?.cancel();
    widget.notificationService?.cancelFocusCompleteAlarm();
    widget.notificationService?.cancelFocusNotification();
    setState(() {
      _isRunning = false;
      _targetEndTime = null;
      _totalSeconds = _durationForMode(_mode);
      _remainingSeconds = _totalSeconds;
    });
    _clearTimerState();
  }

  Future<void> _onPhaseComplete({bool suppressNativeAlert = false}) async {
    if (_completingPhase) return;
    _completingPhase = true;
    try {
      HapticFeedback.heavyImpact();
      _timer?.cancel();
      final finishedMode = _mode;
      final linkedTask = widget.store.taskById(widget.store.activeFocusTaskId);
      widget.notificationService?.cancelFocusCompleteAlarm();
      widget.notificationService?.cancelFocusNotification();
      await _clearTimerState();

      if (finishedMode == FocusMode.focus) {
        final mins = (_totalSeconds / 60).round();
        await widget.store.recordFocusSession(
          taskId: linkedTask?.id,
          taskTitle: linkedTask?.title ?? 'Deep Focus',
          durationMinutes: mins,
        );
        _completedCycleCount += 1;
        if (!suppressNativeAlert) {
          widget.notificationService?.showFocusAlert(
            title: 'Focus session complete',
            body: '$mins min logged · Ready for a break.',
            settings: widget.store.notificationSettings,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Session complete — $mins min logged')),
          );
        }
        final nextMode = _completedCycleCount % 4 == 0
            ? FocusMode.longBreak
            : FocusMode.shortBreak;
        if (mounted) _switchMode(nextMode);
      } else {
        if (!suppressNativeAlert) {
          widget.notificationService?.showFocusAlert(
            title: 'Break complete',
            body: 'Ready for your next focus session.',
            settings: widget.store.notificationSettings,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Break complete — ready to focus')),
          );
          _switchMode(FocusMode.focus);
        }
      }
    } finally {
      _completingPhase = false;
    }
  }

  Future<void> _pickTask() async {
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
          maxHeight: MediaQuery.of(ctx).size.height * 0.65,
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
                  'FOCUS ON TASK',
                  style: VesperText.label(
                    size: 11,
                    letterSpacing: 1.5,
                    color: VesperColors.amber,
                  ),
                ),
                const Spacer(),
                if (widget.store.activeFocusTaskId != null)
                  TextButton(
                    onPressed: () {
                      widget.store.setActiveFocusTask(null);
                      if (_isRunning || _remainingSeconds < _totalSeconds) {
                        _syncLiveNotification();
                      }
                      Navigator.of(ctx).pop();
                    },
                    child: Text(
                      'Unlink',
                      style: VesperText.sans(
                        size: 12.5,
                        color: VesperColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (activeTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'All tasks completed — enjoy free focus.',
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
                    final t = activeTasks[idx];
                    final cat = widget.store.categoryById(t.categoryId);
                    final selected = widget.store.activeFocusTaskId == t.id;
                    return Material(
                      color: selected
                          ? VesperColors.amberSoft
                          : VesperColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.store.setActiveFocusTask(t.id);
                          if (_isRunning || _remainingSeconds < _totalSeconds) {
                            _syncLiveNotification();
                          }
                          Navigator.of(ctx).pop();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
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
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VesperText.sans(
                                    size: 14,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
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

  Future<void> _openSettings() async {
    int focus = widget.store.pomodoroMinutes;
    int shortB = widget.store.shortBreakMinutes;
    int longB = widget.store.longBreakMinutes;
    int goal = widget.store.dailyFocusGoalMinutes;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
              Text(
                'Timer Durations',
                style: VesperText.sans(
                  size: 18,
                  weight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 16),
              _DurationStepper(
                label: 'Focus session',
                value: focus,
                unit: 'min',
                onDec: () => setModalState(() => focus = (focus - 5).clamp(5, 90)),
                onInc: () => setModalState(() => focus = (focus + 5).clamp(5, 90)),
              ),
              const SizedBox(height: 10),
              _DurationStepper(
                label: 'Short break',
                value: shortB,
                unit: 'min',
                onDec: () => setModalState(() => shortB = (shortB - 1).clamp(1, 30)),
                onInc: () => setModalState(() => shortB = (shortB + 1).clamp(1, 30)),
              ),
              const SizedBox(height: 10),
              _DurationStepper(
                label: 'Long break',
                value: longB,
                unit: 'min',
                onDec: () => setModalState(() => longB = (longB - 5).clamp(5, 45)),
                onInc: () => setModalState(() => longB = (longB + 5).clamp(5, 45)),
              ),
              const SizedBox(height: 10),
              _DurationStepper(
                label: 'Daily goal',
                value: goal,
                unit: 'min',
                onDec: () => setModalState(() => goal = (goal - 15).clamp(30, 360)),
                onInc: () => setModalState(() => goal = (goal + 15).clamp(30, 360)),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    await widget.store.updateFocusSettings(
                      pomodoro: focus,
                      shortBreak: shortB,
                      longBreak: longB,
                      dailyGoal: goal,
                    );
                    if (mounted && !_isRunning) {
                      setState(() {
                        _totalSeconds = _durationForMode(_mode);
                        _remainingSeconds = _totalSeconds;
                      });
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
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
                    'Save Durations',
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
        ),
      ),
    );
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final linkedTask = store.taskById(store.activeFocusTaskId);
    final elapsedRatio =
        _totalSeconds == 0 ? 0.0 : 1.0 - (_remainingSeconds / _totalSeconds);
    final todayMinutes = store.todayFocusMinutes;
    final dailyGoal = store.dailyFocusGoalMinutes;
    final goalProgress = dailyGoal == 0 ? 0.0 : (todayMinutes / dailyGoal).clamp(0.0, 1.0);

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 114),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DEEP WORK',
                        style: VesperText.label(
                          size: 11,
                          letterSpacing: 1.8,
                          color: _mode.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Focus',
                        style: VesperText.serif(size: 38, height: 1.02),
                      ),
                    ],
                  ),
                ),
                Material(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: _openSettings,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VesperColors.hairline),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        size: 18,
                        color: VesperColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Mode segmented switcher
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: VesperColors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VesperColors.hairline),
              ),
              child: Row(
                children: FocusMode.values.map((m) {
                  final selected = _mode == m;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => _switchMode(m),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? VesperColors.surfaceRaised
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: selected
                              ? Border.all(color: VesperColors.hairlineStrong)
                              : null,
                        ),
                        child: Text(
                          m.label,
                          style: VesperText.sans(
                            size: 12.5,
                            weight: selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected
                                ? VesperColors.textPrimary
                                : VesperColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            SizedBox(height: MediaQuery.of(context).size.height < 740 ? 18 : 26),

            // Chronograph Timer Dial
            ChronographDial(
              progress: elapsedRatio,
              timeText: _formatClock(_remainingSeconds),
              modeLabel: _mode.label,
              isRunning: _isRunning,
              accentColor: _mode.accent,
              size: MediaQuery.of(context).size.height < 740 ? 228 : 264,
            ),

            SizedBox(height: MediaQuery.of(context).size.height < 740 ? 16 : 22),

            // Linked task selector pill
            GestureDetector(
              onTap: _pickTask,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  color: VesperColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: VesperColors.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: linkedTask != null
                            ? store.categoryById(linkedTask.categoryId).color
                            : VesperColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        linkedTask?.title ?? 'Select a task to focus on',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VesperText.sans(
                          size: 13.5,
                          weight: FontWeight.w500,
                          color: linkedTask != null
                              ? VesperColors.textPrimary
                              : VesperColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.unfold_more_rounded,
                      size: 16,
                      color: VesperColors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 26),

            // Playback controls
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CircleControlButton(
                  icon: Icons.refresh_rounded,
                  onTap: _resetTimer,
                  tooltip: 'Reset',
                ),
                const SizedBox(width: 24),
                GestureDetector(
                  onTap: _toggleTimer,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isRunning
                          ? VesperColors.surfaceRaised
                          : _mode.accent,
                      border: _isRunning
                          ? Border.all(color: _mode.accent, width: 1.8)
                          : null,
                      boxShadow: _isRunning
                          ? null
                          : [
                              BoxShadow(
                                color: _mode.accent.withValues(alpha: 0.25),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                    ),
                    child: Icon(
                      _isRunning
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 34,
                      color: _isRunning ? _mode.accent : VesperColors.oled,
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                _CircleControlButton(
                  icon: Icons.skip_next_rounded,
                  onTap: _onPhaseComplete,
                  tooltip: 'Complete phase',
                ),
              ],
            ),

            const SizedBox(height: 30),

            // Today's Focus Stats Card
            Container(
              padding: const EdgeInsets.all(18),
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
                        'TODAY\'S RHYTHM',
                        style: VesperText.label(
                          size: 10.5,
                          letterSpacing: 1.4,
                          color: VesperColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$todayMinutes / $dailyGoal min',
                        style: VesperText.mono(
                          size: 12,
                          color: VesperColors.amberLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: goalProgress,
                      minHeight: 4,
                      backgroundColor: VesperColors.hairlineStrong,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(VesperColors.amber),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _StatMini(
                        value: '${store.todayFocusSessionsCount}',
                        label: 'Sessions',
                      ),
                      Container(
                        width: 1,
                        height: 26,
                        color: VesperColors.divider,
                      ),
                      _StatMini(
                        value: '${todayMinutes}m',
                        label: 'Focused',
                      ),
                      Container(
                        width: 1,
                        height: 26,
                        color: VesperColors.divider,
                      ),
                      _StatMini(
                        value: '${(goalProgress * 100).round()}%',
                        label: 'Daily Goal',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (store.focusSessions.isNotEmpty) ...[
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 10),
                  child: Text(
                    'RECENT SESSIONS',
                    style: VesperText.label(size: 10.5, letterSpacing: 1.4),
                  ),
                ),
              ),
              ...store.focusSessions.take(4).map((s) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceBase,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VesperColors.divider),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.timelapse_rounded,
                        size: 15,
                        color: VesperColors.amberMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.taskTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VesperText.sans(
                            size: 13,
                            color: VesperColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${s.durationMinutes}m · ${DateFormat('h:mm a').format(s.completedAt)}',
                        style: VesperText.mono(
                          size: 11,
                          color: VesperColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _CircleControlButton extends StatelessWidget {
  const _CircleControlButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: VesperColors.surfaceElevated,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: VesperColors.hairlineStrong),
            ),
            child: Icon(icon, size: 22, color: VesperColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: VesperText.mono(
              size: 17,
              weight: FontWeight.w500,
              color: VesperColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: VesperText.sans(
              size: 11.5,
              color: VesperColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DurationStepper extends StatelessWidget {
  const _DurationStepper({
    required this.label,
    required this.value,
    required this.unit,
    required this.onDec,
    required this.onInc,
  });

  final String label;
  final int value;
  final String unit;
  final VoidCallback onDec;
  final VoidCallback onInc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: VesperColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VesperColors.hairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: VesperText.sans(size: 14, weight: FontWeight.w500),
            ),
          ),
          IconButton(
            onPressed: onDec,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_rounded,
                size: 18, color: VesperColors.textSecondary),
          ),
          SizedBox(
            width: 58,
            child: Text(
              '$value $unit',
              textAlign: TextAlign.center,
              style: VesperText.mono(size: 13.5, color: VesperColors.amberLight),
            ),
          ),
          IconButton(
            onPressed: onInc,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_rounded,
                size: 18, color: VesperColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
