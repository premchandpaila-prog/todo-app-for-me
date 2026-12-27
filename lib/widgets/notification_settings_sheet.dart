import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/vesper_store.dart';
import '../models/todo_models.dart';
import '../services/notification_service.dart';
import '../theme/vesper_theme.dart';

Future<void> showNotificationSettingsSheet({
  required BuildContext context,
  required VesperStore store,
  NotificationService? notificationService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _NotificationSettingsSheet(
      store: store,
      notificationService: notificationService ?? NotificationService(),
    ),
  );
}

class _NotificationSettingsSheet extends StatefulWidget {
  const _NotificationSettingsSheet({
    required this.store,
    required this.notificationService,
  });

  final VesperStore store;
  final NotificationService notificationService;

  @override
  State<_NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends State<_NotificationSettingsSheet>
    with WidgetsBindingObserver {
  static const List<int> _snoozeOptions = <int>[5, 10, 15, 30];
  static const List<MapEntry<String, String>> _soundOptions = [
    MapEntry('default', 'Default'),
    MapEntry('alarm', 'Alarm'),
    MapEntry('ringtone', 'Ringtone'),
    MapEntry('silent', 'Silent'),
  ];

  NotificationPermissionStatus? _permStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _refreshPermissions() async {
    final status = await widget.notificationService.getPermissionStatus();
    if (mounted) {
      setState(() => _permStatus = status);
    }
  }

  Future<void> _pickQuietTime(
    BuildContext context, {
    required bool isStart,
    required NotificationSettings current,
  }) async {
    final mins = isStart ? current.quietStartMinutes : current.quietEndMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: mins ~/ 60, minute: mins % 60),
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    final total = picked.hour * 60 + picked.minute;
    await widget.store.updateNotificationSettings(
      isStart
          ? current.copyWith(quietStartMinutes: total)
          : current.copyWith(quietEndMinutes: total),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final service = widget.notificationService;
    final perms = _permStatus;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.notificationSettings;
        final enabled = s.masterEnabled;

        return Container(
          margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 36),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: VesperColors.surfaceBase,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: VesperColors.hairlineStrong),
              left: BorderSide(color: VesperColors.hairline),
              right: BorderSide(color: VesperColors.hairline),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
          child: SingleChildScrollView(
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
                  'NOTIFICATIONS',
                  style: VesperText.label(
                    size: 11,
                    letterSpacing: 1.5,
                    color: VesperColors.amber,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Reminders & Alerts',
                  style: VesperText.serif(size: 28, height: 1.08),
                ),
                const SizedBox(height: 14),

                // Permission & delivery health guidance
                if (perms != null && !perms.allHealthy) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: VesperColors.terracottaSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: VesperColors.terracotta.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ACTION NEEDED FOR RELIABLE ALERTS',
                          style: VesperText.label(
                            size: 9.5,
                            letterSpacing: 1.0,
                            color: VesperColors.terracotta,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (!perms.notificationsAllowed)
                          _PermissionRow(
                            label: 'Notifications permission',
                            onFix: () => service.openNotificationSettings(),
                          ),
                        if (!perms.exactAlarmsAllowed)
                          _PermissionRow(
                            label: 'Exact alarms & reminders',
                            onFix: () => service.openExactAlarmSettings(),
                          ),
                        if (!perms.ignoringBatteryOptimizations)
                          _PermissionRow(
                            label: 'Unrestricted battery usage',
                            onFix: () => service.openBatterySettings(),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Master toggle
                _ToggleRow(
                  icon: Icons.notifications_active_outlined,
                  title: 'Allow notifications',
                  subtitle: 'Master switch for all Vesper alerts',
                  value: s.masterEnabled,
                  onChanged: (v) => store.updateNotificationSettings(
                    s.copyWith(masterEnabled: v),
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(color: VesperColors.divider, height: 1),
                ),

                Text('CATEGORIES', style: VesperText.label(size: 10.5)),
                const SizedBox(height: 8),
                Opacity(
                  opacity: enabled ? 1.0 : 0.45,
                  child: Column(
                    children: [
                      _ToggleRow(
                        icon: Icons.view_timeline_outlined,
                        title: 'Timeline events',
                        value: s.timelineRemindersEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(timelineRemindersEnabled: v),
                                )
                            : null,
                      ),
                      _ToggleRow(
                        icon: Icons.check_circle_outline_rounded,
                        title: 'Task deadlines & overdue',
                        value: s.taskRemindersEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(taskRemindersEnabled: v),
                                )
                            : null,
                      ),
                      _ToggleRow(
                        icon: Icons.local_fire_department_outlined,
                        title: 'Habit reminders',
                        value: s.habitRemindersEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(habitRemindersEnabled: v),
                                )
                            : null,
                      ),
                      _ToggleRow(
                        icon: Icons.timelapse_rounded,
                        title: 'Focus timer & alerts',
                        value: s.focusAlertsEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(focusAlertsEnabled: v),
                                )
                            : null,
                      ),
                    ],
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(color: VesperColors.divider, height: 1),
                ),

                Text('ALERT STYLE', style: VesperText.label(size: 10.5)),
                const SizedBox(height: 8),
                Opacity(
                  opacity: enabled ? 1.0 : 0.45,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ToggleRow(
                        icon: Icons.volume_up_outlined,
                        title: 'Sound',
                        value: s.soundEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(soundEnabled: v),
                                )
                            : null,
                      ),
                      _ToggleRow(
                        icon: Icons.vibration_rounded,
                        title: 'Vibration',
                        value: s.vibrationEnabled,
                        onChanged: enabled
                            ? (v) => store.updateNotificationSettings(
                                  s.copyWith(vibrationEnabled: v),
                                )
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'SOUND TONE',
                            style: VesperText.label(size: 10),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: enabled && s.soundEnabled
                                ? () => service.previewSound(s.soundType)
                                : null,
                            style: TextButton.styleFrom(
                              foregroundColor: VesperColors.amberLight,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 15),
                            label: Text(
                              'Preview',
                              style: VesperText.sans(
                                size: 12,
                                weight: FontWeight.w600,
                                color: VesperColors.amberLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: _soundOptions.map((entry) {
                          final selected = s.soundType == entry.key;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: entry.key == _soundOptions.last.key
                                    ? 0
                                    : 6,
                              ),
                              child: GestureDetector(
                                onTap: enabled
                                    ? () {
                                        HapticFeedback.selectionClick();
                                        store.updateNotificationSettings(
                                          s.copyWith(
                                            soundType: entry.key,
                                            soundEnabled:
                                                entry.key != 'silent',
                                          ),
                                        );
                                      }
                                    : null,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? VesperColors.amberSoftStrong
                                        : VesperColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: selected
                                          ? VesperColors.amber
                                              .withValues(alpha: 0.5)
                                          : VesperColors.hairline,
                                    ),
                                  ),
                                  child: Text(
                                    entry.value,
                                    style: VesperText.sans(
                                      size: 11.5,
                                      weight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: selected
                                          ? VesperColors.amberLight
                                          : VesperColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                Text('DEFAULT SNOOZE', style: VesperText.label(size: 10.5)),
                const SizedBox(height: 8),
                Row(
                  children: _snoozeOptions.map((mins) {
                    final selected = s.snoozeMinutes == mins;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: mins == _snoozeOptions.last ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            store.updateNotificationSettings(
                              s.copyWith(snoozeMinutes: mins),
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected
                                  ? VesperColors.amberSoftStrong
                                  : VesperColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: selected
                                    ? VesperColors.amber.withValues(alpha: 0.5)
                                    : VesperColors.hairline,
                              ),
                            ),
                            child: Text(
                              '${mins}m',
                              style: VesperText.mono(
                                size: 12,
                                color: selected
                                    ? VesperColors.amberLight
                                    : VesperColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: VesperColors.divider, height: 1),
                ),

                _ToggleRow(
                  icon: Icons.bedtime_outlined,
                  title: 'Quiet hours',
                  subtitle: 'Defer alerts until quiet hours end',
                  value: s.quietHoursEnabled,
                  onChanged: enabled
                      ? (v) => store.updateNotificationSettings(
                            s.copyWith(quietHoursEnabled: v),
                          )
                      : null,
                ),
                if (s.quietHoursEnabled && enabled) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _QuietTimeTile(
                          label: 'From',
                          value: TimeBlock.formatMinutes(s.quietStartMinutes),
                          onTap: () => _pickQuietTime(
                            context,
                            isStart: true,
                            current: s,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuietTimeTile(
                          label: 'Until',
                          value: TimeBlock.formatMinutes(s.quietEndMinutes),
                          onTap: () => _pickQuietTime(
                            context,
                            isStart: false,
                            current: s,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                if (service.lastSyncError != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: VesperColors.terracottaSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: VesperColors.terracotta.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'Last sync error: ${service.lastSyncError}',
                      style: VesperText.sans(
                        size: 11.5,
                        color: VesperColors.terracotta,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: enabled
                              ? () async {
                                  HapticFeedback.mediumImpact();
                                  final res =
                                      await service.sendTestNotification(s);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context)
                                      .clearSnackBars();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration:
                                          const Duration(milliseconds: 2600),
                                      content: Text(
                                        res.success
                                            ? 'Test notification sent.'
                                            : (res.errorMessage ??
                                                'Failed to send test notification.'),
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: VesperColors.amberLight,
                            side: BorderSide(
                              color: VesperColors.amber.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            size: 16,
                          ),
                          label: Text(
                            'Test Now',
                            style: VesperText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: enabled
                                  ? VesperColors.amberLight
                                  : VesperColors.textDisabled,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: enabled
                              ? () async {
                                  HapticFeedback.mediumImpact();
                                  final res = await service
                                      .scheduleTestInOneMinute(s);
                                  if (!context.mounted) return;
                                  final String msg;
                                  if (res.success &&
                                      res.triggerAtMillis != null) {
                                    final dt =
                                        DateTime.fromMillisecondsSinceEpoch(
                                      res.triggerAtMillis!,
                                    );
                                    final time = TimeBlock.formatMinutes(
                                      dt.hour * 60 + dt.minute,
                                    );
                                    final exactNote = res.exactAlarmsAllowed
                                        ? ''
                                        : ' (approximate — allow exact alarms for precision)';
                                    msg =
                                        'Test scheduled for $time$exactNote.';
                                  } else {
                                    msg = res.errorMessage ??
                                        'Failed to schedule 1-minute test.';
                                  }
                                  ScaffoldMessenger.of(context)
                                      .clearSnackBars();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration:
                                          const Duration(milliseconds: 3000),
                                      content: Text(msg),
                                    ),
                                  );
                                }
                              : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: VesperColors.amberLight,
                            side: BorderSide(
                              color: VesperColors.amber.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(
                            Icons.schedule_rounded,
                            size: 16,
                          ),
                          label: Text(
                            'Test in 1 Min',
                            style: VesperText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: enabled
                                  ? VesperColors.amberLight
                                  : VesperColors.textDisabled,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.label,
    required this.onFix,
  });

  final String label;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: VesperColors.terracotta,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: VesperText.sans(
                size: 12.5,
                color: VesperColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: onFix,
            style: TextButton.styleFrom(
              foregroundColor: VesperColors.amberLight,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Fix',
              style: VesperText.sans(
                size: 12,
                weight: FontWeight.w700,
                color: VesperColors.amberLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 19, color: VesperColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: VesperText.sans(
                    size: 13.5,
                    weight: FontWeight.w500,
                    color: VesperColors.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: VesperText.sans(
                      size: 11.5,
                      color: VesperColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: VesperColors.oled,
            activeTrackColor: VesperColors.amber,
            inactiveTrackColor: VesperColors.surfaceRaised,
            onChanged: onChanged == null
                ? null
                : (v) {
                    HapticFeedback.selectionClick();
                    onChanged!(v);
                  },
          ),
        ],
      ),
    );
  }
}

class _QuietTimeTile extends StatelessWidget {
  const _QuietTimeTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: VesperColors.surfaceElevated,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: VesperColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: VesperText.label(
                size: 9.5,
                color: VesperColors.textTertiary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: VesperText.mono(
                size: 13,
                weight: FontWeight.w600,
                color: VesperColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
