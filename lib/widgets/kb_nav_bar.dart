import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

// One tab of the bottom bar.
class KbNavItem {
  final IconData icon; // outline icon
  final IconData activeIcon; // filled icon for the selected tab
  final String label;
  const KbNavItem(this.icon, this.activeIcon, this.label);
}

// Floating bottom bar (OLX style, glassmorphism): a see-through frosted pill with the tabs
// (the page scrolls behind it, blurred), and a round glass button with a coloured ring for the main action.
// The home screens use Scaffold(extendBody: true) so the content really goes behind the bar.
class KbNavBar extends StatelessWidget {
  final List<KbNavItem> items;
  final int index; // selected tab, -1 = none
  final ValueChanged<int> onTap;
  final String actionLabel;
  final VoidCallback onAction;
  final bool actionSelected;

  const KbNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    required this.actionLabel,
    required this.onAction,
    this.actionSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // the bar grows a little on big phones and stays the same on small ones
    final height = width >= 400 ? 68.0 : 62.0;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      // heightFactor 1: the bar is only as tall as its content (Center would fill the screen)
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Row(
              children: [
                Expanded(child: _pill(height)),
                const SizedBox(width: 10),
                _ActionRing(label: actionLabel, size: height + 4, selected: actionSelected, onTap: onAction),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(double height) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          height: height,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height),
            // frosted glass: dark tint that lets the page show through, with a light rim
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0xFF22342A).withValues(alpha: 0.74), const Color(0xFF0B1A12).withValues(alpha: 0.82)],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Row(children: [for (int i = 0; i < items.length; i++) Expanded(child: _tab(i, height - 10))]),
        ),
      ),
    );
  }

  Widget _tab(int i, double h) {
    final item = items[i];
    final selected = i == index;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(i);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          height: h,
          decoration: BoxDecoration(
            color: selected ? Colors.black.withValues(alpha: 0.38) : Colors.transparent,
            borderRadius: BorderRadius.circular(h),
            border: selected ? Border.all(color: Colors.white.withValues(alpha: 0.12)) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                duration: const Duration(milliseconds: 260),
                scale: selected ? 1.08 : 1,
                child: Icon(selected ? item.activeIcon : item.icon, size: 23, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.1,
                      color: Colors.white,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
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

// The round main-action button with the green/mint/yellow ring.
class _ActionRing extends StatelessWidget {
  final String label;
  final double size;
  final bool selected;
  final VoidCallback onTap;
  const _ActionRing({required this.label, required this.size, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: AnimatedScale(
          duration: const Duration(milliseconds: 200),
          scale: selected ? 1.06 : 1,
          child: Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                startAngle: 0,
                endAngle: 6.2832,
                colors: [
                  AppColors.lime,
                  AppColors.limeDark,
                  Color(0xFF4E9A2A),
                  Color(0xFF2F6B1F),
                  AppColors.accent,
                  AppColors.lime,
                ],
                stops: [0.0, 0.25, 0.5, 0.62, 0.82, 1.0],
              ),
            ),
            // solid dark centre (no glass), so the main action stands out
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0xFF0B1A12) : const Color(0xFF10231A),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
