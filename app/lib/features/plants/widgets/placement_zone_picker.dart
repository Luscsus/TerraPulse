import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../data/local/plant_profile_box.dart';

/// Placement zones offered before the user creates their own.
const List<String> defaultPlacementZones = ['Living Room', 'Balcony', 'Office'];

/// Longest zone name accepted from the "New zone" dialog.
const int maxPlacementZoneLength = 24;

/// Default zones followed by every other zone already used in the garden,
/// without case-insensitive duplicates (Issue #29).
List<String> knownPlacementZones(Iterable<PlantProfile> plants) {
  final zones = [...defaultPlacementZones];
  final extra = <String>[];
  for (final plant in plants) {
    final zone = plant.placementZone.trim();
    if (zone.isNotEmpty && !containsZone([...zones, ...extra], zone)) {
      extra.add(zone);
    }
  }
  extra.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return [...zones, ...extra];
}

/// Whether [zones] already holds [zone], ignoring case and outer spaces.
bool containsZone(Iterable<String> zones, String zone) {
  final needle = zone.trim().toLowerCase();
  return zones.any((z) => z.trim().toLowerCase() == needle);
}

/// Returns the spelling of [zone] already present in [zones], or [zone]
/// trimmed, so "living room" reuses "Living Room".
String canonicalZone(Iterable<String> zones, String zone) {
  final needle = zone.trim().toLowerCase();
  for (final z in zones) {
    if (z.trim().toLowerCase() == needle) {
      return z;
    }
  }
  return zone.trim();
}

/// Choice chips for placement zones plus a "New zone" chip that asks for a
/// custom name (used by the Add Plant wizard and Edit Plant screen).
class PlacementZonePicker extends StatelessWidget {
  const PlacementZonePicker({
    required this.zones,
    required this.selected,
    required this.onSelected,
    required this.onZoneCreated,
    this.keyPrefix = 'zone',
    super.key,
  });

  final List<String> zones;
  final String selected;
  final ValueChanged<String> onSelected;

  /// Called with the trimmed name the user typed in the "New zone" dialog.
  final ValueChanged<String> onZoneCreated;

  /// Prefix for widget keys, e.g. `wizard` → `wizard_zone_Office`.
  final String keyPrefix;

  Future<void> _createZone(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NewZoneDialog(existing: zones),
    );
    if (name != null && name.trim().isNotEmpty) {
      onZoneCreated(name.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final zone in zones)
          ChoiceChip(
            key: Key('${keyPrefix}_zone_$zone'),
            label: Text(zone),
            avatar: Icon(
              placementZoneIcon(zone),
              size: 16,
              color: selected == zone
                  ? BotanicalColors.onPrimary
                  : BotanicalColors.onSurface,
            ),
            selected: selected == zone,
            onSelected: (_) => onSelected(zone),
          ),
        ActionChip(
          key: Key('${keyPrefix}_new_zone_button'),
          avatar: const Icon(
            Icons.add_rounded,
            size: 16,
            color: BotanicalColors.primary,
          ),
          label: const Text('New zone'),
          onPressed: () => _createZone(context),
        ),
      ],
    );
  }
}

/// Icon shown next to a placement zone.
IconData placementZoneIcon(String zone) => switch (zone.toLowerCase()) {
  'living room' => Icons.weekend_outlined,
  'balcony' => Icons.balcony_outlined,
  'office' => Icons.desk_outlined,
  'kitchen' => Icons.kitchen_outlined,
  'bedroom' => Icons.bed_outlined,
  'bathroom' => Icons.bathtub_outlined,
  'garden' || 'terrace' => Icons.yard_outlined,
  _ => Icons.place_outlined,
};

class _NewZoneDialog extends StatefulWidget {
  const _NewZoneDialog({required this.existing});

  final List<String> existing;

  @override
  State<_NewZoneDialog> createState() => _NewZoneDialogState();
}

class _NewZoneDialogState extends State<_NewZoneDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name for the zone.');
      return;
    }
    Navigator.of(context).pop(canonicalZone(widget.existing, name));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New placement zone'),
      content: TextField(
        key: const Key('new_zone_field'),
        controller: _controller,
        autofocus: true,
        maxLength: maxPlacementZoneLength,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'e.g. Kitchen',
          errorText: _error,
          prefixIcon: const Icon(Icons.place_outlined),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('new_zone_confirm_button'),
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
