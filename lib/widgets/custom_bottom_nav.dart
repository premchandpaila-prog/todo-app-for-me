import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/vesper_motion.dart';
import '../theme/vesper_theme.dart';

class CustomBottomNav extends StatelessWidget {
  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
    required this.onQuickAdd,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        bottomPadding > 0 ? bottomPadding : 14,
      ),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  height: 62,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceElevated.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: VesperColors.hairlineStrong.withValues(alpha: 0.8),
                      width: 1,
                    ),
                  ),
                  child: VesperSpringNavIndicator(
                    index: currentIndex,
                    count: 5,
                    color: VesperColors.amberSoft,
                    borderRadius: 14,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _NavItem(
                          icon: Icons.wb_sunny_outlined,
                          activeIcon: Icons.wb_sunny_rounded,
                          label: 'Today',
                          selected: currentIndex == 0,
                          onTap: () => onSelectTab(0),
                        ),
                        _NavItem(
                          icon: Icons.calendar_month_outlined,
                          activeIcon: Icons.calendar_month_rounded,
                          label: 'Plan',
                          selected: currentIndex == 1,
                          onTap: () => onSelectTab(1),
                        ),
                        _NavItem(
                          icon: Icons.local_fire_department_outlined,
                          activeIcon: Icons.local_fire_department_rounded,
                          label: 'Habits',
                          selected: currentIndex == 2,
                          onTap: () => onSelectTab(2),
                        ),
                        _NavItem(
                          icon: Icons.grid_view_outlined,
                          activeIcon: Icons.grid_view_rounded,
                          label: 'Lists',
                          selected: currentIndex == 3,
                          onTap: () => onSelectTab(3),
                        ),
                        _NavItem(
                          icon: Icons.timelapse_outlined,
                          activeIcon: Icons.timelapse_rounded,
                          label: 'Focus',
                          selected: currentIndex == 4,
                          onTap: () => onSelectTab(4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          VesperPressable(
            scaleDown: 0.90,
            onTap: () {
              HapticFeedback.mediumImpact();
              onQuickAdd();
            },
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: VesperColors.amber,
                boxShadow: [
                  BoxShadow(
                    color: VesperColors.amber.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.add_rounded,
                color: VesperColors.oled,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dur = VesperMotion.duration(context, VesperMotion.fast);
    return Expanded(
      child: VesperPressable(
        scaleDown: 0.92,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 27,
              child: Center(
                child: AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: dur,
                  curve: VesperMotion.standard,
                  child: Icon(
                    selected ? activeIcon : icon,
                    size: 19,
                    color: selected
                        ? VesperColors.amberLight
                        : VesperColors.textTertiary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VesperText.sans(
                size: 9.8,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected
                    ? VesperColors.textPrimary
                    : VesperColors.textTertiary,
                letterSpacing: 0.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
