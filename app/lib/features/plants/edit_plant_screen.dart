import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/mqtt_constants.dart';
import '../../core/di/app_dependencies.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/theme/botanical_typography.dart';
import '../../core/widgets/botanical_card.dart';
import 'edit_plant_controller.dart';
import 'plant_status_presenter.dart';
import 'widgets/placement_zone_picker.dart';

/// Edit an existing plant (`/plants/:id/edit`, Issue #28): nickname,
/// placement zone, OpenPlantbook species and the sensor configuration.
class EditPlantScreen extends StatefulWidget {
  const EditPlantScreen({
    required this.plantEntityId,
    super.key,
    this.controller,
  });

  final String plantEntityId;

  /// Optional pre-built controller (widget tests).
  final EditPlantController? controller;

  @override
  State<EditPlantScreen> createState() => _EditPlantScreenState();
}

class _EditPlantScreenState extends State<EditPlantScreen> {
  EditPlantController? _controller;
  bool _ownsController = false;
  final _nicknameController = TextEditingController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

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
      final plant = deps?.plantRepository.getPlant(widget.plantEntityId);
      if (deps != null && plant != null) {
        _controller = EditPlantController(
          plantRepository: deps.plantRepository,
          plant: plant,
        );
        _ownsController = true;
      }
    }
    _nicknameController.text = _controller?.nickname ?? '';
    _controller?.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller?.removeListener(_onChanged);
    if (_ownsController) {
      _controller?.dispose();
    }
    _nicknameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_controller?.searchSpecies(query));
    });
  }

  Future<void> _save() async {
    final updated = await _controller?.save();
    if (updated == null || !mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${updated.customName} updated.')));
    context.pop(true);
  }

  Future<void> _confirmDelete() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${controller.plant.customName}"?'),
        content: const Text(
          'This removes the plant and its cached readings from this device. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('edit_plant_confirm_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: BotanicalColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await controller.deletePlant();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${controller.plant.customName} was removed.'),
      ),
    );
    context.go(AppRoutes.plants);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Plant')),
      body: controller == null
          ? Center(child: Text('Plant not found.', style: textTheme.bodyMedium))
          : ListView(
              padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
              children: [
                BotanicalCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Label('Plant Nickname'),
                      TextField(
                        key: const Key('edit_plant_nickname_field'),
                        controller: _nicknameController,
                        onChanged: controller.setNickname,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.local_florist_outlined),
                          hintText: controller.plant.customName,
                        ),
                      ),
                      const SizedBox(height: BotanicalTokens.spaceMd),
                      _Label('Placement Zone'),
                      PlacementZonePicker(
                        keyPrefix: 'edit_plant',
                        zones: controller.zones,
                        selected: controller.placementZone,
                        onSelected: controller.setPlacementZone,
                        onZoneCreated: controller.addPlacementZone,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                BotanicalCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Label('Species (OpenPlantbook)'),
                      if (controller.isChangingSpecies)
                        _buildSpeciesSearch(controller)
                      else
                        _buildCurrentSpecies(controller),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildSensorCard(controller),
                const SizedBox(height: BotanicalTokens.spaceLg),
                if (controller.saveError != null) ...[
                  Text(
                    controller.saveError!,
                    key: const Key('edit_plant_error_text'),
                    style: textTheme.bodySmall?.copyWith(
                      color: BotanicalColors.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                  key: const Key('edit_plant_save_button'),
                  onPressed: controller.canSave ? _save : null,
                  icon: controller.isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: BotanicalColors.onPrimary,
                          ),
                        )
                      : const Icon(Icons.check_rounded),
                  label: const Text('Save Changes'),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  key: const Key('edit_plant_delete_button'),
                  onPressed: controller.isSaving ? null : _confirmDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete Plant'),
                  style: TextButton.styleFrom(
                    foregroundColor: BotanicalColors.error,
                  ),
                ),
                const SizedBox(height: BotanicalTokens.spaceLg),
              ],
            ),
    );
  }

  Widget _buildCurrentSpecies(EditPlantController controller) {
    final textTheme = Theme.of(context).textTheme;
    final changed = controller.newSpecies;

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: BotanicalColors.secondaryContainer,
            borderRadius: BotanicalTokens.borderRadiusMd,
          ),
          child: const Icon(Icons.eco_rounded, color: BotanicalColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                changed?.displayPid ??
                    formatSpeciesName(controller.plant.speciesPid),
                key: const Key('edit_plant_species_name'),
                style: BotanicalTypography.speciesItalic.copyWith(fontSize: 16),
              ),
              Text(
                changed != null
                    ? 'New thresholds are downloaded when you save.'
                    : 'Optimal ranges come from this species.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('edit_plant_change_species_button'),
          onPressed: () {
            _searchController.clear();
            controller.startChangingSpecies();
          },
          child: const Text('Change'),
        ),
      ],
    );
  }

  Widget _buildSpeciesSearch(EditPlantController controller) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('edit_plant_species_search_field'),
          controller: _searchController,
          autofocus: true,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: (query) {
            _searchDebounce?.cancel();
            unawaited(controller.searchSpecies(query));
          },
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'e.g. Monstera deliciosa',
            suffixIcon: controller.isSearching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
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
        for (final species in controller.searchResults)
          ListTile(
            key: Key('edit_plant_species_${species.pid}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.eco_outlined,
              color: BotanicalColors.primary,
            ),
            title: Text(
              species.displayPid,
              style: BotanicalTypography.speciesItalic,
            ),
            subtitle: species.category == null ? null : Text(species.category!),
            onTap: () => controller.selectSpecies(species),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('edit_plant_cancel_species_button'),
            onPressed: controller.cancelChangingSpecies,
            child: const Text('Keep current species'),
          ),
        ),
      ],
    );
  }

  Widget _buildSensorCard(EditPlantController controller) {
    final textTheme = Theme.of(context).textTheme;
    final id = controller.plant.plantEntityId;

    return BotanicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Label('Sensor'),
          Text('Plant ID: $id', style: textTheme.bodyMedium),
          const SizedBox(height: 2),
          Text(
            'Telemetry topic: ${MqttConstants.sensorTopic(id)}',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('edit_plant_reconfigure_sensor_button'),
            onPressed: () => context.push(AppRoutes.reconfigureSensorPath(id)),
            icon: const Icon(Icons.settings_input_antenna_rounded),
            label: const Text('Reconfigure Sensor'),
          ),
          const SizedBox(height: 4),
          Text(
            'Use this for a new sensor or a new Wi-Fi network. The plant keeps '
            'its history.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.labelLarge),
    );
  }
}
