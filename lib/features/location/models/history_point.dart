import 'package:latlong2/latlong.dart';

class HistoryPoint {
  const HistoryPoint({
    required this.point,
    required this.timestamp,
  });

  final LatLng point;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
    'lat': point.latitude,
    'lng': point.longitude,
    'ts': timestamp.millisecondsSinceEpoch,
  };

  factory HistoryPoint.fromJson(Map<String, dynamic> json) => HistoryPoint(
    point: LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
    timestamp: DateTime.fromMillisecondsSinceEpoch(json['ts'] as int),
  );
}