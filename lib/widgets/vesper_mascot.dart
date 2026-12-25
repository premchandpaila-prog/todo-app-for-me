import 'package:material_ui/material_ui.dart';

/// Displays the official Vesper eight-pointed green star mascot asset
/// faithfully without modifying or reinterpreting its design.
class VesperMascot extends StatefulWidget {
  const VesperMascot({
    super.key,
    this.size = 64,
    this.animate = false,
    this.celebrate = false,
  });

  final double size;
  final bool animate;
  final bool celebrate;

  @override
  State<VesperMascot> createState() => _VesperMascotState();
}

class _VesperMascotState extends State<VesperMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _floatY;
  late final Animation<double> _tilt;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.celebrate ? 900 : 2400),
    );
    _floatY = Tween<double>(
      begin: 0,
      end: widget.celebrate ? -8 : -4,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    _tilt = Tween<double>(
      begin: widget.celebrate ? -0.06 : -0.02,
      end: widget.celebrate ? 0.06 : 0.02,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));

    if (widget.animate || widget.celebrate) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant VesperMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate || widget.celebrate) {
      _ctrl.duration = Duration(milliseconds: widget.celebrate ? 900 : 2400);
      if (!_ctrl.isAnimating) {
        _ctrl.repeat(reverse: true);
      }
    } else if (_ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.reset();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/vesper_mascot.png',
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Vesper star mascot',
    );

    if (!widget.animate && !widget.celebrate) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: image,
      );
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _floatY.value),
          child: Transform.rotate(
            angle: _tilt.value,
            child: child,
          ),
        );
      },
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: image,
      ),
    );
  }
}
