import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/vesper_theme.dart';

class EventColorPicker extends StatelessWidget {
  const EventColorPicker({
    super.key,
    required this.selectedColorHex,
    required this.onChanged,
    this.fallbackColor,
  });

  final String? selectedColorHex;
  final ValueChanged<String?> onChanged;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    final normalizedSelected = selectedColorHex?.toUpperCase();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Default (inherit category colour)
          if (fallbackColor != null)
            Padding(
              padding: const EdgeInsets.only(right: 9),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(null);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fallbackColor!.withValues(alpha: 0.25),
                    border: Border.all(
                      color: normalizedSelected == null
                          ? VesperColors.textPrimary
                          : fallbackColor!.withValues(alpha: 0.55),
                      width: normalizedSelected == null ? 2.0 : 1.0,
                    ),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 13,
                    color: normalizedSelected == null
                        ? VesperColors.textPrimary
                        : fallbackColor,
                  ),
                ),
              ),
            ),
          ...VesperColors.eventPalette.map((color) {
            final hex = VesperColors.colorToHex(color).toUpperCase();
            final selected = normalizedSelected == hex;
            return Padding(
              padding: const EdgeInsets.only(right: 9),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(hex);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: Border.all(
                      color: selected
                          ? VesperColors.textPrimary
                          : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: color.computeLuminance() > 0.55
                              ? const Color(0xFF171B10)
                              : Colors.white,
                        )
                      : null,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
