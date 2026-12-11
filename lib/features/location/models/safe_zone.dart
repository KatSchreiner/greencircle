import 'package:latlong2/latlong.dart';

class SafeZone {
  const SafeZone({
    required this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
  });

  final String id;
  final String name;
  final LatLng center;
  final int radiusMeters;

  bool contains(LatLng point) {
    return const Distance().as(LengthUnit.Meter, center, point) <= radiusMeters;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': center.latitude,
    'lng': center.longitude,
    'radius': radiusMeters,
  };

  factory SafeZone.fromJson(Map<String, dynamic> json) => SafeZone(
    id: json['id'] as String,
    name: json['name'] as String,
    center: LatLng(
      (json['lat'] as num).toDouble(),
      (json['lng'] as num).toDouble(),
    ),
    radiusMeters: (json['radius'] as num).toInt(),
  );
}