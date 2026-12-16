import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_motion.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../data/local/cached_plant_state_box.dart';
import '../../../data/local/plant_profile_box.dart';
import '../../plants/plant_status_presenter.dart';
import '../garden_presenter.dart';

/// Interactive 3D / animated ambient virtual garden stage (`02_virtual_garden.png`).
///
/// Reflects real-time `plant_state`, low-moisture water drop indicators, and
/// ambient `illuminance` lighting, with 360° interactive orbital turntable
/// rotation (inertia + depth Z-sorting + haptic detents), subtle vertical 3D
/// tilt, and tap-to-inspect navigation.
class VirtualGardenStage extends StatefulWidget {
  const VirtualGardenStage({
    required this.plants,
    required this.statesById,
    required this.atmosphere,
    required this.onPlantTap,
    super.key,
    this.mistToken = 0,
  });

  final List<PlantProfile> plants;
  final Map<String, CachedPlantState> statesById;
  final GardenAtmosphere atmosphere;
  final ValueChanged<String> onPlantTap;

  /// Incrementing this counter triggers a gentle mist shimmer overlay.
  final int mistToken;

  /// Computes elliptical 3D orbital positions, depth values (`-1.0` back ..
  /// `+1.0` front), and perspective scales for [count] plants rotated by
  /// [rotationAngle] radians on a stage of dimensions [width] × [height].
  @visibleForTesting
  static List<GardenTurntableSlot> computeTurntableSlots({
    required int count,
    required double width,
    required double height,
    required double rotationAngle,
  }) {
    final cx = width * 0.5;
    final podiumCenterY = height * 0.78;

    if (count <= 0) {
      return const [];
    }
    if (count == 1) {
      return [
        GardenTurntableSlot(
          index: 0,
          centerX: cx,
          baseY: podiumCenterY + 4,
          scale: 1.06,
          depth: 1.0,
          opacity: 1.0,
        ),
      ];
    }

    final radiusX = width * (count == 2 ? 0.23 : 0.30);
    const radiusY = 23.0;
    final slots = <GardenTurntableSlot>[];

    for (var i = 0; i < count; i++) {
      // Shift by +pi/2 so index 0 starts front-center (sin = +1, cos = 0).
      final angle = rotationAngle + (2 * math.pi * i / count) + (math.pi / 2);
      final depth = math.sin(angle); // -1 (back) .. +1 (front)
      final depthNorm = (depth + 1.0) * 0.5; // 0 .. 1
      final scale = 0.72 + 0.34 * depthNorm;
      final opacity = 0.78 + 0.22 * depthNorm;

      slots.add(
        GardenTurntableSlot(
          index: i,
          centerX: cx + math.cos(angle) * radiusX,
          baseY: podiumCenterY + depth * radiusY,
          scale: scale,
          depth: depth,
          opacity: opacity,
        ),
      );
    }

    return slots;
  }

  /// Returns the index of the front-most plant (highest `depth`) among [slots].
  @visibleForTesting
  static int frontMostIndex(List<GardenTurntableSlot> slots) {
    if (slots.isEmpty) {
      return 0;
    }
    var best = slots.first;
    for (var i = 1; i < slots.length; i++) {
      if (slots[i].depth > best.depth) {
        best = slots[i];
      }
    }
    return best.index;
  }

  @override
  State<VirtualGardenStage> createState() => _VirtualGardenStageState();
}

/// Depth-aware 3D turntable slot for a potted plant on [VirtualGardenStage].
@visibleForTesting
class GardenTurntableSlot {
  const GardenTurntableSlot({
    required this.index,
    required this.centerX,
    required this.baseY,
    required this.scale,
    required this.depth,
    required this.opacity,
  });

  final int index;
  final double centerX;
  final double baseY;
  final double scale;

  /// Normalized depth along the podium ellipse (`-1.0` back .. `+1.0` front).
  final double depth;
  final double opacity;
}

class _VirtualGardenStageState extends State<VirtualGardenStage>
    with TickerProviderStateMixin {
  static const int _maxStagePlants = 8;

  late final AnimationController _ambientController;
  late final AnimationController _mistController;
  late final AnimationController _tiltXController;
  late final AnimationController _tiltYController;
  late final AnimationController _rotationController;
  late final AnimationController _moodController;

  late GardenLightingMood _fromMood;
  late GardenLightingMood _toMood;
  int _lastFrontPlantIndex = 0;

  @override
  void initState() {
    super.initState();
    _fromMood = widget.atmosphere.lightingMood;
    _toMood = widget.atmosphere.lightingMood;

    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
    _mistController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _tiltXController = AnimationController.unbounded(vsync: this, value: 0.0);
    _tiltYController = AnimationController.unbounded(vsync: this, value: 0.0);
    _rotationController = AnimationController.unbounded(vsync: this, value: 0.0)
      ..addListener(_checkFrontPlantDetent);
    _moodController = AnimationController(
      vsync: this,
      duration: BotanicalMotion.slow,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant VirtualGardenStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mistToken != oldWidget.mistToken) {
      BotanicalMotion.lightImpactHaptic();
      _mistController.forward(from: 0);
    }
    if (widget.atmosphere.lightingMood != _toMood) {
      _fromMood = _toMood;
      _toMood = widget.atmosphere.lightingMood;
      if (BotanicalMotion.reduceMotion(context)) {
        _moodController.value = 1.0;
      } else {
        _moodController.forward(from: 0);
      }
    }
    if (widget.plants.length != oldWidget.plants.length) {
      _lastFrontPlantIndex = 0;
    }
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _mistController.dispose();
    _tiltXController.dispose();
    _tiltYController.dispose();
    _rotationController.removeListener(_checkFrontPlantDetent);
    _rotationController.dispose();
    _moodController.dispose();
    super.dispose();
  }

  int get _visibleCount => math.min(widget.plants.length, _maxStagePlants);

  void _checkFrontPlantDetent() {
    final count = _visibleCount;
    if (count < 2) {
      return;
    }
    final slots = VirtualGardenStage.computeTurntableSlots(
      count: count,
      width: 320,
      height: 310,
      rotationAngle: _rotationController.value,
    );
    final frontIdx = VirtualGardenStage.frontMostIndex(slots);
    if (frontIdx != _lastFrontPlantIndex) {
      _lastFrontPlantIndex = frontIdx;
      BotanicalMotion.selectionHaptic();
    }
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    if (_tiltXController.isAnimating) {
      _tiltXController.stop();
    }
    if (_tiltYController.isAnimating) {
      _tiltYController.stop();
    }
    if (_rotationController.isAnimating) {
      _rotationController.stop();
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_tiltYController.isAnimating) {
      _tiltYController.stop();
    }
    if (_rotationController.isAnimating) {
      _rotationController.stop();
    }

    final dx = details.delta.dx;
    if (_visibleCount >= 2) {
      // Dragging right (dx > 0) moves the front-center plant right by
      // decreasing rotationAngle (centerX = cx - sin(rotation) * radiusX).
      _rotationController.value -= dx * 0.011;
      // Add subtle dynamic 3D bank while spinning that springs back on release.
      _tiltYController.value = (_tiltYController.value + dx * 0.0012)
          .clamp(-0.08, 0.08)
          .toDouble();
    } else {
      // Single-plant mode: gentle 3D inspection yaw + podium compass rotation.
      _rotationController.value -= dx * 0.011;
      _tiltYController.value = (_tiltYController.value + dx * 0.0045)
          .clamp(-0.24, 0.24)
          .toDouble();
    }
  }

  void _springBackTilt({double velocityX = 0.0, double velocityY = 0.0}) {
    if (BotanicalMotion.reduceMotion(context)) {
      _tiltXController.value = 0.0;
      _tiltYController.value = 0.0;
      return;
    }
    if (_tiltXController.value.abs() > 0.0005 || velocityX.abs() > 0.001) {
      _tiltXController.animateWith(
        SpringSimulation(
          BotanicalMotion.gentleSpring,
          _tiltXController.value,
          0.0,
          velocityX,
        ),
      );
    } else {
      _tiltXController.value = 0.0;
    }

    if (_tiltYController.value.abs() > 0.0005 || velocityY.abs() > 0.001) {
      _tiltYController.animateWith(
        SpringSimulation(
          BotanicalMotion.gentleSpring,
          _tiltYController.value,
          0.0,
          velocityY,
        ),
      );
    } else {
      _tiltYController.value = 0.0;
    }
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final primaryVelocity = details.primaryVelocity ?? 0.0;
    final vy = _visibleCount >= 2
        ? (primaryVelocity * 0.00018).clamp(-0.8, 0.8)
        : (primaryVelocity * 0.00055).clamp(-1.8, 1.8);
    _springBackTilt(velocityY: vy);

    if (!BotanicalMotion.reduceMotion(context)) {
      final angularVelocity = (-primaryVelocity * 0.0085).clamp(-14.0, 14.0);
      if (angularVelocity.abs() > 0.35) {
        _rotationController.animateWith(
          FrictionSimulation(0.24, _rotationController.value, angularVelocity),
        );
      }
    }
  }

  void _onHorizontalDragCancel() => _springBackTilt();

  @override
  Widget build(BuildContext context) {
    final visiblePlants = widget.plants
        .take(_maxStagePlants)
        .toList(growable: false);
    final overflowCount = math.max(0, widget.plants.length - _maxStagePlants);
    final mood = widget.atmosphere.lightingMood;
    final alertId = widget.atmosphere.firstAlertPlantId;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: BotanicalColors.surfaceContainerLow,
        borderRadius: BotanicalTokens.borderRadiusXl,
        border: Border.all(color: BotanicalColors.botanicalBorder),
        boxShadow: BotanicalTokens.floatingModalShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        child: Column(
          children: [
            GestureDetector(
              key: const Key('virtual_garden_3d_canvas'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _onHorizontalDragStart,
              onHorizontalDragUpdate: _onHorizontalDragUpdate,
              onHorizontalDragEnd: _onHorizontalDragEnd,
              onHorizontalDragCancel: _onHorizontalDragCancel,
              child: ClipRRect(
                borderRadius: BotanicalTokens.borderRadiusLg,
                child: SizedBox(
                  height: 310,
                  width: double.infinity,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _ambientController,
                      _mistController,
                      _tiltXController,
                      _tiltYController,
                      _rotationController,
                      _moodController,
                    ]),
                    builder: (context, child) {
                      final phase = _ambientController.value * 2 * math.pi;
                      final tiltX = _tiltXController.value;
                      final tiltY = _tiltYController.value;
                      final rotationAngle = _rotationController.value;
                      final moodT = BotanicalMotion.organic.transform(
                        _moodController.value,
                      );
                      final matrix = Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateX(tiltX)
                        ..rotateY(tiltY);

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(
                            painter: _GardenBackdropPainter(
                              fromMood: _fromMood,
                              toMood: _toMood,
                              moodT: moodT,
                              phase: phase,
                            ),
                          ),
                          Transform(
                            alignment: Alignment.center,
                            transform: matrix,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final w = constraints.maxWidth;
                                final h = constraints.maxHeight;
                                final slots =
                                    VirtualGardenStage.computeTurntableSlots(
                                      count: visiblePlants.length,
                                      width: w,
                                      height: h,
                                      rotationAngle: rotationAngle,
                                    );
                                // Painter's algorithm Z-sort: back -> front
                                final sortedSlots =
                                    List<GardenTurntableSlot>.of(slots)..sort(
                                      (a, b) => a.depth.compareTo(b.depth),
                                    );

                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: _GardenPodiumPainter(
                                          mood: mood,
                                          rotationAngle: rotationAngle,
                                        ),
                                      ),
                                    ),
                                    for (final slot in sortedSlots)
                                      _buildPlantNode(
                                        context,
                                        plant: visiblePlants[slot.index],
                                        slot: slot,
                                        phase: phase + slot.index * 1.15,
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                          if (_mistController.isAnimating)
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _MistOverlayPainter(
                                  progress: _mistController.value,
                                ),
                              ),
                            ),
                          Positioned(
                            top: 10,
                            left: 10,
                            child: _LightingMoodPill(
                              mood: mood,
                              avgLux: widget.atmosphere.averageIlluminanceLux,
                            ),
                          ),
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (visiblePlants.length >= 2)
                                  const _TurntableHintPill(
                                    key: Key('garden_turntable_hint'),
                                  ),
                                if (overflowCount > 0) ...[
                                  const SizedBox(width: 6),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: BotanicalColors
                                          .surfaceContainerLowest
                                          .withValues(alpha: 0.9),
                                      borderRadius:
                                          BotanicalTokens.borderRadiusPill,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        '+$overflowCount more',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: BotanicalColors.primary,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _GardenStatusBanner(
              atmosphere: widget.atmosphere,
              onTap: () {
                final targetId =
                    alertId ??
                    (visiblePlants.isNotEmpty
                        ? visiblePlants.first.plantEntityId
                        : null);
                if (targetId != null) {
                  widget.onPlantTap(targetId);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlantNode(
    BuildContext context, {
    required PlantProfile plant,
    required GardenTurntableSlot slot,
    required double phase,
  }) {
    final state = widget.statesById[plant.plantEntityId];
    final status = evaluatePlantStatus(plant, state);
    final isThirsty = status.severity == PlantCareSeverity.needsWater;
    final isAttention = status.severity == PlantCareSeverity.needsAttention;
    final isHealthy = status.severity == PlantCareSeverity.healthy;

    final sway = math.sin(phase) * (isThirsty ? 0.015 : 0.035);
    final bobY = math.sin(phase * 1.4) * 4.5;
    final nodeWidth = 108.0 * slot.scale;
    final nodeHeight = 166.0 * slot.scale;

    return Positioned(
      left: slot.centerX - nodeWidth / 2,
      top: slot.baseY - nodeHeight,
      width: nodeWidth,
      height: nodeHeight,
      child: Opacity(
        opacity: slot.opacity,
        child: GestureDetector(
          key: Key('garden_plant_${plant.plantEntityId}'),
          onTap: () => widget.onPlantTap(plant.plantEntityId),
          behavior: HitTestBehavior.opaque,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(
                bottom: 20,
                child: CustomPaint(
                  painter: _PottedPlant3DPainter(
                    speciesPid: plant.speciesPid,
                    avatarStyleId: plant.avatarStyleId,
                    sway: sway,
                    isThirsty: isThirsty,
                    isAttention: isAttention,
                    isHealthy: isHealthy,
                    glowStrength: 0.55 + 0.45 * math.sin(phase),
                  ),
                ),
              ),
              if (isThirsty || isAttention)
                Positioned(
                  top: 4 + bobY,
                  right: 2,
                  child: Container(
                    key: Key('garden_water_drop_${plant.plantEntityId}'),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: BotanicalColors.surfaceContainerLowest,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: BotanicalColors.alertAmber.withValues(
                          alpha: 0.45,
                        ),
                        width: 1.5,
                      ),
                      boxShadow: BotanicalTokens.baseCardShadow,
                    ),
                    child: Icon(
                      isThirsty
                          ? Icons.water_drop_rounded
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: BotanicalColors.alertAmber,
                    ),
                  ),
                ),
              Positioned(
                bottom: 0,
                child: Container(
                  constraints: BoxConstraints(maxWidth: nodeWidth + 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: BotanicalColors.surfaceContainerLowest.withValues(
                      alpha: 0.88,
                    ),
                    borderRadius: BotanicalTokens.borderRadiusPill,
                    border: Border.all(
                      color: isThirsty
                          ? BotanicalColors.alertAmber.withValues(alpha: 0.45)
                          : BotanicalColors.botanicalBorder,
                    ),
                  ),
                  child: Text(
                    _shortPlantName(plant.customName),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: BotanicalColors.onSurface,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _shortPlantName(String fullName) {
    final words = fullName.trim().split(RegExp(r'\s+'));
    if (words.length <= 2) {
      return fullName;
    }
    return words.last;
  }
}

class _TurntableHintPill extends StatelessWidget {
  const _TurntableHintPill({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BotanicalColors.surfaceContainerLowest.withValues(alpha: 0.86),
        borderRadius: BotanicalTokens.borderRadiusPill,
        border: Border.all(color: BotanicalColors.botanicalBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.threesixty_rounded,
              size: 13,
              color: BotanicalColors.primary,
            ),
            const SizedBox(width: 4),
            Text(
              '360°',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: BotanicalColors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LightingMoodPill extends StatelessWidget {
  const _LightingMoodPill({required this.mood, required this.avgLux});

  final GardenLightingMood mood;
  final double? avgLux;

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor) = switch (mood) {
      GardenLightingMood.brightSun => (
        Icons.wb_sunny_rounded,
        BotanicalColors.alertAmber,
      ),
      GardenLightingMood.softDaylight => (
        Icons.wb_cloudy_outlined,
        BotanicalColors.primary,
      ),
      GardenLightingMood.eveningCalm => (
        Icons.nights_stay_outlined,
        BotanicalColors.inverseSurface,
      ),
    };

    final luxSuffix = avgLux != null ? ' • ${avgLux!.round()} lx' : '';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: BotanicalColors.surfaceContainerLowest.withValues(alpha: 0.86),
        borderRadius: BotanicalTokens.borderRadiusPill,
        border: Border.all(color: BotanicalColors.botanicalBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: iconColor),
            const SizedBox(width: 5),
            Text(
              '${mood.label}$luxSuffix',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: BotanicalColors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GardenStatusBanner extends StatelessWidget {
  const _GardenStatusBanner({required this.atmosphere, required this.onTap});

  final GardenAtmosphere atmosphere;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final needsWater = atmosphere.needsWaterCount;
    final needsAnyCare = atmosphere.needsAnyCareCount;

    final hasAlert = needsAnyCare > 0;
    final message = needsWater > 0
        ? (needsWater == 1
              ? '1 plant needs water'
              : '$needsWater plants need water')
        : needsAnyCare > 0
        ? '$needsAnyCare plant(s) need attention'
        : atmosphere.totalPlantCount == 1
        ? 'Your plant is thriving'
        : 'All ${atmosphere.totalPlantCount} plants thriving';

    return Material(
      color: BotanicalColors.surfaceContainerLowest,
      borderRadius: BotanicalTokens.borderRadiusPill,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('garden_status_banner'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BotanicalTokens.borderRadiusPill,
            border: Border.all(color: BotanicalColors.botanicalBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: hasAlert
                      ? BotanicalColors.alertAmberSurface
                      : BotanicalColors.mintHighlight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasAlert ? Icons.water_drop_outlined : Icons.eco_outlined,
                  size: 14,
                  color: hasAlert
                      ? BotanicalColors.tertiary
                      : BotanicalColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: message,
                        style: textTheme.labelMedium?.copyWith(
                          color: BotanicalColors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text: '  •  ',
                        style: textTheme.labelMedium?.copyWith(
                          color: BotanicalColors.outlineVariant,
                        ),
                      ),
                      TextSpan(
                        text: 'Tap plant to inspect',
                        style: textTheme.labelMedium?.copyWith(
                          color: BotanicalColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GardenBackdropPainter extends CustomPainter {
  const _GardenBackdropPainter({
    required this.fromMood,
    required this.toMood,
    required this.moodT,
    required this.phase,
  });

  final GardenLightingMood fromMood;
  final GardenLightingMood toMood;
  final double moodT;
  final double phase;

  static (Color top, Color bottom, Color ray, double rayAlpha, Color mote)
  _paletteFor(GardenLightingMood mood) {
    return switch (mood) {
      GardenLightingMood.brightSun => (
        const Color(0xFFF3FBF4),
        const Color(0xFFE4F5E8),
        const Color(0xFFFFF6CC),
        0.72,
        const Color(0xFFF5B942),
      ),
      GardenLightingMood.softDaylight => (
        const Color(0xFFEFF8F2),
        const Color(0xFFDFEFE5),
        const Color(0xFFFFF6CC),
        0.45,
        const Color(0xFFF5B942),
      ),
      GardenLightingMood.eveningCalm => (
        const Color(0xFFE3ECF7),
        const Color(0xFFD6E4F0),
        const Color(0xFFDCEBFF),
        0.28,
        const Color(0xFF81D9A2),
      ),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final from = _paletteFor(fromMood);
    final to = _paletteFor(toMood);

    final topColor = Color.lerp(from.$1, to.$1, moodT)!;
    final bottomColor = Color.lerp(from.$2, to.$2, moodT)!;
    final rayColor = Color.lerp(from.$3, to.$3, moodT)!;
    final rayAlpha = from.$4 + (to.$4 - from.$4) * moodT;
    final moteColor = Color.lerp(from.$5, to.$5, moodT)!;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ).createShader(rect),
    );

    final rayPath = Path()
      ..moveTo(size.width * 0.18, 0)
      ..lineTo(size.width * 0.56, 0)
      ..lineTo(size.width * 0.86, size.height)
      ..lineTo(size.width * 0.36, size.height)
      ..close();

    canvas.drawPath(
      rayPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            rayColor.withValues(alpha: rayAlpha),
            rayColor.withValues(alpha: 0.04),
          ],
        ).createShader(rect),
    );

    // Subtle floating ambient dust / pollen motes
    final motePaint = Paint()..color = moteColor.withValues(alpha: 0.55);

    for (var i = 0; i < 6; i++) {
      final x = size.width * (0.14 + i * 0.14);
      final y =
          size.height * (0.20 + (i % 3) * 0.14) +
          math.sin(phase + i * 1.1) * 6.0;
      canvas.drawCircle(Offset(x, y), i.isEven ? 2.8 : 2.0, motePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GardenBackdropPainter oldDelegate) =>
      oldDelegate.fromMood != fromMood ||
      oldDelegate.toMood != toMood ||
      oldDelegate.moodT != moodT ||
      oldDelegate.phase != phase;
}

class _GardenPodiumPainter extends CustomPainter {
  const _GardenPodiumPainter({required this.mood, required this.rotationAngle});

  final GardenLightingMood mood;
  final double rotationAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final podiumY = size.height * 0.79;

    // Ground ambient shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, podiumY + 18),
        width: size.width * 0.84,
        height: 62,
      ),
      Paint()..color = const Color(0x1814532D),
    );

    // Outer 3D podium base lip
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, podiumY + 9),
        width: size.width * 0.82,
        height: 58,
      ),
      Paint()..color = const Color(0xFFE1EAE4),
    );

    // Top podium surface
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, podiumY),
        width: size.width * 0.82,
        height: 56,
      ),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFF2F7F4)],
            ).createShader(
              Rect.fromCenter(
                center: Offset(cx, podiumY),
                width: size.width * 0.82,
                height: 56,
              ),
            ),
    );

    // Subtle concentric decorative groove ring
    final ringRx = size.width * 0.31;
    const ringRy = 19.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, podiumY),
        width: ringRx * 2,
        height: ringRy * 2,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFE2ECE6),
    );

    // Rotating radial turntable compass ticks on the podium surface
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    const tickCount = 12;
    for (var i = 0; i < tickCount; i++) {
      final angle = rotationAngle + (2 * math.pi * i / tickCount);
      final isMajor = i % 3 == 0;
      final innerFactor = isMajor ? 0.88 : 0.94;
      final outerFactor = 1.12;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final depthAlpha = isMajor ? 0.55 : 0.28;
      tickPaint.color = BotanicalColors.primary.withValues(
        alpha: depthAlpha * (0.55 + 0.45 * ((sinA + 1) * 0.5)),
      );
      canvas.drawLine(
        Offset(
          cx + cosA * ringRx * innerFactor,
          podiumY + sinA * ringRy * innerFactor,
        ),
        Offset(
          cx + cosA * ringRx * outerFactor,
          podiumY + sinA * ringRy * outerFactor,
        ),
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GardenPodiumPainter oldDelegate) =>
      oldDelegate.mood != mood || oldDelegate.rotationAngle != rotationAngle;
}

class _PottedPlant3DPainter extends CustomPainter {
  const _PottedPlant3DPainter({
    required this.speciesPid,
    required this.avatarStyleId,
    required this.sway,
    required this.isThirsty,
    required this.isAttention,
    required this.isHealthy,
    required this.glowStrength,
  });

  final String speciesPid;
  final int avatarStyleId;
  final double sway;
  final bool isThirsty;
  final bool isAttention;
  final bool isHealthy;
  final double glowStrength;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final bottomY = size.height * 0.94;
    final potHeight = size.height * 0.30;
    final potTopY = bottomY - potHeight;

    // Contact shadow under pot
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, bottomY),
        width: size.width * 0.56,
        height: 11,
      ),
      Paint()..color = const Color(0x2614532D),
    );

    // Pick pot palette by avatar style
    final (potLight, potDark) = switch (avatarStyleId % 3) {
      0 => (const Color(0xFFE38265), const Color(0xFFC45C40)), // terracotta
      1 => (const Color(0xFFFAFBF9), const Color(0xFFDCE3DF)), // ceramic white
      _ => (const Color(0xFFD7CFC5), const Color(0xFFB8AEA1)), // stone beige
    };

    // Foliage colors react to plant_state / moisture
    final leafPrimary = isThirsty
        ? const Color(0xFF7B8E4E)
        : isAttention
        ? const Color(0xFF5D8A56)
        : const Color(0xFF0E6B40);
    final leafSecondary = isThirsty
        ? const Color(0xFF9BAA6B)
        : isAttention
        ? const Color(0xFF76A56E)
        : const Color(0xFF28965A);

    // Draw foliage anchored to soil center with subtle breathing sway
    canvas.save();
    canvas.translate(cx, potTopY + 4);
    canvas.rotate(sway);

    final droop = isThirsty ? 0.16 : 0.0;
    final lowerSpecies = speciesPid.toLowerCase();

    if (lowerSpecies.contains('monstera') || avatarStyleId % 3 == 0) {
      _drawMonsteraFoliage(
        canvas,
        size,
        leafPrimary,
        leafSecondary,
        droop: droop,
      );
    } else if (lowerSpecies.contains('ficus') || avatarStyleId % 3 == 2) {
      _drawFicusFoliage(canvas, size, leafPrimary, leafSecondary, droop: droop);
    } else {
      _drawTrailingFoliage(
        canvas,
        size,
        leafPrimary,
        leafSecondary,
        droop: droop,
      );
    }

    // Healthy vitality orb floating above the crown
    if (isHealthy) {
      final orbCenter = Offset(0, -size.height * 0.55);
      canvas.drawCircle(
        orbCenter,
        7.5 + glowStrength * 2.5,
        Paint()..color = const Color(0xFF81D9A2).withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        orbCenter,
        4.2,
        Paint()..color = BotanicalColors.primaryContainer,
      );
    }

    canvas.restore();

    // Draw 3D pot over stems
    final halfTop = size.width * 0.25;
    final halfBot = size.width * 0.18;
    final potPath = Path()
      ..moveTo(cx - halfTop, potTopY + 7)
      ..lineTo(cx + halfTop, potTopY + 7)
      ..lineTo(cx + halfBot, bottomY - 2)
      ..lineTo(cx - halfBot, bottomY - 2)
      ..close();

    canvas.drawPath(
      potPath,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [potLight, potDark],
            ).createShader(
              Rect.fromLTRB(cx - halfTop, potTopY, cx + halfTop, bottomY),
            ),
    );

    // Pot rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, potTopY + 4),
          width: halfTop * 2.15,
          height: 10,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = potLight,
    );

    // Tiny green sensor pin sticking into soil
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + halfTop * 0.35, potTopY - 6, 6, 10),
        const Radius.circular(3),
      ),
      Paint()..color = BotanicalColors.primary,
    );
  }

  void _drawMonsteraFoliage(
    Canvas canvas,
    Size size,
    Color primary,
    Color secondary, {
    required double droop,
  }) {
    final h = size.height * 0.48;
    _drawLeaf(
      canvas,
      angle: -0.58 - droop,
      length: h * 0.85,
      width: 24,
      color: secondary,
    );
    _drawLeaf(
      canvas,
      angle: 0.56 + droop,
      length: h * 0.82,
      width: 24,
      color: secondary,
    );
    _drawLeaf(
      canvas,
      angle: -0.18 - droop * 0.4,
      length: h * 0.96,
      width: 28,
      color: primary,
    );
    _drawLeaf(
      canvas,
      angle: 0.16 + droop * 0.4,
      length: h * 1.04,
      width: 30,
      color: primary,
    );
  }

  void _drawFicusFoliage(
    Canvas canvas,
    Size size,
    Color primary,
    Color secondary, {
    required double droop,
  }) {
    final h = size.height * 0.46;
    // Woody stem
    canvas.drawLine(
      Offset.zero,
      Offset(0, -h * 0.72),
      Paint()
        ..color = const Color(0xFF6B4F3B)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    _drawLeaf(
      canvas,
      angle: -0.72 - droop,
      length: h * 0.70,
      width: 26,
      color: secondary,
    );
    _drawLeaf(
      canvas,
      angle: 0.72 + droop,
      length: h * 0.70,
      width: 26,
      color: secondary,
    );
    _drawLeaf(canvas, angle: 0.0, length: h * 0.94, width: 28, color: primary);
  }

  void _drawTrailingFoliage(
    Canvas canvas,
    Size size,
    Color primary,
    Color secondary, {
    required double droop,
  }) {
    final h = size.height * 0.44;
    _drawLeaf(
      canvas,
      angle: -0.82 - droop,
      length: h * 0.74,
      width: 18,
      color: secondary,
    );
    _drawLeaf(
      canvas,
      angle: -0.34 - droop * 0.5,
      length: h * 0.92,
      width: 20,
      color: primary,
    );
    _drawLeaf(
      canvas,
      angle: 0.30 + droop * 0.5,
      length: h * 0.90,
      width: 20,
      color: primary,
    );
    _drawLeaf(
      canvas,
      angle: 0.80 + droop,
      length: h * 0.72,
      width: 18,
      color: secondary,
    );
  }

  void _drawLeaf(
    Canvas canvas, {
    required double angle,
    required double length,
    required double width,
    required Color color,
  }) {
    canvas.save();
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-width * 0.65, -length * 0.55, 0, -length)
      ..quadraticBezierTo(width * 0.65, -length * 0.55, 0, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    // Subtle central vein
    canvas.drawLine(
      Offset(0, -4),
      Offset(0, -length * 0.82),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 1.2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PottedPlant3DPainter oldDelegate) =>
      oldDelegate.sway != sway ||
      oldDelegate.isThirsty != isThirsty ||
      oldDelegate.isHealthy != isHealthy ||
      oldDelegate.glowStrength != glowStrength;
}

class _MistOverlayPainter extends CustomPainter {
  const _MistOverlayPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final envelope = math.sin(progress * math.pi);
    final rect = Offset.zero & size;

    // Soft billowing cool-mint mist veil rising across the stage
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFD8F6E3).withValues(alpha: envelope * 0.32),
            const Color(0xFFFFFFFF).withValues(alpha: envelope * 0.16),
            const Color(0xFFFFFFFF).withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    // Fine drifting mist micro-droplets with radial fade and subtle glint
    for (var i = 0; i < 24; i++) {
      final seedX = ((i * 41 + 13) % 92 + 4) / 100.0;
      final driftX = math.sin(progress * math.pi * 1.5 + i * 0.9) * 10.0;
      final x = size.width * seedX + driftX;
      final baseY = size.height * (0.26 + (i % 5) * 0.13);
      final lift = (22.0 + (i % 3) * 14.0) * progress;
      final y = baseY - lift;
      final radius = 2.0 + (i % 4) * 1.35;
      final dropletAlpha = envelope * (i.isEven ? 0.58 : 0.42);

      canvas.drawCircle(
        Offset(x, y),
        radius * 1.7,
        Paint()
          ..color = const Color(0xFFB1F2BE)
              .withValues(alpha: dropletAlpha * 0.4),
      );
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = Colors.white.withValues(alpha: dropletAlpha * 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MistOverlayPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
