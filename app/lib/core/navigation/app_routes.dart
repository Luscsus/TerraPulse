/// Route path constants for TerraPulse navigation.
abstract final class AppRoutes {
  static const String garden = '/garden';
  static const String plants = '/plants';
  static const String plantDetails = '/plants/:id';
  static const String editPlant = '/plants/:id/edit';
  static const String addPlant = '/add-plant';
  static const String settings = '/settings';

  /// Concrete path to the details screen of [plantEntityId].
  static String plantDetailsPath(String plantEntityId) =>
      '/plants/${Uri.encodeComponent(plantEntityId)}';

  /// Concrete path to the Edit Plant screen of [plantEntityId] (#28).
  static String editPlantPath(String plantEntityId) =>
      '${plantDetailsPath(plantEntityId)}/edit';

  /// Add Plant wizard limited to steps 1–2, giving [plantEntityId] a new
  /// sensor or Wi-Fi network (#28).
  static String reconfigureSensorPath(String plantEntityId) =>
      Uri(path: addPlant, queryParameters: {'plant': plantEntityId}).toString();
}
