import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../core/widgets/botanical_card.dart';
import '../../../core/widgets/telemetry_status_badge.dart';
import '../garden_presenter.dart';

/// First-launch Empty Garden view matching mockup `01_empty_garden.png`.
class EmptyGardenView extends StatelessWidget {
  const EmptyGardenView({
    required this.displayName,
    required this.onAddFirstPlant,
    required this.onSimulateDemo,
    super.key,
    this.isSimulating = false,
  });

  final String displayName;
  final VoidCallback onAddFirstPlant;
  final VoidCallback onSimulateDemo;
  final bool isSimulating;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;
    final greetingName =
        (displayName.trim().isNotEmpty && displayName.trim() != 'Gardener')
        ? displayName.trim()
        : 'Botanist';

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        BotanicalTokens.screenPadding,
        BotanicalTokens.spaceMd,
        BotanicalTokens.screenPadding,
        BotanicalTokens.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.wb_sunny_outlined,
                          size: 14,
                          color: BotanicalColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          serenadeEyebrowForHour(hour),
                          style: textTheme.labelSmall?.copyWith(
                            color: BotanicalColors.primary,
                            letterSpacing: 1.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Welcome, $greetingName',
                      style: textTheme.headlineLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const TelemetryStatusBadge(
                label: 'Wi-Fi Ready',
                tone: TelemetryBadgeTone.online,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: BotanicalTokens.spaceLg),
          BotanicalCard(
            elevated: true,
            padding: const EdgeInsets.all(BotanicalTokens.cardPaddingLarge),
            child: Column(
              children: [
                SizedBox(
                  height: 196,
                  width: double.infinity,
                  child: ClipRRect(
                    borderRadius: BotanicalTokens.borderRadiusXl,
                    child: CustomPaint(painter: _EmptyPotIllustrationPainter()),
                  ),
                ),
                const SizedBox(height: BotanicalTokens.spaceLg),
                Text(
                  'Your garden is empty',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: BotanicalTokens.spaceSm),
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: textTheme.bodyMedium,
                    children: const [
                      TextSpan(text: 'Connect your first '),
                      TextSpan(
                        text: 'SOILSENS-V5W',
                        style: TextStyle(
                          color: BotanicalColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text: ' sensor to bring your virtual garden to life.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BotanicalTokens.spaceLg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('empty_garden_add_plant_button'),
                    onPressed: onAddFirstPlant,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Your First Plant'),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.bolt_outlined,
                      size: 16,
                      color: BotanicalColors.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Takes less than 2 minutes to pair',
                      style: textTheme.bodySmall?.copyWith(
                        color: BotanicalColors.secondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          BotanicalCard(
            backgroundColor: BotanicalColors.surfaceContainerLow,
            borderColor: BotanicalColors.surfaceContainerHigh,
            padding: const EdgeInsets.all(BotanicalTokens.spaceMd),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: BotanicalColors.secondaryContainer,
                    borderRadius: BotanicalTokens.borderRadiusMd,
                  ),
                  child: const Icon(
                    Icons.sensors_rounded,
                    color: BotanicalColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No hardware yet?', style: textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        'Try interactive demo pot',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  key: const Key('empty_garden_simulate_button'),
                  onPressed: isSimulating ? null : onSimulateDemo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BotanicalColors.surfaceContainerLowest,
                    foregroundColor: BotanicalColors.primary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BotanicalTokens.borderRadiusMd,
                      side: BorderSide(color: BotanicalColors.botanicalBorder),
                    ),
                  ),
                  child: isSimulating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: BotanicalColors.primary,
                          ),
                        )
                      : const Text('Simulate'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom sunlit windowsill & terracotta pot illustration matching
/// `01_empty_garden.png`.
class _EmptyPotIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Soft mint-cream backdrop
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF3FAF5), Color(0xFFE7F6EC)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Diagonal sunbeam ray
    final sunbeamPath = Path()
      ..moveTo(size.width * 0.28, 0)
      ..lineTo(size.width * 0.72, 0)
      ..lineTo(size.width * 0.90, size.height)
      ..lineTo(size.width * 0.44, size.height)
      ..close();
    final sunbeamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFFFF5CC).withValues(alpha: 0.75),
          const Color(0xFFFFF5CC).withValues(alpha: 0.12),
        ],
      ).createShader(rect);
    canvas.drawPath(sunbeamPath, sunbeamPaint);

    final cx = size.width * 0.5;
    final shelfY = size.height * 0.78;

    // Soft shadow under windowsill
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, shelfY + 6),
          width: size.width * 0.66,
          height: 10,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0x1614532D),
    );

    // Warm wooden windowsill shelf
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, shelfY),
          width: size.width * 0.66,
          height: 12,
        ),
        const Radius.circular(6),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFD9CFC1), Color(0xFFCBBBA8)],
        ).createShader(rect),
    );

    // Ground shadow under pot
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, shelfY - 4), width: 68, height: 12),
      Paint()..color = const Color(0x2214532D),
    );

    // Terracotta pot body
    final potTopY = shelfY - 68;
    final potBottomY = shelfY - 5;
    final potBody = Path()
      ..moveTo(cx - 27, potTopY + 10)
      ..lineTo(cx + 27, potTopY + 10)
      ..lineTo(cx + 20, potBottomY)
      ..lineTo(cx - 20, potBottomY)
      ..close();
    canvas.drawPath(
      potBody,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFE07A5F), Color(0xFFC85D43)],
        ).createShader(Rect.fromLTRB(cx - 28, potTopY, cx + 28, potBottomY)),
    );

    // Terracotta rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, potTopY + 6), width: 60, height: 13),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFFEA8A6E),
    );

    // Soil oval + tiny seed glow waiting to sprout
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, potTopY + 3), width: 48, height: 10),
      Paint()..color = const Color(0xFF5A3E36),
    );
    canvas.drawCircle(
      Offset(cx, potTopY + 3),
      4.5,
      Paint()..color = const Color(0xFFFFD56B),
    );

    // Floating warm botanical sparkles
    _drawSparkle(
      canvas,
      Offset(cx + 38, potTopY - 22),
      6,
      const Color(0xFFF5A623),
    );
    _drawSparkle(
      canvas,
      Offset(cx - 46, potTopY - 12),
      4.5,
      const Color(0xFF4CAF78),
    );
    canvas.drawCircle(
      Offset(cx + 52, potTopY + 14),
      3,
      Paint()..color = const Color(0xFFF7C948),
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
