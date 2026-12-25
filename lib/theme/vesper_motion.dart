import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Centralized motion tokens and GPU-accelerated animation primitives for Vesper.
///
/// All helpers automatically honor the OS reduced-motion preference
/// (`MediaQuery.disableAnimationsOf(context)`).
class VesperMotion {
  const VesperMotion._();

  // Consistent fast iOS-inspired durations (120–280ms)
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration sheet = Duration(milliseconds: 280);

  // Consistent easing curves
  static const Curve standard = Curves.easeOutCubic;
  static const Curve enter = Curves.easeOutQuart;
  static const Curve exit = Curves.easeInCubic;
  static const Curve snap = Curves.easeInOutCubic;

  /// Tuned critically-damped-feeling spring for active navigation indicators
  /// and tactile rebounds.
  static const SpringDescription spring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 32.0,
  );

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration duration(BuildContext context, Duration base) {
    return reduceMotion(context) ? Duration.zero : base;
  }

  /// Smooth GPU-accelerated fade + subtle directional slide transition builder
  /// suitable for `AnimatedSwitcher`.
  static Widget fadeSlideBuilder(
    Widget child,
    Animation<double> animation, {
    Offset beginOffset = const Offset(0.035, 0),
  }) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: enter,
      reverseCurve: exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: beginOffset,
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// GPU-accelerated press micro-interaction using scale transform with zero
/// layout shift. Ideal for buttons, cards, FABs, and interactive chips.
class VesperPressable extends StatefulWidget {
  const VesperPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.965,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final HitTestBehavior behavior;

  @override
  State<VesperPressable> createState() => _VesperPressableState();
}

class _VesperPressableState extends State<VesperPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final dur = VesperMotion.duration(context, VesperMotion.instant);
    return Listener(
      behavior: widget.behavior,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed ? widget.scaleDown : 1.0,
          duration: dur,
          curve: _pressed ? Curves.easeOut : VesperMotion.standard,
          child: widget.child,
        ),
      ),
    );
  }
}

/// State-preserving tab switcher that animates smoothly between tabs using GPU
/// opacity and subtle horizontal slide while keeping scroll positions intact.
///
/// Crucially, [TickerMode] is applied *inside* the transition widgets so
/// switching away from a tab never freezes its own fade-out animation, and
/// inactive tabs are strictly hidden once the transition completes.
class VesperTabSwitcher extends StatefulWidget {
  const VesperTabSwitcher({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<VesperTabSwitcher> createState() => _VesperTabSwitcherState();
}

class _VesperTabSwitcherState extends State<VesperTabSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late int _currentIndex;
  int? _previousIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.index;
    _ctrl = AnimationController(
      vsync: this,
      duration: VesperMotion.fast,
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _previousIndex != null) {
          setState(() => _previousIndex = null);
        }
      });
  }

  @override
  void didUpdateWidget(covariant VesperTabSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != _currentIndex) {
      final dur = VesperMotion.duration(context, VesperMotion.fast);
      _previousIndex = _currentIndex;
      _currentIndex = widget.index;
      if (dur == Duration.zero) {
        _previousIndex = null;
        _ctrl.value = 1.0;
      } else {
        _ctrl.duration = dur;
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prev = _previousIndex;
    final movingForward = prev == null || _currentIndex >= prev;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final tEnter = VesperMotion.enter.transform(_ctrl.value);
        final tExit = 1.0 - VesperMotion.exit.transform(_ctrl.value);

        return Stack(
          fit: StackFit.expand,
          children: List<Widget>.generate(widget.children.length, (i) {
            final isCurrent = i == _currentIndex;
            final isPrevious = prev != null && i == prev && _ctrl.value < 1.0;
            final isVisible = isCurrent || isPrevious;

            double opacity;
            Offset offset;
            if (isCurrent) {
              opacity = tEnter;
              final dx = (1.0 - tEnter) * (movingForward ? 0.03 : -0.03);
              offset = Offset(dx, 0);
            } else if (isPrevious) {
              opacity = tExit;
              final dx = (1.0 - tExit) * (movingForward ? -0.025 : 0.025);
              offset = Offset(dx, 0);
            } else {
              opacity = 0.0;
              offset = Offset.zero;
            }

            return Offstage(
              offstage: !isVisible,
              child: IgnorePointer(
                ignoring: !isCurrent,
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: FractionalTranslation(
                    translation: offset,
                    child: TickerMode(
                      enabled: isCurrent,
                      child: RepaintBoundary(child: widget.children[i]),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Smooth spring-driven sliding pill indicator for bottom navigation bars.
class VesperSpringNavIndicator extends StatefulWidget {
  const VesperSpringNavIndicator({
    super.key,
    required this.index,
    required this.count,
    required this.child,
    this.color,
    this.borderRadius = 14,
  });

  final int index;
  final int count;
  final Widget child;
  final Color? color;
  final double borderRadius;

  @override
  State<VesperSpringNavIndicator> createState() =>
      _VesperSpringNavIndicatorState();
}

class _VesperSpringNavIndicatorState extends State<VesperSpringNavIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  double _position = 0;

  @override
  void initState() {
    super.initState();
    _position = widget.index.toDouble();
    _ctrl = AnimationController.unbounded(vsync: this, value: _position)
      ..addListener(() {
        setState(() => _position = _ctrl.value);
      });
  }

  @override
  void didUpdateWidget(covariant VesperSpringNavIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (VesperMotion.reduceMotion(context)) {
        _ctrl.stop();
        _ctrl.value = widget.index.toDouble();
      } else {
        final sim = SpringSimulation(
          VesperMotion.spring,
          _ctrl.value,
          widget.index.toDouble(),
          0,
        );
        _ctrl.animateWith(sim);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final slotWidth = constraints.maxWidth / widget.count;
        final pillWidth = (slotWidth - 12).clamp(28.0, 54.0);
        final left = (_position * slotWidth) + (slotWidth - pillWidth) / 2;

        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            Positioned(
              left: left,
              top: 10,
              width: pillWidth,
              height: 27,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                ),
              ),
            ),
            widget.child,
          ],
        );
      },
    );
  }
}

/// Custom iOS-inspired page route combining smooth GPU fade and slide-in from
/// the right with automatic reduced-motion handling.
class VesperPageRoute<T> extends PageRouteBuilder<T> {
  VesperPageRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: VesperMotion.sheet,
          reverseTransitionDuration: VesperMotion.fast,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (VesperMotion.reduceMotion(context)) {
              return child;
            }
            final enterCurve = CurvedAnimation(
              parent: animation,
              curve: VesperMotion.enter,
              reverseCurve: VesperMotion.exit,
            );
            final exitCurve = CurvedAnimation(
              parent: secondaryAnimation,
              curve: VesperMotion.standard,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(enterCurve),
              child: FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(enterCurve),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 1.0, end: 0.97).animate(exitCurve),
                  child: child,
                ),
              ),
            );
          },
        );
}
