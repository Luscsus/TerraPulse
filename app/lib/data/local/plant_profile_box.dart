import 'package:hive_ce/hive_ce.dart';

import 'hive_type_ids.dart';

/// A plant in the user's garden with its OpenPlantbook optimal thresholds.
///
/// Fields follow `PlantProfileBox` in
/// `dokumentacija/04_podatkovni_model_in_arhitektura.md` §4.7.
/// [plantEntityId] is the join key with `plant_metrics` in TimescaleDB.
class PlantProfile {
  const PlantProfile({
    required this.plantEntityId,
    required this.customName,
    required this.placementZone,
    required this.speciesPid,
    required this.imageUrl,
    required this.avatarStyleId,
    required this.minSoilMoist,
    required this.maxSoilMoist,
    required this.minTemp,
    required this.maxTemp,
    required this.minEnvHumid,
    required this.maxEnvHumid,
    required this.minLightLux,
    required this.maxLightLux,
    required this.minDli,
    required this.maxDli,
    this.lastMistedAt,
    this.mistCount = 0,
  });

  final String plantEntityId;
  final String customName;
  final String placementZone;
  final String speciesPid;
  final String imageUrl;
  final int avatarStyleId;
  final double minSoilMoist;
  final double maxSoilMoist;
  final double minTemp;
  final double maxTemp;
  final double minEnvHumid;
  final double maxEnvHumid;
  final double minLightLux;
  final double maxLightLux;
  final double minDli;
  final double maxDli;
  final DateTime? lastMistedAt;
  final int mistCount;

  PlantProfile copyWith({
    String? customName,
    String? placementZone,
    String? speciesPid,
    String? imageUrl,
    int? avatarStyleId,
    double? minSoilMoist,
    double? maxSoilMoist,
    double? minTemp,
    double? maxTemp,
    double? minEnvHumid,
    double? maxEnvHumid,
    double? minLightLux,
    double? maxLightLux,
    double? minDli,
    double? maxDli,
    DateTime? lastMistedAt,
    int? mistCount,
  }) {
    return PlantProfile(
      plantEntityId: plantEntityId,
      customName: customName ?? this.customName,
      placementZone: placementZone ?? this.placementZone,
      speciesPid: speciesPid ?? this.speciesPid,
      imageUrl: imageUrl ?? this.imageUrl,
      avatarStyleId: avatarStyleId ?? this.avatarStyleId,
      minSoilMoist: minSoilMoist ?? this.minSoilMoist,
      maxSoilMoist: maxSoilMoist ?? this.maxSoilMoist,
      minTemp: minTemp ?? this.minTemp,
      maxTemp: maxTemp ?? this.maxTemp,
      minEnvHumid: minEnvHumid ?? this.minEnvHumid,
      maxEnvHumid: maxEnvHumid ?? this.maxEnvHumid,
      minLightLux: minLightLux ?? this.minLightLux,
      maxLightLux: maxLightLux ?? this.maxLightLux,
      minDli: minDli ?? this.minDli,
      maxDli: maxDli ?? this.maxDli,
      lastMistedAt: lastMistedAt ?? this.lastMistedAt,
      mistCount: mistCount ?? this.mistCount,
    );
  }
}

/// Hive type adapter for [PlantProfile].
class PlantProfileAdapter extends TypeAdapter<PlantProfile> {
  @override
  final int typeId = HiveTypeIds.plantProfile;

  @override
  PlantProfile read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PlantProfile(
      plantEntityId: fields[0] as String,
      customName: fields[1] as String,
      placementZone: fields[2] as String,
      speciesPid: fields[3] as String,
      imageUrl: fields[4] as String? ?? '',
      avatarStyleId: (fields[5] as num?)?.toInt() ?? 0,
      minSoilMoist: _toDouble(fields[6]),
      maxSoilMoist: _toDouble(fields[7]),
      minTemp: _toDouble(fields[8]),
      maxTemp: _toDouble(fields[9]),
      minEnvHumid: _toDouble(fields[10]),
      maxEnvHumid: _toDouble(fields[11]),
      minLightLux: _toDouble(fields[12]),
      maxLightLux: _toDouble(fields[13]),
      minDli: _toDouble(fields[14]),
      maxDli: _toDouble(fields[15]),
      lastMistedAt: fields[16] as DateTime?,
      mistCount: (fields[17] as num?)?.toInt() ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, PlantProfile obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.plantEntityId)
      ..writeByte(1)
      ..write(obj.customName)
      ..writeByte(2)
      ..write(obj.placementZone)
      ..writeByte(3)
      ..write(obj.speciesPid)
      ..writeByte(4)
      ..write(obj.imageUrl)
      ..writeByte(5)
      ..write(obj.avatarStyleId)
      ..writeByte(6)
      ..write(obj.minSoilMoist)
      ..writeByte(7)
      ..write(obj.maxSoilMoist)
      ..writeByte(8)
      ..write(obj.minTemp)
      ..writeByte(9)
      ..write(obj.maxTemp)
      ..writeByte(10)
      ..write(obj.minEnvHumid)
      ..writeByte(11)
      ..write(obj.maxEnvHumid)
      ..writeByte(12)
      ..write(obj.minLightLux)
      ..writeByte(13)
      ..write(obj.maxLightLux)
      ..writeByte(14)
      ..write(obj.minDli)
      ..writeByte(15)
      ..write(obj.maxDli)
      ..writeByte(16)
      ..write(obj.lastMistedAt)
      ..writeByte(17)
      ..write(obj.mistCount);
  }

  static double _toDouble(Object? value) => (value as num?)?.toDouble() ?? 0;

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlantProfileAdapter && typeId == other.typeId;
}

/// `PlantProfileBox` – all plants of the garden, keyed by `plantEntityId`.
class PlantProfileBox {
  PlantProfileBox(this._box);

  static const String boxName = 'plant_profiles';

  final Box<PlantProfile> _box;

  List<PlantProfile> getAll() => _box.values.toList(growable: false);

  PlantProfile? get(String plantEntityId) => _box.get(plantEntityId);

  bool contains(String plantEntityId) => _box.containsKey(plantEntityId);

  Future<void> put(PlantProfile plant) => _box.put(plant.plantEntityId, plant);

  Future<void> delete(String plantEntityId) => _box.delete(plantEntityId);

  Future<void> clear() => _box.clear();

  bool get isEmpty => _box.isEmpty;

  /// Emits whenever any plant is added, changed or removed.
  Stream<BoxEvent> watch() => _box.watch();
}
