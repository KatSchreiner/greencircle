import 'dart:math';

import 'package:latlong2/latlong.dart';

import '../../../../core/utils/geo.dart';
import '../../family/models/member.dart';

/// Временная заглушка до подключения бэкенда: участники «гуляют»
/// в радиусе 300 м от стартовой точки. При появлении realtime-канала
/// файл просто удаляется, а FamilyRepository переключается на стрим.
class MockMovementService {
  final Random _random = Random();
  final Map<String, LatLng> _anchors = {};

  void simulate(List<Member> members) {
    for (final member in members) {
      final point = member.point;
      if (point == null) continue;

      final anchor = _anchors.putIfAbsent(member.id, () => point);

      final angle = _random.nextDouble() * 2 * pi;
      final step = 5.0 + _random.nextDouble() * 10.0;

      final dLat = step / 111320.0 * cos(angle);
      final dLng =
          step / (111320.0 * cos(point.latitude * pi / 180)) * sin(angle);

      final candidate = LatLng(point.latitude + dLat, point.longitude + dLng);

      if (distanceMeters(anchor, candidate) > 300) {
        member.point = LatLng(
          point.latitude + (anchor.latitude - point.latitude) * 0.1,
          point.longitude + (anchor.longitude - point.longitude) * 0.1,
        );
      } else {
        member.point = candidate;
      }
    }
  }
}
