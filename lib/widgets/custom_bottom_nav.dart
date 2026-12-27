import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
        14,
        0,
        14,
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
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: VesperColors.surfaceElevated.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: VesperColors.hairlineStrong.withValues(alpha: 0.8),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      _NavItem(
                        icon: Icons.wb_sunny_outlined,
                        activeIcon: Icons.wb_sunny_rounded,
                        label: 'Today',
                        flex: 10,
                        selected: currentIndex == 0,
                        onTap: () => onSelectTab(0),
                      ),
                      _NavItem(
                        icon: Icons.calendar_month_outlined,
                        activeIcon: Icons.calendar_month_rounded,
                        label: 'Plan',
                        flex: 9,
                        selected: currentIndex == 1,
                        onTap: () => onSelectTab(1),
                      ),
                      _NavItem(
                        icon: Icons.local_fire_department_outlined,
                        activeIcon: Icons.local_fire_department_rounded,
                        label: 'Habits',
                        flex: 10,
                        selected: currentIndex == 2,
                        onTap: () => onSelectTab(2),
                      ),
                      _NavItem(
                        icon: Icons.checklist_outlined,
                        activeIcon: Icons.checklist_rounded,
                        label: 'Checklists',
                        flex: 14,
                        selected: currentIndex == 3,
                        onTap: () => onSelectTab(3),
                      ),
                      _NavItem(
                        icon: Icons.timelapse_outlined,
                        activeIcon: Icons.timelapse_rounded,
                        label: 'Focus',
                        flex: 10,
                        selected: currentIndex == 4,
                        onTap: () => onSelectTab(4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              onQuickAdd();
            },
            child: Container(
              width: 56,
              height: 56,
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
                size: 27,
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
    this.flex = 10,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? VesperColors.amberSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  selected ? activeIcon : icon,
                  size: 19,
                  color: selected
                      ? VesperColors.amberLight
                      : VesperColors.textTertiary,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: VesperText.sans(
                    size: 10.0,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? VesperColors.textPrimary
                        : VesperColors.textTertiary,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
