import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/vesper_theme.dart';

/// Describes an action row in [VesperPopupMenuButton] / [showVesperContextMenu].
class VesperPopupMenuItem<T> {
  const VesperPopupMenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.isDestructive = false,
    this.isSelected = false,
    this.dividerBefore = false,
    this.accentColor,
  });

  final T value;
  final String label;
  final IconData icon;
  final bool isDestructive;
  final bool isSelected;
  final bool dividerBefore;
  final Color? accentColor;
}

/// Reusable Vesper-styled contextual popup menu button with smooth fade/scale
/// entrance, olive-charcoal surface, 20px rounded corners, subtle border,
/// outline icons, translucent lime selection/press feedback, and soft
/// coral-red destructive styling.
class VesperPopupMenuButton<T> extends StatelessWidget {
  const VesperPopupMenuButton({
    super.key,
    required this.items,
    required this.onSelected,
    this.icon = Icons.more_vert_rounded,
    this.iconSize = 18,
    this.iconColor = VesperColors.textTertiary,
    this.tooltip = 'Options',
    this.minWidth = 212,
    this.buttonSize = 32,
  });

  final List<VesperPopupMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final String tooltip;
  final double minWidth;
  final double buttonSize;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    HapticFeedback.selectionClick();
    final origin = box.localToGlobal(Offset.zero);
    final anchorRect = origin & box.size;
    final selected = await showVesperContextMenu<T>(
      context: context,
      anchorRect: anchorRect,
      items: items,
      minWidth: minWidth,
    );
    if (selected != null) {
      onSelected(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _open(context),
            splashColor: VesperColors.amber.withValues(alpha: 0.12),
            highlightColor: VesperColors.amberSoft,
            child: SizedBox(
              width: buttonSize,
              height: buttonSize,
              child: Icon(icon, size: iconSize, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a Vesper-styled contextual menu anchored to [anchorRect] with smart
/// viewport clamping so it never clips or overflows.
Future<T?> showVesperContextMenu<T>({
  required BuildContext context,
  required Rect anchorRect,
  required List<VesperPopupMenuItem<T>> items,
  double minWidth = 212,
  double? maxWidth,
}) {
  final disableAnim = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.28),
      transitionDuration:
          disableAnim ? Duration.zero : const Duration(milliseconds: 180),
      reverseTransitionDuration:
          disableAnim ? Duration.zero : const Duration(milliseconds: 130),
      pageBuilder: (routeContext, animation, _) {
        return _VesperMenuOverlay<T>(
          anchorRect: anchorRect,
          animation: animation,
          minWidth: minWidth,
          maxWidth: maxWidth ?? 264,
          screenMargin: 16,
          preferFullAnchorWidth: false,
          childBuilder: (close) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in items) ...[
                if (item.dividerBefore)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Divider(height: 1, color: VesperColors.hairline),
                  ),
                _VesperMenuRow(
                  icon: item.icon,
                  label: item.label,
                  isDestructive: item.isDestructive,
                  isSelected: item.isSelected,
                  accentColor: item.accentColor,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    close(item.value);
                  },
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

/// Describes a selectable option in [VesperDropdownField].
class VesperDropdownOption<T> {
  const VesperDropdownOption({
    required this.value,
    required this.label,
    this.dotColor,
    this.icon,
    this.subtitle,
  });

  final T value;
  final String label;
  final Color? dotColor;
  final IconData? icon;
  final String? subtitle;
}

/// Reusable Vesper-styled dropdown field with comfortable horizontal margins,
/// 20px rounded menu card, smooth fade/scale transition, translucent lime
/// selected highlight + trailing checkmark, and preserved category colour dots.
class VesperDropdownField<T> extends StatefulWidget {
  const VesperDropdownField({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Select…',
    this.enabled = true,
  });

  final T value;
  final List<VesperDropdownOption<T>> options;
  final ValueChanged<T> onChanged;
  final String placeholder;
  final bool enabled;

  @override
  State<VesperDropdownField<T>> createState() => _VesperDropdownFieldState<T>();
}

class _VesperDropdownFieldState<T> extends State<VesperDropdownField<T>> {
  final GlobalKey _fieldKey = GlobalKey();
  bool _isOpen = false;

  VesperDropdownOption<T>? get _selectedOption {
    for (final opt in widget.options) {
      if (opt.value == widget.value) return opt;
    }
    return widget.options.isNotEmpty ? widget.options.first : null;
  }

  Future<void> _openDropdown() async {
    if (!widget.enabled || widget.options.isEmpty) return;
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() => _isOpen = true);

    final origin = box.localToGlobal(Offset.zero);
    final anchorRect = origin & box.size;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final picked = await Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.30),
        transitionDuration:
            disableAnim ? Duration.zero : const Duration(milliseconds: 190),
        reverseTransitionDuration:
            disableAnim ? Duration.zero : const Duration(milliseconds: 135),
        pageBuilder: (routeContext, animation, _) {
          return _VesperMenuOverlay<T>(
            anchorRect: anchorRect,
            animation: animation,
            minWidth: anchorRect.width,
            maxWidth: anchorRect.width,
            screenMargin: 20,
            preferFullAnchorWidth: true,
            gap: 6,
            childBuilder: (close) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.options.map((opt) {
                final selected = opt.value == widget.value;
                return _VesperDropdownOptionRow(
                  option: opt,
                  selected: selected,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    close(opt.value);
                  },
                );
              }).toList(),
            ),
          );
        },
      ),
    );

    if (mounted) {
      setState(() => _isOpen = false);
      if (picked != null && picked != widget.value) {
        widget.onChanged(picked);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedOption;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      enabled: widget.enabled,
      expanded: _isOpen,
      label: selected?.label ?? widget.placeholder,
      child: Material(
        key: _fieldKey,
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.enabled ? _openDropdown : null,
          borderRadius: BorderRadius.circular(14),
          splashColor: VesperColors.amber.withValues(alpha: 0.08),
          highlightColor: VesperColors.amberSoft,
          child: AnimatedContainer(
            duration: disableAnim
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _isOpen
                  ? VesperColors.surfaceRaised
                  : VesperColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isOpen
                    ? VesperColors.amberMuted
                    : VesperColors.hairline,
                width: _isOpen ? 1.2 : 1,
              ),
            ),
            child: Row(
              children: [
                if (selected?.dotColor != null) ...[
                  Container(
                    width: 8.5,
                    height: 8.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected!.dotColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                ] else if (selected?.icon != null) ...[
                  Icon(
                    selected!.icon,
                    size: 17,
                    color: VesperColors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    selected?.label ?? widget.placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VesperText.sans(
                      size: 13.5,
                      weight: FontWeight.w500,
                      color: selected != null
                          ? VesperColors.textPrimary
                          : VesperColors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0.0,
                  duration: disableAnim
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: _isOpen
                        ? VesperColors.amberLight
                        : VesperColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VesperMenuOverlay<T> extends StatelessWidget {
  const _VesperMenuOverlay({
    required this.anchorRect,
    required this.animation,
    required this.minWidth,
    required this.maxWidth,
    required this.screenMargin,
    required this.preferFullAnchorWidth,
    required this.childBuilder,
    this.gap = 4,
  });

  final Rect anchorRect;
  final Animation<double> animation;
  final double minWidth;
  final double maxWidth;
  final double screenMargin;
  final bool preferFullAnchorWidth;
  final double gap;
  final Widget Function(ValueChanged<T> close) childBuilder;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;
    final topSafe = media.padding.top + 12;
    final bottomSafe = media.padding.bottom + media.viewInsets.bottom + 14;

    final availableScreenWidth =
        (screen.width - screenMargin * 2).clamp(160.0, screen.width);
    final resolvedMaxWidth =
        maxWidth.clamp(160.0, availableScreenWidth);
    final resolvedMinWidth =
        minWidth.clamp(160.0, resolvedMaxWidth);

    final spaceBelow = screen.height - bottomSafe - (anchorRect.bottom + gap);
    final spaceAbove = (anchorRect.top - gap) - topSafe;
    final openUpward = spaceBelow < 220 && spaceAbove > spaceBelow;
    final maxMenuHeight =
        (openUpward ? spaceAbove : spaceBelow).clamp(120.0, 380.0);

    final double left;
    final Alignment scaleAlignment;
    if (preferFullAnchorWidth) {
      left = anchorRect.left.clamp(
        screenMargin,
        (screen.width - screenMargin - resolvedMinWidth)
            .clamp(screenMargin, screen.width),
      );
      scaleAlignment = openUpward ? Alignment.bottomCenter : Alignment.topCenter;
    } else {
      final preferRightAlign = anchorRect.center.dx > screen.width * 0.45;
      if (preferRightAlign) {
        final desiredRight = anchorRect.right;
        left = (desiredRight - resolvedMinWidth).clamp(
          screenMargin,
          (screen.width - screenMargin - resolvedMinWidth)
              .clamp(screenMargin, screen.width),
        );
        scaleAlignment =
            openUpward ? Alignment.bottomRight : Alignment.topRight;
      } else {
        left = anchorRect.left.clamp(
          screenMargin,
          (screen.width - screenMargin - resolvedMinWidth)
              .clamp(screenMargin, screen.width),
        );
        scaleAlignment = openUpward ? Alignment.bottomLeft : Alignment.topLeft;
      }
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final scale = Tween<double>(
      begin: preferFullAnchorWidth ? 0.96 : 0.93,
      end: 1.0,
    ).animate(curved);

    final content = FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        alignment: scaleAlignment,
        scale: scale,
        child: Material(
          color: VesperColors.surfaceElevated,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(
              color: VesperColors.hairlineStrong,
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: VesperColors.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.44),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: resolvedMinWidth,
                maxWidth: resolvedMaxWidth,
                maxHeight: maxMenuHeight,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(6),
                child: childBuilder((value) => Navigator.of(context).pop(value)),
              ),
            ),
          ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => Navigator.of(context).pop(),
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: openUpward ? null : (anchorRect.bottom + gap).clamp(topSafe, screen.height - bottomSafe - 60),
            bottom: openUpward
                ? (screen.height - anchorRect.top + gap)
                    .clamp(bottomSafe, screen.height - topSafe - 60)
                : null,
            child: GestureDetector(
              onTap: () {},
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

class _VesperMenuRow extends StatelessWidget {
  const _VesperMenuRow({
    required this.icon,
    required this.label,
    required this.isDestructive,
    required this.isSelected,
    required this.onTap,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final bool isDestructive;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final fgColor = isDestructive
        ? VesperColors.terracotta
        : isSelected
            ? VesperColors.amberLight
            : VesperColors.textPrimary;
    final iconColor = isDestructive
        ? VesperColors.terracotta
        : isSelected
            ? VesperColors.amberLight
            : (accentColor ?? VesperColors.textSecondary);
    final pressBg =
        isDestructive ? VesperColors.terracottaSoft : VesperColors.amberSoft;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: isSelected ? VesperColors.amberSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          splashColor: pressBg,
          highlightColor: pressBg,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VesperText.sans(
                      size: 13.8,
                      weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: fgColor,
                    ),
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: VesperColors.amber,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VesperDropdownOptionRow<T> extends StatelessWidget {
  const _VesperDropdownOptionRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final VesperDropdownOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Semantics(
        button: true,
        selected: selected,
        label: option.label,
        child: Material(
          color: selected ? VesperColors.amberSoft : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: selected
                ? BorderSide(
                    color: VesperColors.amber.withValues(alpha: 0.28),
                    width: 1,
                  )
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            splashColor: VesperColors.amberSoft,
            highlightColor: VesperColors.amberSoft.withValues(alpha: 0.7),
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  if (option.dotColor != null) ...[
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: option.dotColor,
                        border: selected
                            ? Border.all(
                                color: VesperColors.oled.withValues(alpha: 0.5),
                                width: 1,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 11),
                  ] else if (option.icon != null) ...[
                    Icon(
                      option.icon,
                      size: 17,
                      color: selected
                          ? VesperColors.amberLight
                          : VesperColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VesperText.sans(
                            size: 13.8,
                            weight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected
                                ? VesperColors.amberLight
                                : VesperColors.textPrimary,
                          ),
                        ),
                        if (option.subtitle != null)
                          Text(
                            option.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VesperText.sans(
                              size: 11.5,
                              color: VesperColors.textTertiary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: VesperColors.amber,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
