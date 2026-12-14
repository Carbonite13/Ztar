import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Monotonic pill button with smooth state transitions and zero elevation/gradients.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final ThemeSlots theme;
  final bool isPrimaryCta;
  final bool isActive;
  final IconData? icon;

  const PillButton({
    super.key,
    required this.label,
    required this.theme,
    this.onTap,
    this.isPrimaryCta = false,
    this.isActive = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final Color background = isPrimaryCta
        ? theme.ctaFill
        : (isActive ? theme.pillActiveFill : theme.pillFill);

    final Color foreground = isPrimaryCta
        ? theme.ctaText
        : (isActive ? theme.pillActiveText : theme.textPrimary);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isPrimaryCta || isActive ? background : theme.borderHairline,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
