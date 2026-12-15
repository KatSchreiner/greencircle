import 'package:latlong2/latlong.dart';

class HistoryPoint {
  const HistoryPoint({
    required this.point,
    required this.timestamp,
    this.address,
  });

  final LatLng point;
  final DateTime timestamp;

  /// Название места или зоны. Заполняется, когда появится геокодер
  /// или бэкенд; пока список показывает время и попадание в зоны
  final String? address;

  Map<String, dynamic> toJson() => {
    'lat': point.latitude,
    'lng': point.longitude,
    'ts': timestamp.millisecondsSinceEpoch,
    if (address != null) 'address': address,
  };

  factory HistoryPoint.fromJson(Map<String, dynamic> json) => HistoryPoint(
    point: LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
    timestamp: DateTime.fromMillisecondsSinceEpoch(json['ts'] as int),
    address: json['address'] as String?,
  );
}
