import 'package:hive_ce/hive_ce.dart';

import 'hive_type_ids.dart';

/// Last known telemetry snapshot of a plant, cached for offline use.
///
/// Fields follow `CachedPlantStateBox` in
/// `dokumentacija/04_podatkovni_model_in_arhitektura.md` §4.7.
class CachedPlantState {
  const CachedPlantState({
    required this.plantEntityId,
    required this.lastUpdated,
    required this.plantState,
    required this.soilMoisture,
    required this.temperature,
    required this.airHumidity,
    required this.illuminance,
    required this.dli,
    required this.vpd,
    required this.battery,
    required this.healthScorePercent,
  });

  final String plantEntityId;
  final DateTime lastUpdated;
  final String plantState;
  final double soilMoisture;
  final double temperature;
  final double airHumidity;
  final double illuminance;
  final double dli;
  final double vpd;
  final double battery;
  final int healthScorePercent;

  CachedPlantState copyWith({
    DateTime? lastUpdated,
    String? plantState,
    double? soilMoisture,
    double? temperature,
    double? airHumidity,
    double? illuminance,
    double? dli,
    double? vpd,
    double? battery,
    int? healthScorePercent,
  }) {
    return CachedPlantState(
      plantEntityId: plantEntityId,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      plantState: plantState ?? this.plantState,
      soilMoisture: soilMoisture ?? this.soilMoisture,
      temperature: temperature ?? this.temperature,
      airHumidity: airHumidity ?? this.airHumidity,
      illuminance: illuminance ?? this.illuminance,
      dli: dli ?? this.dli,
      vpd: vpd ?? this.vpd,
      battery: battery ?? this.battery,
      healthScorePercent: healthScorePercent ?? this.healthScorePercent,
    );
  }
}

/// Hive type adapter for [CachedPlantState].
class CachedPlantStateAdapter extends TypeAdapter<CachedPlantState> {
  @override
  final int typeId = HiveTypeIds.cachedPlantState;

  @override
  CachedPlantState read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CachedPlantState(
      plantEntityId: fields[0] as String,
      lastUpdated: fields[1] as DateTime,
      plantState: fields[2] as String? ?? 'unknown',
      soilMoisture: _toDouble(fields[3]),
      temperature: _toDouble(fields[4]),
      airHumidity: _toDouble(fields[5]),
      illuminance: _toDouble(fields[6]),
      dli: _toDouble(fields[7]),
      vpd: _toDouble(fields[8]),
      battery: _toDouble(fields[9]),
      healthScorePercent: (fields[10] as num?)?.toInt() ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, CachedPlantState obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.plantEntityId)
      ..writeByte(1)
      ..write(obj.lastUpdated)
      ..writeByte(2)
      ..write(obj.plantState)
      ..writeByte(3)
      ..write(obj.soilMoisture)
      ..writeByte(4)
      ..write(obj.temperature)
      ..writeByte(5)
      ..write(obj.airHumidity)
      ..writeByte(6)
      ..write(obj.illuminance)
      ..writeByte(7)
      ..write(obj.dli)
      ..writeByte(8)
      ..write(obj.vpd)
      ..writeByte(9)
      ..write(obj.battery)
      ..writeByte(10)
      ..write(obj.healthScorePercent);
  }

  static double _toDouble(Object? value) => (value as num?)?.toDouble() ?? 0;

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CachedPlantStateAdapter && typeId == other.typeId;
}

/// `CachedPlantStateBox` – last known state per plant, keyed by
/// `plantEntityId`.
class CachedPlantStateBox {
  CachedPlantStateBox(this._box);

  static const String boxName = 'cached_plant_states';

  final Box<CachedPlantState> _box;

  List<CachedPlantState> getAll() => _box.values.toList(growable: false);

  CachedPlantState? get(String plantEntityId) => _box.get(plantEntityId);

  Future<void> put(CachedPlantState state) =>
      _box.put(state.plantEntityId, state);

  Future<void> putAll(Iterable<CachedPlantState> states) =>
      _box.putAll({for (final s in states) s.plantEntityId: s});

  Future<void> delete(String plantEntityId) => _box.delete(plantEntityId);

  Future<void> clear() => _box.clear();

  /// Emits whenever a cached state changes.
  Stream<BoxEvent> watch() => _box.watch();
}
