import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/mqtt_constants.dart';
import '../../core/constants/sensor_constants.dart';
import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_motion.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/theme/botanical_typography.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../data/models/known_plant_species.dart';
import '../../data/models/plant_species.dart';
import '../plants/widgets/placement_zone_picker.dart';
import 'add_plant_wizard_controller.dart';
import 'widgets/sensor_pairing_illustration.dart';
import 'widgets/wizard_step_illustrations.dart';

/// 3-step guided sensor & plant onboarding wizard (`/add-plant`, Issue #15).
class AddPlantWizardScreen extends StatefulWidget {
  const AddPlantWizardScreen({
    super.key,
    this.controller,
    this.reconfigurePlantEntityId,
  });

  /// When set, only steps 1–2 run, to give this existing plant a new sensor
  /// or Wi-Fi network (Issue #28).
  final String? reconfigurePlantEntityId;

  /// Optional pre-built controller (widget tests). By default it is created
  /// from the [AppScope] dependencies.
  final AddPlantWizardController? controller;

  @override
  State<AddPlantWizardScreen> createState() => _AddPlantWizardScreenState();
}

class _AddPlantWizardScreenState extends State<AddPlantWizardScreen> {
  AddPlantWizardController? _controller;
  bool _ownsController = false;

  final _ssidController = TextEditingController();
  final _passwordController = TextEditingController();
  final _searchController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _searchDebounce;
  WizardStep? _lastStep;
  bool _passwordVisible = false;
  bool _saveSucceeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) {
      return;
    }
    if (widget.controller != null) {
      _controller = widget.controller;
    } else {
      final deps = AppScope.maybeOf(context);
      if (deps != null) {
        _controller = AddPlantWizardController(
          provisioningClient: deps.sensorProvisioningClient,
          plantRepository: deps.plantRepository,
          localUserId:
              deps.authRepository.currentProfile?.localUserId ?? 'usr_local',
          reconfigurePlantEntityId: widget.reconfigurePlantEntityId,
        );
        _ownsController = true;
      }
    }
    _lastStep = _controller?.step;
    _controller?.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!mounted) {
      return;
    }
    final step = _controller?.step;
    if (step != _lastStep) {
      _lastStep = step;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          unawaited(
            _scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            ),
          );
        }
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller?.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller?.dispose();
    }
    _ssidController.dispose();
    _passwordController.dispose();
    _searchController.dispose();
    _nicknameController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _controller?.updateSearchQuery(query);
    _searchDebounce?.cancel();
    if (query.trim().isEmpty) {
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(_controller?.searchSpecies(query));
    });
  }

  Future<void> _save() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    final plant = await controller.savePlant();
    if (plant == null || !mounted) {
      return;
    }
    BotanicalMotion.lightImpactHaptic();
    setState(() => _saveSucceeded = true);
    final beat = BotanicalMotion.duration(context, BotanicalMotion.micro);
    if (beat > Duration.zero) {
      await Future<void>.delayed(beat);
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: BotanicalColors.inversePrimary,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${plant.customName} was added to your garden.'),
            ),
          ],
        ),
      ),
    );
    context.go(AppRoutes.garden);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          controller?.isReconfiguringSensor ?? false
              ? 'Reconfigure Sensor'
              : 'Add Sensor',
        ),
      ),
      body: controller == null
          ? ListView(
              padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
              children: [
                const _WizardProgressHeader(step: WizardStep.hardwareSync),
                const SizedBox(height: BotanicalTokens.spaceLg),
                Text(
                  'Plant storage is not available.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
              ],
            )
          : ListView(
              controller: _scrollController,
              padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
              children: [
                _WizardProgressHeader(
                  step: controller.step,
                  stepCount: controller.stepCount,
                ),
                const SizedBox(height: BotanicalTokens.spaceMd),
                _buildHardwareStep(controller),
                const SizedBox(height: 12),
                _buildNetworkStep(controller),
                if (!controller.isReconfiguringSensor) ...[
                  const SizedBox(height: 12),
                  _buildPlantProfileStep(controller),
                ],
                if (controller.step == WizardStep.plantProfile) ...[
                  const SizedBox(height: BotanicalTokens.spaceLg),
                  if (controller.saveError != null) ...[
                    _MessageBox.error(controller.saveError!),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    key: const Key('wizard_save_button'),
                    onPressed: controller.canSave && !_saveSucceeded
                        ? _save
                        : null,
                    icon: AnimatedSwitcher(
                      duration: BotanicalMotion.duration(
                        context,
                        BotanicalMotion.fast,
                      ),
                      child: _saveSucceeded
                          ? const Icon(
                              Icons.check_circle_rounded,
                              key: ValueKey('saved'),
                            )
                          : controller.isSaving
                          ? const _ButtonSpinner(key: ValueKey('saving'))
                          : const Icon(
                              Icons.sensors_rounded,
                              key: ValueKey('idle'),
                            ),
                    ),
                    label: Text(
                      _saveSucceeded
                          ? 'Added to Garden!'
                          : 'Save Plant to Garden',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    controller.skippedProvisioning
                        ? 'Readings appear once your sensor publishes to '
                              '${MqttConstants.sensorTopic(controller.plantEntityId)}.'
                        : 'Hardware will transmit first soil telemetry reading '
                              'within 30 seconds.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: BotanicalTokens.spaceLg),
              ],
            ),
    );
  }

  // ---------------------------------------------------------------- Step 1

  Widget _buildHardwareStep(AddPlantWizardController controller) {
    final textTheme = Theme.of(context).textTheme;
    final active = controller.step == WizardStep.hardwareSync;
    final done = !active;

    return _StepCard(
      key: const Key('wizard_step_hardware'),
      number: 1,
      title: 'Sensor Hardware Sync',
      active: active,
      done: done,
      trailing: controller.linkStatus == SensorLinkStatus.connected
          ? const TelemetryStatusBadge(
              label: 'AP Linked',
              tone: TelemetryBadgeTone.online,
              showDot: true,
            )
          : null,
      summary: controller.skippedProvisioning
          ? 'Skipped: sensor already configured'
          : '${SensorConstants.accessPointSsid} linked',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SensorPairingIllustration(),
          const SizedBox(height: BotanicalTokens.spaceMd),
          const _NumberedInstruction(
            1,
            'Press and hold CAL on your SOILSENS-V5W.',
          ),
          const _NumberedInstruction(
            2,
            'While holding CAL, briefly press TRG.',
          ),
          const _NumberedInstruction(
            3,
            'Keep holding CAL for more than 2 seconds, then release. '
            'The blue LED starts blinking.',
          ),
          const _NumberedInstruction(
            4,
            'Turn off mobile data and connect this phone to the Wi-Fi '
            '"${SensorConstants.accessPointSsid}" '
            '(password: ${SensorConstants.accessPointPassword}).',
          ),
          const SizedBox(height: 12),
          _SensorLinkTile(status: controller.linkStatus),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('wizard_check_link_button'),
                  onPressed: controller.linkStatus == SensorLinkStatus.checking
                      ? null
                      : controller.checkSensorLink,
                  icon: const Icon(Icons.wifi_find_rounded),
                  label: const Text('Check Link'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const Key('wizard_continue_network_button'),
                  onPressed: controller.linkStatus == SensorLinkStatus.connected
                      ? controller.continueToNetwork
                      : null,
                  child: const Text('Continue'),
                ),
              ),
            ],
          ),
          if (!controller.isReconfiguringSensor)
            TextButton(
              key: const Key('wizard_skip_provisioning_button'),
              onPressed: controller.skipProvisioning,
              child: Text(
                'Sensor already configured? Skip to plant profile',
                style: textTheme.labelMedium?.copyWith(
                  color: BotanicalColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Step 2

  Widget _buildNetworkStep(AddPlantWizardController controller) {
    final textTheme = Theme.of(context).textTheme;
    final active = controller.step == WizardStep.network;
    final done =
        controller.step == WizardStep.plantProfile &&
        !controller.skippedProvisioning;
    final sending = controller.provisioningStatus == ProvisioningStatus.sending;
    final succeeded =
        controller.provisioningStatus == ProvisioningStatus.success;

    return _StepCard(
      key: const Key('wizard_step_network'),
      number: 2,
      title: 'Wi-Fi & Sync Network',
      active: active,
      done: done,
      trailing: Text(
        '2.4 GHz Only',
        style: textTheme.labelSmall?.copyWith(
          color: BotanicalColors.mutedSlate,
        ),
      ),
      summary: controller.skippedProvisioning
          ? 'Skipped'
          : 'Sensor joins ${controller.provisionedSsid ?? 'your Wi-Fi'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WifiMqttProvisioningIllustration(
            plantEntityId: controller.plantEntityId,
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          _FieldLabel('Network Name (SSID)'),
          TextField(
            key: const Key('wizard_ssid_field'),
            controller: _ssidController,
            enabled: !sending && !succeeded,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.wifi_rounded),
              hintText: 'Home Wi-Fi name',
            ),
          ),
          const SizedBox(height: 12),
          _FieldLabel('Network Password'),
          TextField(
            key: const Key('wizard_password_field'),
            controller: _passwordController,
            enabled: !sending && !succeeded,
            obscureText: !_passwordVisible,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              hintText: 'Wi-Fi password',
              suffixIcon: IconButton(
                tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                onPressed: () =>
                    setState(() => _passwordVisible = !_passwordVisible),
                icon: Icon(
                  _passwordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _MessageBox.info(
            'App automatically configures the sensor and registers MQTT '
            'telemetry (${MqttConstants.sensorTopic(controller.plantEntityId)}) '
            'in the background.',
            icon: Icons.sync_alt_rounded,
          ),
          if (controller.provisioningError != null) ...[
            const SizedBox(height: 12),
            _MessageBox.error(controller.provisioningError!),
          ],
          if (succeeded) ...[
            const SizedBox(height: 12),
            _MessageBox.success(
              'Sensor configured. It restarts and connects to '
              '"${controller.provisionedSsid}". Reconnect this phone to your '
              'home Wi-Fi and turn mobile data back on'
              '${controller.isReconfiguringSensor ? '.' : ' to choose the species.'}',
            ),
          ],
          const SizedBox(height: 12),
          if (succeeded && controller.isReconfiguringSensor)
            FilledButton(
              key: const Key('wizard_done_button'),
              onPressed: () => context.pop(),
              child: const Text('Done'),
            )
          else if (succeeded)
            FilledButton(
              key: const Key('wizard_continue_profile_button'),
              onPressed: controller.continueToPlantProfile,
              child: const Text('Continue'),
            )
          else
            FilledButton.icon(
              key: const Key('wizard_send_config_button'),
              onPressed: sending
                  ? null
                  : () => controller.provisionSensor(
                      ssid: _ssidController.text,
                      password: _passwordController.text,
                    ),
              icon: sending
                  ? const _ButtonSpinner()
                  : const Icon(Icons.send_rounded),
              label: const Text('Send to Sensor'),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Step 3

  Widget _buildPlantProfileStep(AddPlantWizardController controller) {
    final active = controller.step == WizardStep.plantProfile;
    final selected = controller.selectedSpecies;

    return _StepCard(
      key: const Key('wizard_step_profile'),
      number: 3,
      title: 'Plant Profile & Placement',
      active: active,
      done: false,
      summary: '',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected != null) ...[
            _SelectedSpeciesCard(
              species: selected,
              imageUrl:
                  controller.selectedSpeciesDetail?.imageUrl ??
                  selected.imageUrl,
              onChange: () {
                _searchController.clear();
                controller.clearSpecies();
              },
            ),
            if (controller.selectedSpeciesDetail != null) ...[
              const SizedBox(height: 10),
              SpeciesThresholdsPreviewCard(
                detail: controller.selectedSpeciesDetail!,
              ),
            ],
          ] else
            _buildSpeciesSearch(controller),
          const SizedBox(height: BotanicalTokens.spaceMd),
          _FieldLabel('Plant Nickname'),
          TextField(
            key: const Key('wizard_nickname_field'),
            controller: _nicknameController,
            onChanged: controller.setNickname,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.local_florist_outlined),
              hintText: selected?.displayPid ?? 'Living Room Monstera',
            ),
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          _FieldLabel('Placement Zone'),
          PlacementZonePicker(
            keyPrefix: 'wizard',
            zones: controller.zones,
            selected: controller.placementZone,
            onSelected: controller.setPlacementZone,
            onZoneCreated: controller.addPlacementZone,
          ),
        ],
      ),
    );
  }

  Widget _buildSpeciesSearch(AddPlantWizardController controller) {
    final textTheme = Theme.of(context).textTheme;
    final items = controller.interactiveSpeciesList;
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldLabel('Species (OpenPlantbook)'),
        TextField(
          key: const Key('wizard_species_search_field'),
          controller: _searchController,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: (query) {
            _searchDebounce?.cancel();
            unawaited(controller.searchSpecies(query));
          },
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Search plants (e.g. Monstera, Pothos, Aloe)',
            suffixIcon: controller.isSearching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : hasQuery
                ? IconButton(
                    key: const Key('wizard_species_clear_button'),
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      _searchDebounce?.cancel();
                      controller.updateSearchQuery('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : null,
          ),
        ),
        if (controller.searchError != null) ...[
          const SizedBox(height: 8),
          Text(
            controller.searchError!,
            style: textTheme.bodySmall?.copyWith(color: BotanicalColors.error),
          ),
        ],
        if (items.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _FieldLabel(
                  hasQuery ? 'Matching Plants (${items.length})' : 'Popular Known Plants',
                ),
              ),
            ],
          ),
          BotanicalCard.mint(
            key: const Key('wizard_popular_species_list'),
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                key: const Key('wizard_species_interactive_list'),
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final species = items[index];
                  final subtitleParts = <String>[
                    if (species.alias.isNotEmpty &&
                        species.alias.toLowerCase() !=
                            species.displayPid.toLowerCase())
                      species.alias,
                    if (species.category != null &&
                        species.category!.trim().isNotEmpty)
                      species.category!,
                  ];
                  return ListTile(
                    key: Key('wizard_species_${species.pid}'),
                    leading: _PlantSpeciesPhoto(
                      pid: species.pid,
                      imageUrl: species.imageUrl,
                      size: 44,
                    ),
                    title: Text(
                      species.displayPid,
                      style: BotanicalTypography.speciesItalic,
                    ),
                    subtitle: subtitleParts.isEmpty
                        ? null
                        : Text(
                            subtitleParts.join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: BotanicalColors.primary,
                    ),
                    onTap: () => controller.selectSpecies(species),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Widgets

class _WizardProgressHeader extends StatelessWidget {
  const _WizardProgressHeader({required this.step, this.stepCount = 3});

  final WizardStep step;
  final int stepCount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final index = step.index + 1;
    final (label, caption) = switch (step) {
      WizardStep.hardwareSync => (
        'Sensor Hardware Sync',
        'Put your sensor into pairing mode and join its Wi-Fi.',
      ),
      WizardStep.network => (
        'Hardware Provisioning',
        'Pairing Wi-Fi telemetry and configuring cloud sync.',
      ),
      WizardStep.plantProfile => (
        'Plant Profile',
        'Choose the species, a nickname and where it lives.',
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: BotanicalMotion.duration(
                  context,
                  BotanicalMotion.fast,
                ),
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previousChildren, ?currentChild],
                ),
                child: Text(
                  label,
                  key: ValueKey(label),
                  style: textTheme.titleSmall,
                ),
              ),
            ),
            Text(
              'Step $index of $stepCount',
              key: const Key('wizard_step_indicator'),
              style: textTheme.labelLarge?.copyWith(
                color: BotanicalColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BotanicalTokens.borderRadiusPill,
          child: TweenAnimationBuilder<double>(
            key: const Key('wizard_progress_bar'),
            tween: Tween<double>(end: index / stepCount),
            duration: BotanicalMotion.duration(context, BotanicalMotion.medium),
            curve: BotanicalMotion.emphasizedDecelerate,
            builder: (context, value, _) {
              return LinearProgressIndicator(
                value: value,
                minHeight: 6,
                color: BotanicalColors.primary,
                backgroundColor: BotanicalColors.surfaceContainer,
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: BotanicalMotion.duration(context, BotanicalMotion.fast),
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: Alignment.centerLeft,
            children: [...previousChildren, ?currentChild],
          ),
          child: Text(
            caption,
            key: ValueKey(caption),
            style: textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.active,
    required this.done,
    required this.summary,
    required this.child,
    this.trailing,
    super.key,
  });

  final int number;
  final String title;
  final bool active;
  final bool done;
  final String summary;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final fastDuration = BotanicalMotion.duration(
      context,
      BotanicalMotion.fast,
    );
    final mediumDuration = BotanicalMotion.duration(
      context,
      BotanicalMotion.medium,
    );

    return AnimatedOpacity(
      duration: fastDuration,
      curve: BotanicalMotion.emphasizedDecelerate,
      opacity: active || done ? 1 : 0.55,
      child: BotanicalCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: fastDuration,
                  curve: BotanicalMotion.emphasizedDecelerate,
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active || done
                        ? BotanicalColors.primary
                        : BotanicalColors.mintHighlight,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedSwitcher(
                    duration: fastDuration,
                    child: done
                        ? const Icon(
                            Icons.check_rounded,
                            key: ValueKey('done'),
                            size: 18,
                            color: BotanicalColors.onPrimary,
                          )
                        : Text(
                            '$number',
                            key: ValueKey('step_$number'),
                            style: textTheme.labelMedium?.copyWith(
                              color: active
                                  ? BotanicalColors.onPrimary
                                  : BotanicalColors.primary,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: textTheme.titleMedium)),
                ?trailing,
              ],
            ),
            _AnimatedStepBody(
              active: active,
              done: done,
              summary: summary,
              summaryStyle: textTheme.bodySmall,
              duration: mediumDuration,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedStepBody extends StatefulWidget {
  const _AnimatedStepBody({
    required this.active,
    required this.done,
    required this.summary,
    required this.summaryStyle,
    required this.duration,
    required this.child,
  });

  final bool active;
  final bool done;
  final String summary;
  final TextStyle? summaryStyle;
  final Duration duration;
  final Widget child;

  @override
  State<_AnimatedStepBody> createState() => _AnimatedStepBodyState();
}

class _AnimatedStepBodyState extends State<_AnimatedStepBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.active ? 1.0 : 0.0,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: BotanicalMotion.emphasizedDecelerate,
      reverseCurve: BotanicalMotion.emphasizedAccelerate,
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedStepBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.active != widget.active) {
      if (widget.duration == Duration.zero) {
        _controller.value = widget.active ? 1.0 : 0.0;
      } else if (widget.active) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.done && widget.summary.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(widget.summary, style: widget.summaryStyle),
        ],
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (!widget.active && _controller.isDismissed) {
              return const SizedBox.shrink();
            }
            return SizeTransition(
              sizeFactor: _curved,
              alignment: Alignment.topCenter,
              child: FadeTransition(
                opacity: _curved,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: widget.child,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SensorLinkTile extends StatelessWidget {
  const _SensorLinkTile({required this.status});

  final SensorLinkStatus status;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (subtitle, icon, color) = switch (status) {
      SensorLinkStatus.connected => (
        'Hotspot link active',
        Icons.check_circle_outline_rounded,
        BotanicalColors.primary,
      ),
      SensorLinkStatus.checking => (
        'Looking for the sensor…',
        Icons.hourglass_top_rounded,
        BotanicalColors.mutedSlate,
      ),
      SensorLinkStatus.notFound => (
        'Sensor not found. Check the blue LED and the Wi-Fi connection.',
        Icons.error_outline_rounded,
        BotanicalColors.alertAmber,
      ),
      SensorLinkStatus.unknown => (
        'Not connected yet',
        Icons.radio_button_unchecked_rounded,
        BotanicalColors.mutedSlate,
      ),
    };

    return BotanicalCard.mint(
      key: const Key('wizard_link_status'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: BotanicalColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_tethering_rounded,
              size: 20,
              color: BotanicalColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  SensorConstants.accessPointSsid,
                  style: textTheme.titleSmall,
                ),
                Text(subtitle, style: textTheme.bodySmall),
              ],
            ),
          ),
          Icon(icon, color: color),
        ],
      ),
    );
  }
}

class _PlantSpeciesPhoto extends StatelessWidget {
  const _PlantSpeciesPhoto({
    required this.pid,
    this.imageUrl,
    this.size = 44,
  });

  final String pid;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = (imageUrl != null && imageUrl!.trim().isNotEmpty)
        ? imageUrl!.trim()
        : openPlantbookPhotoUrl(pid);

    return ClipRRect(
      borderRadius: BotanicalTokens.borderRadiusMd,
      child: Container(
        width: size,
        height: size,
        color: BotanicalColors.secondaryContainer,
        child: Image.network(
          resolvedUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Icon(
            Icons.eco_rounded,
            color: BotanicalColors.primary,
            size: size * 0.54,
          ),
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              return child;
            }
            return Center(
              child: Icon(
                Icons.eco_outlined,
                color: BotanicalColors.primary.withValues(alpha: 0.5),
                size: size * 0.48,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SelectedSpeciesCard extends StatelessWidget {
  const _SelectedSpeciesCard({
    required this.species,
    required this.onChange,
    this.imageUrl,
  });

  final PlantSpeciesSummary species;
  final VoidCallback onChange;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BotanicalCard.mint(
      key: const Key('wizard_selected_species'),
      child: Row(
        children: [
          _PlantSpeciesPhoto(
            pid: species.pid,
            imageUrl: imageUrl ?? species.imageUrl,
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'OPENPLANTBOOK VERIFIED',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: BotanicalColors.primary,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified_outlined,
                      size: 14,
                      color: BotanicalColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  species.displayPid,
                  style: BotanicalTypography.speciesItalic.copyWith(
                    fontSize: 17,
                  ),
                ),
                if (species.category != null)
                  Text(species.category!, style: textTheme.bodySmall),
              ],
            ),
          ),
          TextButton(
            key: const Key('wizard_change_species_button'),
            onPressed: onChange,
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

class _NumberedInstruction extends StatelessWidget {
  const _NumberedInstruction(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '$number.',
              style: textTheme.labelLarge?.copyWith(
                color: BotanicalColors.primary,
              ),
            ),
          ),
          Expanded(child: Text(text, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox._(this.text, this.icon, this.background, this.foreground);

  factory _MessageBox.info(String text, {IconData icon = Icons.info_outline}) =>
      _MessageBox._(
        text,
        icon,
        BotanicalColors.mintHighlight,
        BotanicalColors.deepForest,
      );

  factory _MessageBox.success(String text) => _MessageBox._(
    text,
    Icons.check_circle_outline_rounded,
    BotanicalColors.mintHighlight,
    BotanicalColors.deepForest,
  );

  factory _MessageBox.error(String text) => _MessageBox._(
    text,
    Icons.error_outline_rounded,
    BotanicalColors.errorContainer,
    BotanicalColors.onErrorContainer,
  );

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BotanicalTokens.borderRadiusMd,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: foreground),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: BotanicalColors.onPrimary,
      ),
    );
  }
}
