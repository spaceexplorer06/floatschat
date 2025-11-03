import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';

// Enum to define the type of visualization
enum VizType {
  profile,
  map,
  message,
  empty,
}

// A class to hold the data for our visualizations
@immutable
class VizData {
  final VizType type;
  final List<FlSpot> spots;
  final String message;

  const VizData({
    required this.type,
    this.spots = const [],
    this.message = '',
  });

  // Named constructors for convenience
  const VizData.empty()
      : type = VizType.empty,
        spots = const [],
        message = '';

  const VizData.message(this.message)
      : type = VizType.message,
        spots = const [];

  // Factory to create VizData from JSON from the backend
  factory VizData.fromJson(Map<String, dynamic> json) {
    final typeString = json['type'] as String?;
    final data = json['data'];

    switch (typeString) {
      case 'profile':
        final spots = (data as List)
            .map((point) => FlSpot(
                  (point[0] as num).toDouble(), // Value (e.g., Salinity)
                  (point[1] as num).toDouble(), // Depth/Pressure
                ))
            .toList();
        return VizData(type: VizType.profile, spots: spots);
      case 'map':
        final spots = (data as List)
            .map((point) => FlSpot(
                  (point[0] as num).toDouble(), // Longitude
                  (point[1] as num).toDouble(), // Latitude
                ))
            .toList();
        return VizData(type: VizType.map, spots: spots);
      case 'message':
        return VizData.message(data as String);
      default:
        return VizData.message("Error: Unknown data type from server.");
    }
  }
}