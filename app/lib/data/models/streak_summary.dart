import 'package:json_annotation/json_annotation.dart';

part 'streak_summary.g.dart';

/// Per-day health summary derived from `plant_metrics_daily`
/// (backend schema `DailyHealthStatus`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class DailyHealthStatus {
  const DailyHealthStatus({
    required this.day,
    required this.totalSamples,
    required this.okSamples,
    required this.moistureViolationSamples,
    required this.healthScorePercent,
    required this.isHealthy,
  });

  factory DailyHealthStatus.fromJson(Map<String, dynamic> json) =>
      _$DailyHealthStatusFromJson(json);

  final DateTime day;
  final int totalSamples;
  final int okSamples;
  final int moistureViolationSamples;
  final int healthScorePercent;
  final bool isHealthy;
}

/// Consecutive healthy-day streak and overall health score of a plant
/// (`GET /plants/{plant_entity_id}/streaks`, backend schema `StreakSummary`).
@JsonSerializable(fieldRename: FieldRename.snake, createToJson: false)
class StreakSummary {
  const StreakSummary({
    required this.plantEntityId,
    this.species,
    required this.currentStreak,
    required this.longestStreak,
    required this.healthScorePercent,
    required this.healthStatus,
    required this.healthyDays,
    required this.totalDaysEvaluated,
    this.lastEvaluatedDate,
    this.dailyBreakdown = const [],
  });

  factory StreakSummary.fromJson(Map<String, dynamic> json) =>
      _$StreakSummaryFromJson(json);

  final String plantEntityId;
  final String? species;
  final int currentStreak;
  final int longestStreak;
  final int healthScorePercent;
  final String healthStatus;
  final int healthyDays;
  final int totalDaysEvaluated;
  final DateTime? lastEvaluatedDate;
  final List<DailyHealthStatus> dailyBreakdown;
}
