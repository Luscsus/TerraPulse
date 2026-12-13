import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_tokens.dart';

/// Stylised `SOILSENS-V5W` board showing which buttons start pairing mode
/// (`HOLD [CAL]` + `PRESS [TRG]`) and the blinking configuration LED.
class SensorPairingIllustration extends StatelessWidget {
  const SensorPairingIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainerLow,
        borderRadius: BotanicalTokens.borderRadiusLg,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF2F6FED),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'BLUE LED BLINKING',
                  style: labelStyle?.copyWith(color: BotanicalColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: _ButtonCallout(
                    title: 'HOLD [CAL]',
                    caption: 'Keep holding > 2 s',
                    color: BotanicalColors.tertiaryContainer,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 10),
                _SensorBoard(labelStyle: labelStyle),
                const SizedBox(width: 10),
                Expanded(
                  child: _ButtonCallout(
                    title: 'PRESS [TRG]',
                    caption: 'Brief tap while holding CAL',
                    color: BotanicalColors.primaryContainer,
                    style: labelStyle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorBoard extends StatelessWidget {
  const _SensorBoard({required this.labelStyle});

  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 104,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: const BoxDecoration(
            color: BotanicalColors.primary,
            borderRadius: BotanicalTokens.borderRadiusMd,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _BoardButton(
                    label: 'CAL',
                    background: BotanicalColors.tertiaryFixed,
                    dot: BotanicalColors.tertiary,
                    style: labelStyle,
                  ),
                  _BoardButton(
                    label: 'TRG',
                    background: BotanicalColors.surfaceContainerHigh,
                    dot: BotanicalColors.mutedSlate,
                    style: labelStyle,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'SOILSENS-V5W',
                style: labelStyle?.copyWith(
                  color: BotanicalColors.onPrimary,
                  fontSize: 8,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 2; i++)
              Container(
                width: 8,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 9),
                decoration: const BoxDecoration(
                  color: BotanicalColors.alertAmber,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BoardButton extends StatelessWidget {
  const _BoardButton({
    required this.label,
    required this.background,
    required this.dot,
    required this.style,
  });

  final String label;
  final Color background;
  final Color dot;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BotanicalTokens.borderRadiusDefault,
      ),
      child: Column(
        children: [
          Text(label, style: style?.copyWith(fontSize: 9)),
          const SizedBox(height: 4),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }
}

class _ButtonCallout extends StatelessWidget {
  const _ButtonCallout({
    required this.title,
    required this.caption,
    required this.color,
    required this.style,
  });

  final String title;
  final String caption;
  final Color color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BotanicalTokens.borderRadiusDefault,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: style?.copyWith(color: BotanicalColors.onPrimary)),
          const SizedBox(height: 2),
          Text(
            caption,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: BotanicalColors.onPrimary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
