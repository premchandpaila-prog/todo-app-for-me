import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/todo_models.dart';

class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
    required this.ignoringBatteryOptimizations,
  });

  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final bool ignoringBatteryOptimizations;

  bool get allHealthy =>
      notificationsAllowed &&
      exactAlarmsAllowed &&
      ignoringBatteryOptimizations;
}

class NotificationTapPayload {
  const NotificationTapPayload({
    required this.type,
    required this.itemId,
    this.action,
    this.title,
    this.body,
  });

  /// 'timeline' | 'task' | 'overdue' | 'habit' | 'focus'
  final String type;
  final String itemId;

  /// Optional action: 'mark_done' | 'snooze' | 'start_focus' | 'reschedule'
  /// | 'focus_pause' | 'focus_resume' | 'focus_end'
  final String? action;
  final String? title;
  final String? body;
}

class ScheduledNotificationSpec {
  const ScheduledNotificationSpec({
    required this.id,
    required this.type,
    required this.itemId,
    required this.title,
    required this.body,
    required this.triggerAtMillis,
    this.overdueKey = '',
  });

  final int id;
  final String type; // 'timeline' | 'task' | 'overdue' | 'habit'
  final String itemId;
  final String title;
  final String body;
  final int triggerAtMillis;
  final String overdueKey;

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'itemId': itemId,
        'title': title,
        'body': body,
        'triggerAtMillis': triggerAtMillis,
        'overdueKey': overdueKey,
      };
}

class NotificationSchedulePlan {
  const NotificationSchedulePlan({
    required this.items,
    required this.validOverdueKeys,
  });

  final List<ScheduledNotificationSpec> items;
  final List<String> validOverdueKeys;
}

class NotificationSyncResult {
  const NotificationSyncResult({
    required this.success,
    this.scheduledCount = 0,
    this.notificationsAllowed = true,
    this.exactAlarmsAllowed = true,
    this.triggerAtMillis,
    this.errorMessage,
  });

  final bool success;
  final int scheduledCount;
  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final int? triggerAtMillis;
  final String? errorMessage;
}

class NotificationService {
  NotificationService();

  static const MethodChannel _channel =
      MethodChannel('com.vesper.vesper_todo/notifications');

  bool _listenerAttached = false;
  void Function(NotificationTapPayload payload)? _onTap;
  String? lastSyncError;
  int lastScheduledCount = 0;

  /// Deterministic positive 31-bit notification ID so updates replace cleanly
  /// without ever colliding or creating duplicates.
  static int stableId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  /// Computes the exact deadline for an incomplete task.
  static DateTime? taskDeadline(TodoTask task) {
    final due = task.dueDate;
    if (due == null) return null;
    if (task.hasDueTime) return due;
    return DateTime(due.year, due.month, due.day, 23, 59);
  }

  /// Builds the complete notification schedule across Timeline, Tasks,
  /// Overdue alerts, and Habits — strictly honoring [settings], deduplicating
  /// linked items, skipping completed occurrences, and deferring quiet hours.
  static NotificationSchedulePlan buildSchedulePlan({
    required List<TodoTask> tasks,
    required List<TimeBlock> timeBlocks,
    List<Habit> habits = const [],
    NotificationSettings settings = const NotificationSettings(),
    DateTime? nowOverride,
    int recurringHorizonDays = 14,
  }) {
    if (!settings.masterEnabled) {
      return const NotificationSchedulePlan(items: [], validOverdueKeys: []);
    }

    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <ScheduledNotificationSpec>[];
    final validOverdueKeys = <String>[];
    final linkedTaskDaysWithTimelineReminder = <String>{};

    // 1. Upcoming timeline event reminders
    if (settings.timelineRemindersEnabled) {
      for (final block in timeBlocks) {
        final leadMinutes = block.reminderMinutesBefore;
        if (leadMinutes == null) continue;

        final candidateDays = <DateTime>[];
        if (block.recurrence == RecurrenceRule.none) {
          candidateDays.add(
            DateTime(block.date.year, block.date.month, block.date.day),
          );
        } else {
          for (var offset = 0; offset <= recurringHorizonDays; offset++) {
            final day = today.add(Duration(days: offset));
            if (block.occursOn(day)) {
              candidateDays.add(day);
            }
          }
        }

        for (final day in candidateDays) {
          if (block.isCompletedOn(day)) continue;
          final eventStart = day.add(Duration(minutes: block.startMinutes));
          final rawTrigger =
              eventStart.subtract(Duration(minutes: leadMinutes));
          final triggerAt = settings.nextAllowedTime(rawTrigger);
          if (!triggerAt.isAfter(now)) continue;

          final dayKey = TimeBlock.dateKey(day);
          if (block.taskId != null) {
            linkedTaskDaysWithTimelineReminder.add('${block.taskId}|$dayKey');
          }

          final id = stableId('timeline|${block.id}|$dayKey');
          final leadText = leadMinutes == 0
              ? 'Starting now'
              : 'Starts in ${TimeBlock.formatDuration(leadMinutes)}';

          items.add(
            ScheduledNotificationSpec(
              id: id,
              type: 'timeline',
              itemId: block.id,
              title: block.title,
              body: '$leadText · ${block.timeRangeLabel}',
              triggerAtMillis: triggerAt.millisecondsSinceEpoch,
            ),
          );
        }
      }
    }

    // 2. Task deadline reminders & overdue alerts
    if (settings.taskRemindersEnabled) {
      for (final task in tasks) {
        if (task.isCompleted) continue;
        final deadline = taskDeadline(task);
        if (deadline == null) continue;

        final dayKey = TimeBlock.dateKey(deadline);
        final hasLinkedTimelineAlert =
            linkedTaskDaysWithTimelineReminder.contains('${task.id}|$dayKey');

        // Pre-deadline task reminder (deduplicated against linked timeline reminder)
        final leadMinutes = task.reminderMinutesBefore;
        if (leadMinutes != null && !hasLinkedTimelineAlert) {
          final rawTrigger = deadline.subtract(Duration(minutes: leadMinutes));
          final triggerAt = settings.nextAllowedTime(rawTrigger);
          if (triggerAt.isAfter(now)) {
            final leadText = leadMinutes == 0
                ? 'Due now'
                : 'Due in ${TimeBlock.formatDuration(leadMinutes)}';
            final formatted = task.hasDueTime
                ? DateFormat('MMM d · h:mm a').format(deadline)
                : DateFormat('MMM d').format(deadline);
            items.add(
              ScheduledNotificationSpec(
                id: stableId('task|${task.id}|$dayKey'),
                type: 'task',
                itemId: task.id,
                title: task.title,
                body: '$leadText · $formatted',
                triggerAtMillis: triggerAt.millisecondsSinceEpoch,
              ),
            );
          }
        }

        // Overdue alert (one notification per deadline)
        final overdueKey = '${task.id}|${deadline.toIso8601String()}';
        validOverdueKeys.add(overdueKey);
        final triggerAt = settings.nextAllowedTime(deadline);
        final formattedDeadline = task.hasDueTime
            ? DateFormat('MMM d · h:mm a').format(deadline)
            : DateFormat('MMM d').format(deadline);

        items.add(
          ScheduledNotificationSpec(
            id: stableId('overdue|$overdueKey'),
            type: 'overdue',
            itemId: task.id,
            title: 'Overdue: ${task.title}',
            body: 'Scheduled deadline passed ($formattedDeadline).',
            triggerAtMillis: triggerAt.millisecondsSinceEpoch,
            overdueKey: overdueKey,
          ),
        );
      }
    }

    // 3. Habit reminders on scheduled days (skip completed occurrences)
    if (settings.habitRemindersEnabled) {
      for (final habit in habits) {
        final mins = habit.reminderMinutes;
        if (mins == null) continue;
        for (var offset = 0; offset <= recurringHorizonDays; offset++) {
          final day = today.add(Duration(days: offset));
          if (!habit.isScheduledOn(day)) continue;
          if (habit.isCompletedOn(day)) continue;

          final rawTrigger = day.add(Duration(minutes: mins));
          final triggerAt = settings.nextAllowedTime(rawTrigger);
          if (!triggerAt.isAfter(now)) continue;

          final dayKey = Habit.dateKey(day);
          items.add(
            ScheduledNotificationSpec(
              id: stableId('habit|${habit.id}|$dayKey'),
              type: 'habit',
              itemId: habit.id,
              title: habit.title,
              body: 'Scheduled habit · ${habit.scheduleLabel}',
              triggerAtMillis: triggerAt.millisecondsSinceEpoch,
            ),
          );
        }
      }
    }

    return NotificationSchedulePlan(
      items: items,
      validOverdueKeys: validOverdueKeys,
    );
  }

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<NotificationSyncResult> syncSchedule({
    required List<TodoTask> tasks,
    required List<TimeBlock> timeBlocks,
    List<Habit> habits = const [],
    NotificationSettings settings = const NotificationSettings(),
  }) async {
    if (!_isAndroid) {
      return const NotificationSyncResult(success: true, scheduledCount: 0);
    }
    final plan = buildSchedulePlan(
      tasks: tasks,
      timeBlocks: timeBlocks,
      habits: habits,
      settings: settings,
    );
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'syncNotifications',
        {
          'items': plan.items.map((e) => e.toMap()).toList(),
          'validOverdueKeys': plan.validOverdueKeys,
          'soundEnabled': settings.soundEnabled,
          'vibrationEnabled': settings.vibrationEnabled,
          'snoozeMinutes': settings.snoozeMinutes,
          'soundType': settings.soundType,
        },
      );
      final success = raw == null || raw['success'] == true;
      final scheduledCount =
          (raw?['scheduledCount'] as num?)?.toInt() ?? plan.items.length;
      final notificationsAllowed = raw?['notificationsAllowed'] != false;
      final exactAlarmsAllowed = raw?['exactAlarmsAllowed'] != false;
      final error = raw?['error']?.toString();
      lastSyncError = success ? null : (error ?? 'Failed to schedule reminders.');
      lastScheduledCount = scheduledCount;
      return NotificationSyncResult(
        success: success,
        scheduledCount: scheduledCount,
        notificationsAllowed: notificationsAllowed,
        exactAlarmsAllowed: exactAlarmsAllowed,
        errorMessage: error,
      );
    } catch (e) {
      final message = e.toString();
      lastSyncError = message;
      return NotificationSyncResult(
        success: false,
        scheduledCount: 0,
        errorMessage: message,
      );
    }
  }

  Future<void> previewSound(String soundType) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('previewSound', {
        'soundType': soundType,
      });
    } catch (_) {}
  }

  Future<NotificationSyncResult> sendTestNotification(
    NotificationSettings settings,
  ) async {
    if (!_isAndroid) {
      return const NotificationSyncResult(
        success: false,
        errorMessage: 'Test notifications are supported on Android devices.',
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'sendTestNotification',
        {
          'soundEnabled': settings.soundEnabled,
          'vibrationEnabled': settings.vibrationEnabled,
          'soundType': settings.soundType,
        },
      );
      final success = raw == null || raw['success'] == true;
      return NotificationSyncResult(
        success: success,
        errorMessage: raw?['error']?.toString(),
      );
    } catch (e) {
      return NotificationSyncResult(
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<NotificationSyncResult> scheduleTestInOneMinute(
    NotificationSettings settings,
  ) async {
    if (!_isAndroid) {
      return const NotificationSyncResult(
        success: false,
        errorMessage: 'Scheduled tests are supported on Android devices.',
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'scheduleTestInOneMinute',
        {
          'soundEnabled': settings.soundEnabled,
          'vibrationEnabled': settings.vibrationEnabled,
          'soundType': settings.soundType,
        },
      );
      final success = raw != null && raw['success'] == true;
      return NotificationSyncResult(
        success: success,
        exactAlarmsAllowed: raw?['exactAlarmsAllowed'] != false,
        triggerAtMillis: (raw?['triggerAtMillis'] as num?)?.toInt(),
        errorMessage: raw?['error']?.toString(),
      );
    } catch (e) {
      return NotificationSyncResult(
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> shareText(String text, {String? subject}) async {
    if (text.trim().isEmpty) return false;
    if (_isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('shareText', {
          'text': text,
          'subject': subject,
        });
        if (ok == true) return true;
      } catch (_) {}
    }
    await Clipboard.setData(ClipboardData(text: text));
    return false;
  }

  Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (!_isAndroid) {
      return const NotificationPermissionStatus(
        notificationsAllowed: true,
        exactAlarmsAllowed: true,
        ignoringBatteryOptimizations: true,
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissionStatus',
      );
      if (raw == null) {
        return const NotificationPermissionStatus(
          notificationsAllowed: false,
          exactAlarmsAllowed: false,
          ignoringBatteryOptimizations: false,
        );
      }
      return NotificationPermissionStatus(
        notificationsAllowed: raw['notificationsAllowed'] == true,
        exactAlarmsAllowed: raw['exactAlarmsAllowed'] == true,
        ignoringBatteryOptimizations:
            raw['ignoringBatteryOptimizations'] == true,
      );
    } catch (_) {
      return const NotificationPermissionStatus(
        notificationsAllowed: false,
        exactAlarmsAllowed: false,
        ignoringBatteryOptimizations: false,
      );
    }
  }

  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> openExactAlarmSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  Future<void> openBatterySettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openBatterySettings');
    } catch (_) {}
  }

  Future<void> updateFocusNotification({
    required String title,
    required int remainingSeconds,
    required bool isRunning,
    required NotificationSettings settings,
    int? endTimeMillis,
  }) async {
    if (!_isAndroid) return;
    if (!settings.masterEnabled || !settings.focusAlertsEnabled) {
      await cancelFocusNotification();
      return;
    }
    final mins = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (remainingSeconds % 60).toString().padLeft(2, '0');
    try {
      await _channel.invokeMethod<void>('updateFocusNotification', {
        'title': title,
        'timeText': '$mins:$secs',
        'isRunning': isRunning,
        'endTimeMillis': endTimeMillis ?? 0,
      });
    } catch (_) {}
  }

  Future<void> cancelFocusNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelFocusNotification');
    } catch (_) {}
  }

  Future<void> scheduleFocusCompleteAlarm({
    required int triggerAtMillis,
    required String title,
    required String body,
    required NotificationSettings settings,
  }) async {
    if (!_isAndroid ||
        !settings.masterEnabled ||
        !settings.focusAlertsEnabled) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('scheduleFocusCompleteAlarm', {
        'triggerAtMillis': triggerAtMillis,
        'title': title,
        'body': body,
        'soundEnabled': settings.soundEnabled,
        'vibrationEnabled': settings.vibrationEnabled,
        'soundType': settings.soundType,
      });
    } catch (_) {}
  }

  Future<void> cancelFocusCompleteAlarm() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelFocusCompleteAlarm');
    } catch (_) {}
  }

  Future<void> showFocusAlert({
    required String title,
    required String body,
    required NotificationSettings settings,
  }) async {
    if (!_isAndroid ||
        !settings.masterEnabled ||
        !settings.focusAlertsEnabled) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('showFocusAlert', {
        'title': title,
        'body': body,
        'soundEnabled': settings.soundEnabled,
        'vibrationEnabled': settings.vibrationEnabled,
        'soundType': settings.soundType,
      });
    } catch (_) {}
  }

  Future<void> scheduleSnooze({
    required String type,
    required String itemId,
    required String title,
    required String body,
    required int minutes,
  }) async {
    if (!_isAndroid) return;
    final triggerAt = DateTime.now().add(Duration(minutes: minutes));
    try {
      await _channel.invokeMethod<void>('scheduleOneShot', {
        'id': stableId('snooze|$type|$itemId'),
        'type': type,
        'itemId': itemId,
        'title': title,
        'body': body,
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  Future<void> bindTapHandler(
    void Function(NotificationTapPayload payload) onTap,
  ) async {
    _onTap = onTap;
    if (!_isAndroid) return;

    if (!_listenerAttached) {
      _listenerAttached = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onNotificationTapped' ||
            call.method == 'onNotificationAction') {
          final args = call.arguments as Map<dynamic, dynamic>?;
          final payload = _parsePayload(args);
          if (payload != null) {
            _onTap?.call(payload);
          }
        }
      });
    }

    try {
      final initial =
          await _channel.invokeMapMethod<String, dynamic>('getInitialNotification');
      final payload = _parsePayload(initial);
      if (payload != null) {
        _onTap?.call(payload);
      }
      await drainPendingActions();
    } catch (_) {}
  }

  Future<void> drainPendingActions() async {
    if (!_isAndroid || _onTap == null) return;
    try {
      final list = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'getPendingActions',
      );
      if (list == null) return;
      for (final raw in list) {
        final payload = _parsePayload(raw);
        if (payload != null) {
          _onTap?.call(payload);
        }
      }
    } catch (_) {}
  }

  NotificationTapPayload? _parsePayload(Map<dynamic, dynamic>? map) {
    if (map == null) return null;
    final type = map['type']?.toString() ?? '';
    final itemId = map['itemId']?.toString() ?? '';
    if (type.isEmpty || itemId.isEmpty) return null;
    return NotificationTapPayload(
      type: type,
      itemId: itemId,
      action: map['action']?.toString(),
      title: map['title']?.toString(),
      body: map['body']?.toString(),
    );
  }
}
