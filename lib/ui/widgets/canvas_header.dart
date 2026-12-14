import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Native Flutter canvas header displaying net balance and proportional ledger bar.
class CanvasHeader extends StatelessWidget {
  final ThemeSlots theme;
  final String username;
  final double netBalance;
  final double totalIncome;
  final double totalExpense;
  final bool syncing;
  final VoidCallback onSwitchUser;

  const CanvasHeader({
    super.key,
    required this.theme,
    required this.username,
    required this.netBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.syncing,
    required this.onSwitchUser,
  });

  @override
  Widget build(BuildContext context) {
    final totalVolume = totalIncome + totalExpense;
    final incomeRatio = totalVolume > 0 ? (totalIncome / totalVolume) : 0.5;

    return Container(
      decoration: BoxDecoration(
        color: theme.surfacePrimary,
        border: Border(
          bottom: BorderSide(color: theme.borderHairline, width: 1),
        ),
      ),
      child: CustomPaint(
        painter: _MonotonicGridPainter(
          strokeColor: theme.canvasStroke,
          positiveColor: theme.indicatorPositive,
          negativeColor: theme.indicatorNegative,
          incomeRatio: incomeRatio,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    username.toUpperCase(),
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.8,
                    ),
                  ),
                  GestureDetector(
                    onTap: onSwitchUser,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.pillFill,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: theme.borderHairline),
                      ),
                      child: Text(
                        syncing ? 'SYNCING' : 'SWITCH',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'NET BALANCE',
                style: TextStyle(
                  color: theme.textMuted,
                  fontSize: 10,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                netBalance.toStringAsFixed(2),
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 34,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    'IN  ${totalIncome.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: theme.indicatorPositive,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Text(
                    'OUT  ${totalExpense.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: theme.indicatorNegative,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonotonicGridPainter extends CustomPainter {
  final Color strokeColor;
  final Color positiveColor;
  final Color negativeColor;
  final double incomeRatio;

  const _MonotonicGridPainter({
    required this.strokeColor,
    required this.positiveColor,
    required this.negativeColor,
    required this.incomeRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = strokeColor
      ..strokeWidth = 1.0;

    // Subtle geometric crosshair lines
    const step = 32.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // Bottom proportional monochrome ratio bar (3px height)
    final barY = size.height - 3.0;
    final splitX = size.width * incomeRatio.clamp(0.0, 1.0);

    final posPaint = Paint()..color = positiveColor;
    final negPaint = Paint()..color = negativeColor;

    canvas.drawRect(Rect.fromLTWH(0, barY, splitX, 3.0), posPaint);
    canvas.drawRect(
      Rect.fromLTWH(splitX, barY, size.width - splitX, 3.0),
      negPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MonotonicGridPainter oldDelegate) {
    return oldDelegate.incomeRatio != incomeRatio ||
        oldDelegate.strokeColor != strokeColor;
  }
}
