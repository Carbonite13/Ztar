import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ztar/core/config/app_config.dart';
import 'package:ztar/core/theme/theme_slots.dart';

/// Transparent header displaying net balance, proportional ledger bar,
/// manual sync trigger, and account settings icon.
class CanvasHeader extends StatelessWidget {
  final ThemeSlots theme;
  final String username;
  final double netBalance;
  final double totalIncome;
  final double totalExpense;
  final bool syncing;
  final bool hasPendingSync;
  final VoidCallback onManualSync;
  final VoidCallback onSwitchUser;
  final String settingsIconPath;

  const CanvasHeader({
    super.key,
    required this.theme,
    required this.username,
    required this.netBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.syncing,
    required this.hasPendingSync,
    required this.onManualSync,
    required this.onSwitchUser,
    this.settingsIconPath = AppConfig.settingsIconPath,
  });

  @override
  Widget build(BuildContext context) {
    final totalVolume = totalIncome + totalExpense;
    final incomeRatio = totalVolume > 0 ? (totalIncome / totalVolume) : 0.5;
    final iconColor = syncing ? theme.textPrimary : theme.textSecondary;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.borderHairline, width: 1),
        ),
      ),
      child: CustomPaint(
        painter: _ProportionalRatioPainter(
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
                  Row(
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
                      if (syncing) ...[
                        const SizedBox(width: 10),
                        Text(
                          'SYNCING',
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ] else if (hasPendingSync) ...[
                        const SizedBox(width: 10),
                        Text(
                          'UNSYNCED',
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: onManualSync,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                Icons.sync,
                                size: 18,
                                color: hasPendingSync
                                    ? theme.textPrimary
                                    : iconColor,
                              ),
                              if (hasPendingSync && !syncing)
                                Positioned(
                                  right: -1,
                                  top: -1,
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: theme.textPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onSwitchUser,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: SvgPicture.asset(
                            settingsIconPath,
                            width: 18,
                            height: 18,
                            colorFilter: ColorFilter.mode(
                              iconColor,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _ProportionalRatioPainter extends CustomPainter {
  final Color positiveColor;
  final Color negativeColor;
  final double incomeRatio;

  const _ProportionalRatioPainter({
    required this.positiveColor,
    required this.negativeColor,
    required this.incomeRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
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
  bool shouldRepaint(covariant _ProportionalRatioPainter oldDelegate) {
    return oldDelegate.incomeRatio != incomeRatio;
  }
}
