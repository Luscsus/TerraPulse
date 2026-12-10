/// Route path constants for TerraPulse navigation.
abstract final class AppRoutes {
  static const String garden = '/garden';
  static const String plants = '/plants';
  static const String plantDetails = '/plants/:id';
  static const String addPlant = '/add-plant';
  static const String settings = '/settings';

  /// Concrete path to the details screen of [plantEntityId].
  static String plantDetailsPath(String plantEntityId) =>
      '/plants/${Uri.encodeComponent(plantEntityId)}';
}
