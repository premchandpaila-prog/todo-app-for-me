import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/todo_models.dart';
import '../theme/vesper_theme.dart';

class ReminderSelector extends StatelessWidget {
  const ReminderSelector({
    super.key,
    required this.selectedMinutes,
    required this.onChanged,
  });

  final int? selectedMinutes;
  final ValueChanged<int?> onChanged;

  static const List<int?> presets = <int?>[
    null,
    0,
    5,
    10,
    15,
    30,
    60,
  ];

  static String formatLabel(int? minutes) {
    if (minutes == null) return 'None';
    if (minutes == 0) return 'At time';
    if (minutes < 60) return '${minutes}m';
    if (minutes % 60 == 0) return '${minutes ~/ 60}h';
    return TimeBlock.formatDuration(minutes);
  }

  Future<void> _pickCustom(BuildContext context) async {
    final ctrl = TextEditingController(
      text: (selectedMinutes != null && selectedMinutes! > 0)
          ? selectedMinutes.toString()
          : '20',
    );
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VesperColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: VesperColors.hairlineStrong),
        ),
        title: Text(
          'Custom reminder',
          style: VesperText.sans(
            size: 16,
            weight: FontWeight.w600,
            color: VesperColors.textPrimary,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          style: VesperText.mono(size: 15, color: VesperColors.textPrimary),
          decoration: const InputDecoration(
            labelText: 'Minutes before',
            hintText: 'e.g. 20',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(
              foregroundColor: VesperColors.textSecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Cancel',
              style: VesperText.sans(
                size: 13.5,
                color: VesperColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final mins = int.tryParse(ctrl.text.trim());
              if (mins != null && mins > 0) {
                Navigator.of(ctx).pop(mins.clamp(1, 1440));
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: VesperColors.amber,
              foregroundColor: const Color(0xFF171B10),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Set',
              style: VesperText.sans(
                size: 13.5,
                weight: FontWeight.w700,
                color: const Color(0xFF171B10),
              ),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result != null) {
      HapticFeedback.selectionClick();
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustom =
        selectedMinutes != null && !presets.contains(selectedMinutes);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...presets.map((mins) {
            final selected = selectedMinutes == mins;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(mins);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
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
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (mins != null) ...[
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 13.5,
                          color: selected
                              ? VesperColors.amberLight
                              : VesperColors.textTertiary,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        formatLabel(mins),
                        style: VesperText.sans(
                          size: 12,
                          weight: selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected
                              ? VesperColors.amberLight
                              : VesperColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          GestureDetector(
            onTap: () => _pickCustom(context),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isCustom
                    ? VesperColors.amberSoftStrong
                    : VesperColors.surfaceElevated,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isCustom
                      ? VesperColors.amber.withValues(alpha: 0.5)
                      : VesperColors.hairline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 13.5,
                    color: isCustom
                        ? VesperColors.amberLight
                        : VesperColors.textTertiary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isCustom ? formatLabel(selectedMinutes) : 'Custom',
                    style: VesperText.sans(
                      size: 12,
                      weight: isCustom ? FontWeight.w600 : FontWeight.w500,
                      color: isCustom
                          ? VesperColors.amberLight
                          : VesperColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
