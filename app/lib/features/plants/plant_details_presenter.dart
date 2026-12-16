import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/plant_profile_box.dart';
import '../../data/models/history_point.dart';
import '../../data/models/streak_summary.dart';

/// Selectable telemetry series rendered on the Plant Details history chart.
enum DetailChartMetric {
  soilMoisture(
    shortLabel: 'Moisture',
    chartTitle: 'Moisture Trends',
    unit: '%',
    decimals: 0,
  ),
  temperature(
    shortLabel: 'Temp',
    chartTitle: 'Temperature Trends',
    unit: '°C',
    decimals: 1,
  ),
  airHumidity(
    shortLabel: 'Humidity',
    chartTitle: 'Air Humidity Trends',
    unit: '%',
    decimals: 0,
  ),
  illuminance(
    shortLabel: 'Light',
    chartTitle: 'Light Trends',
    unit: 'lx',
    decimals: 0,
  );

  const DetailChartMetric({
    required this.shortLabel,
    required this.chartTitle,
    required this.unit,
    required this.decimals,
  });

  final String shortLabel;
  final String chartTitle;
  final String unit;
  final int decimals;
}

/// Evaluation of a single metric against OpenPlantbook optimal thresholds.
enum MetricRangeStatus { optimal, low, high, unknown }

/// Evaluates [value] against `[minVal, maxVal]` when a valid range is defined.
MetricRangeStatus evaluateMetricRange(
  double? value,
  double minVal,
  double maxVal,
) {
  if (value == null || maxVal <= 0 || maxVal <= minVal) {
    return MetricRangeStatus.unknown;
  }
  if (value < minVal) {
    return MetricRangeStatus.low;
  }
  if (value > maxVal) {
    return MetricRangeStatus.high;
  }
  return MetricRangeStatus.optimal;
}

/// Extracts the value for [metric] from a [HistoryPoint].
double? extractHistoryValue(HistoryPoint point, DetailChartMetric metric) {
  return switch (metric) {
    DetailChartMetric.soilMoisture => point.avgSoilMoisture,
    DetailChartMetric.temperature => point.avgTemperature,
    DetailChartMetric.airHumidity => point.avgAirHumidity,
    DetailChartMetric.illuminance => point.avgIlluminance,
  };
}

/// Returns `(minOptimal, maxOptimal)` for [metric] from [plant], or `null` if
/// thresholds are unavailable.
(double, double)? optimalRangeForMetric(
  PlantProfile? plant,
  DetailChartMetric metric,
) {
  if (plant == null) {
    return null;
  }
  final (minVal, maxVal) = switch (metric) {
    DetailChartMetric.soilMoisture => (plant.minSoilMoist, plant.maxSoilMoist),
    DetailChartMetric.temperature => (plant.minTemp, plant.maxTemp),
    DetailChartMetric.airHumidity => (plant.minEnvHumid, plant.maxEnvHumid),
    DetailChartMetric.illuminance => (plant.minLightLux, plant.maxLightLux),
  };
  if (maxVal <= 0 || maxVal <= minVal) {
    return null;
  }
  return (minVal, maxVal);
}

/// Formats illuminance values with thousand separators (e.g. `1,450`).
String formatLuxValue(double lux) {
  final rounded = lux.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    final posFromRight = rounded.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(rounded[i]);
  }
  return buffer.toString();
}

/// Formats a numeric value cleanly for a [DetailChartMetric].
String formatMetricValue(double value, DetailChartMetric metric) {
  if (metric == DetailChartMetric.illuminance) {
    return '${formatLuxValue(value)} ${metric.unit}';
  }
  final text = value.toStringAsFixed(metric.decimals);
  return metric.unit == '%' ? '$text%' : '$text ${metric.unit}';
}

/// Formats a compact relative age string (e.g. `Just now`, `2m ago`, `3h ago`).
String formatRelativeAge(DateTime? timestamp, {DateTime? now}) {
  if (timestamp == null) {
    return 'Not synced';
  }
  final diff = (now ?? DateTime.now()).difference(timestamp);
  if (diff.isNegative || diff.inMinutes < 1) {
    return 'Just now';
  }
  if (diff.inHours < 1) {
    return '${diff.inMinutes}m ago';
  }
  if (diff.inDays < 1) {
    return '${diff.inHours}h ago';
  }
  return '${diff.inDays}d ago';
}

/// Title + actionable description for the bottom insight card on Plant Details.
({String title, String body, bool isWarning}) buildConditionInsight({
  required PlantProfile? plant,
  required CachedPlantState? state,
  required StreakSummary? streaks,
}) {
  if (state == null) {
    return (
      title: 'Awaiting Sensor Telemetry',
      body: 'Connect your SOILSENS-V5W sensor to stream live soil moisture, temperature, humidity, and light data.',
      isWarning: false,
    );
  }

  final moistureStatus = plant != null
      ? evaluateMetricRange(
          state.soilMoisture,
          plant.minSoilMoist,
          plant.maxSoilMoist,
        )
      : MetricRangeStatus.unknown;

  if (moistureStatus == MetricRangeStatus.low) {
    return (
      title: 'Watering Recommended',
      body:
          'Soil moisture dropped to ${state.soilMoisture.round()}% (optimal ${plant!.minSoilMoist.round()}–${plant.maxSoilMoist.round()}%). Water gently until substrate is evenly moist.',
      isWarning: true,
    );
  }

  if (moistureStatus == MetricRangeStatus.high) {
    return (
      title: 'High Substrate Moisture',
      body:
          'Soil moisture is ${state.soilMoisture.round()}%, above the recommended ${plant!.maxSoilMoist.round()}% upper bound. Allow topsoil to dry before watering again.',
      isWarning: true,
    );
  }

  final tempStatus = plant != null
      ? evaluateMetricRange(state.temperature, plant.minTemp, plant.maxTemp)
      : MetricRangeStatus.unknown;

  if (tempStatus == MetricRangeStatus.low ||
      tempStatus == MetricRangeStatus.high) {
    final direction = tempStatus == MetricRangeStatus.low ? 'below' : 'above';
    return (
      title: 'Temperature Out of Range',
      body:
          'Ambient temperature is ${state.temperature.toStringAsFixed(1)} °C, $direction the ideal ${plant!.minTemp.round()}–${plant.maxTemp.round()} °C band.',
      isWarning: true,
    );
  }

  final humidityStatus = plant != null && state.airHumidity > 0
      ? evaluateMetricRange(
          state.airHumidity,
          plant.minEnvHumid,
          plant.maxEnvHumid,
        )
      : MetricRangeStatus.unknown;

  if (humidityStatus == MetricRangeStatus.low) {
    return (
      title: 'Low Air Humidity',
      body:
          'Air humidity is ${state.airHumidity.round()}%, below the recommended ${plant!.minEnvHumid.round()}–${plant.maxEnvHumid.round()}% OpenPlantbook range. Consider misting or a humidity tray.',
      isWarning: true,
    );
  }

  if (humidityStatus == MetricRangeStatus.high) {
    return (
      title: 'High Air Humidity',
      body:
          'Air humidity is ${state.airHumidity.round()}%, above the recommended ${plant!.maxEnvHumid.round()}% upper bound. Improve airflow around the foliage.',
      isWarning: true,
    );
  }

  final dliStatus = plant != null && state.dli > 0
      ? evaluateMetricRange(state.dli, plant.minDli, plant.maxDli)
      : MetricRangeStatus.unknown;

  if (dliStatus == MetricRangeStatus.low) {
    return (
      title: 'Insufficient Daily Light',
      body:
          'Daily light integral is ${state.dli.toStringAsFixed(1)} mol/m²/d (ideal ${plant!.minDli.toStringAsFixed(1)}–${plant.maxDli.toStringAsFixed(1)}). Move closer to a brighter window.',
      isWarning: true,
    );
  }

  if (dliStatus == MetricRangeStatus.high) {
    return (
      title: 'Excessive Light Exposure',
      body:
          'Daily light integral reached ${state.dli.toStringAsFixed(1)} mol/m²/d, above the ${plant!.maxDli.toStringAsFixed(1)} limit. Filter direct midday sun to avoid leaf scorch.',
      isWarning: true,
    );
  }

  final streakLine = streaks != null && streaks.currentStreak > 0
      ? ' Maintaining a ${streaks.currentStreak}-day healthy streak (${streaks.healthScorePercent}% recent vigor).'
      : '';

  return (
    title: 'Thriving Root Conditions',
    body:
        'Moisture (${state.soilMoisture.round()}%) and microclimate readings are steady inside optimal OpenPlantbook thresholds.$streakLine',
    isWarning: false,
  );
}
