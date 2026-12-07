// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'streak_summary.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DailyHealthStatus _$DailyHealthStatusFromJson(Map<String, dynamic> json) =>
    DailyHealthStatus(
      day: DateTime.parse(json['day'] as String),
      totalSamples: (json['total_samples'] as num).toInt(),
      okSamples: (json['ok_samples'] as num).toInt(),
      moistureViolationSamples: (json['moisture_violation_samples'] as num)
          .toInt(),
      healthScorePercent: (json['health_score_percent'] as num).toInt(),
      isHealthy: json['is_healthy'] as bool,
    );

StreakSummary _$StreakSummaryFromJson(Map<String, dynamic> json) =>
    StreakSummary(
      plantEntityId: json['plant_entity_id'] as String,
      species: json['species'] as String?,
      currentStreak: (json['current_streak'] as num).toInt(),
      longestStreak: (json['longest_streak'] as num).toInt(),
      healthScorePercent: (json['health_score_percent'] as num).toInt(),
      healthStatus: json['health_status'] as String,
      healthyDays: (json['healthy_days'] as num).toInt(),
      totalDaysEvaluated: (json['total_days_evaluated'] as num).toInt(),
      lastEvaluatedDate: json['last_evaluated_date'] == null
          ? null
          : DateTime.parse(json['last_evaluated_date'] as String),
      dailyBreakdown:
          (json['daily_breakdown'] as List<dynamic>?)
              ?.map(
                (e) => DailyHealthStatus.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
    );
