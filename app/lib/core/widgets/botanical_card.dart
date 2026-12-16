import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_motion.dart';
import '../theme/botanical_tokens.dart';
import 'botanical_pressable.dart';

/// Tonal surface card styled according to the "Botanical Precision" spec.
class BotanicalCard extends StatelessWidget {
  const BotanicalCard({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(BotanicalTokens.cardPadding),
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = BotanicalTokens.borderRadiusLg,
    this.elevated = false,
    this.onTap,
  });

  /// Mint-tinted nested container card (`#F1F8F4`).
  const BotanicalCard.mint({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(BotanicalTokens.spaceMd),
    this.borderRadius = BotanicalTokens.borderRadiusLg,
    this.onTap,
  }) : backgroundColor = BotanicalColors.mintWash,
       borderColor = BotanicalColors.botanicalBorder,
       elevated = false;

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final BorderRadius borderRadius;
  final bool elevated;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? BotanicalColors.surfaceContainerLowest;
    final border = borderColor ?? BotanicalColors.botanicalBorder;

    final content = Padding(padding: padding, child: child);

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: Border.all(color: border),
        boxShadow: elevated
            ? BotanicalTokens.floatingModalShadow
            : BotanicalTokens.baseCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                splashColor: BotanicalColors.mintHighlight,
                highlightColor: BotanicalColors.mintWash,
                child: content,
              )
            : content,
      ),
    );

    if (onTap == null) {
      return card;
    }

    return BotanicalPressable(
      pressedScale: BotanicalMotion.subtlePressedScale,
      child: card,
    );
  }
}
