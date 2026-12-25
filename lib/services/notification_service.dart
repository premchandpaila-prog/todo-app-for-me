import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/todo_models.dart';

class NotificationTapPayload {
  const NotificationTapPayload({
    required this.type,
    required this.itemId,
  });

  final String type; // 'timeline' | 'task'
  final String itemId;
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
  final String type;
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

class NotificationService {
  NotificationService();

  static const MethodChannel _channel =
      MethodChannel('com.vesper.vesper_todo/notifications');

  bool _listenerAttached = false;
  void Function(NotificationTapPayload payload)? _onTap;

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

  /// Builds the complete notification schedule for strictly two categories:
  /// 1) Upcoming timeline events (with recurrence support)
  /// 2) Overdue incomplete tasks (one notification per deadline)
  static NotificationSchedulePlan buildSchedulePlan({
    required List<TodoTask> tasks,
    required List<TimeBlock> timeBlocks,
    DateTime? nowOverride,
    int recurringHorizonDays = 14,
  }) {
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <ScheduledNotificationSpec>[];
    final validOverdueKeys = <String>[];

    // 1. Upcoming timeline event reminders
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
        final triggerAt = eventStart.subtract(Duration(minutes: leadMinutes));
        if (!triggerAt.isAfter(now)) continue;

        final dayKey = TimeBlock.dateKey(day);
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

    // 2. Overdue task alerts (only incomplete tasks with a scheduled deadline)
    for (final task in tasks) {
      if (task.isCompleted) continue;
      final deadline = taskDeadline(task);
      if (deadline == null) continue;

      final overdueKey = '${task.id}|${deadline.toIso8601String()}';
      validOverdueKeys.add(overdueKey);

      final id = stableId('overdue|$overdueKey');
      final formattedDeadline = task.hasDueTime
          ? DateFormat('MMM d · h:mm a').format(deadline)
          : DateFormat('MMM d').format(deadline);

      items.add(
        ScheduledNotificationSpec(
          id: id,
          type: 'overdue',
          itemId: task.id,
          title: 'Overdue: ${task.title}',
          body: 'Scheduled deadline passed ($formattedDeadline).',
          triggerAtMillis: deadline.millisecondsSinceEpoch,
          overdueKey: overdueKey,
        ),
      );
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

  Future<void> syncSchedule({
    required List<TodoTask> tasks,
    required List<TimeBlock> timeBlocks,
  }) async {
    if (!_isAndroid) return;
    final plan = buildSchedulePlan(tasks: tasks, timeBlocks: timeBlocks);
    try {
      await _channel.invokeMethod<bool>('syncNotifications', {
        'items': plan.items.map((e) => e.toMap()).toList(),
        'validOverdueKeys': plan.validOverdueKeys,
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
        if (call.method == 'onNotificationTapped') {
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
    } catch (_) {}
  }

  NotificationTapPayload? _parsePayload(Map<dynamic, dynamic>? map) {
    if (map == null) return null;
    final type = map['type']?.toString() ?? '';
    final itemId = map['itemId']?.toString() ?? '';
    if (type.isEmpty || itemId.isEmpty) return null;
    return NotificationTapPayload(type: type, itemId: itemId);
  }
}
