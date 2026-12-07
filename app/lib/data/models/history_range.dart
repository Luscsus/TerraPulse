/// Time windows supported by `GET /plants/{plant_entity_id}/history`.
///
/// `24h` and `7d` are served from `plant_metrics_hourly`,
/// `30d` from `plant_metrics_daily`.
enum HistoryRange {
  hours24('24h'),
  days7('7d'),
  days30('30d');

  const HistoryRange(this.apiValue);

  /// Value sent as the `range` query parameter.
  final String apiValue;
}
