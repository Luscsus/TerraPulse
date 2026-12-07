/// Hive type ids used by TerraPulse adapters.
///
/// Ids must never change or be reused once data has been written to a device.
/// `hive_ce_flutter` reserves 200 (Color) and 201 (TimeOfDay).
abstract final class HiveTypeIds {
  static const int localUserProfile = 0;
  static const int plantProfile = 1;
  static const int cachedPlantState = 2;
}
