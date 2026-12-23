import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/vesper_theme.dart';

class VesperCheckbox extends StatefulWidget {
  const VesperCheckbox({
    super.key,
    required this.checked,
    required this.onChanged,
    this.ringColor,
    this.size = 24,
  });

  final bool checked;
  final VoidCallback onChanged;
  final Color? ringColor;
  final double size;

  @override
  State<VesperCheckbox> createState() => _VesperCheckboxState();
}

class _VesperCheckboxState extends State<VesperCheckbox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.84)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.84, end: 1.1)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.1, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
    ]).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    _ctrl.forward(from: 0);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final activeBorder = widget.ringColor ?? VesperColors.hairlineStrong;
    return GestureDetector(
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: ScaleTransition(
          scale: _scale,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.checked ? VesperColors.amber : Colors.transparent,
              border: Border.all(
                color: widget.checked
                    ? VesperColors.amber
                    : activeBorder.withValues(alpha: 0.85),
                width: widget.checked ? 1.5 : 1.6,
              ),
            ),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: widget.checked ? 1.0 : 0.0,
              child: Icon(
                Icons.check_rounded,
                size: widget.size * 0.64,
                color: VesperColors.oled,
                weight: 700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
