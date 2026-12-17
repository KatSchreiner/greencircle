import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/features/location/models/safe_zone.dart';
import 'package:greencircle/features/location/models/stay.dart';
import 'package:greencircle/features/location/repositories/location_history_repository.dart';
import 'package:greencircle/features/location/repositories/safe_zone_repository.dart';
import 'package:greencircle/features/location/services/mock_movement_service.dart';

import '../models/member.dart';

/// Фасад над зонами, историей и мок-движением.
/// Публичный API совпадает с прежним — экраны меняют только импорт.
class FamilyRepository {
  final SafeZoneRepository _zones = SafeZoneRepository();

  // late final: инициализируется после _zones, потому что зависит от него
  late final LocationHistoryRepository _history =
  LocationHistoryRepository(_zones);

  final MockMovementService _movement = MockMovementService();

  final List<Member> _members = [
    Member(
      id: 'self',
      name: 'Ты',
      initials: 'Я',
      isChild: false,
      battery: 87,
      address: 'Невский проспект, 28',
      point: null,
    ),
    Member(
      id: 'mom',
      name: 'Мама',
      initials: 'М',
      isChild: false,
      battery: 68,
      address: 'ул. Некрасова, 14',
      point: LatLng(59.9343, 30.3351),
    ),
    Member(
      id: 'dad',
      name: 'Папа',
      initials: 'П',
      isChild: false,
      battery: 23,
      address: 'Синоперская набережная, 72',
      point: LatLng(59.9390, 30.3158),
    ),
    Member(
      id: 'sasha',
      name: 'Саша',
      initials: 'С',
      isChild: true,
      battery: 41,
      address: 'ул. Достоевского, 3',
      point: LatLng(59.9410, 30.3300),
    ),
  ];

  List<Member> get members => List.unmodifiable(_members);
  List<SafeZone> get zones => _zones.zones;
  List<HistoryPoint> get history => _history.history;

  LocationHistoryRepository get historyRepository => _history;
  SafeZoneRepository get zoneRepository => _zones;


  Future<void> load() async {
    await _zones.load();
    await _history.load();
  }

  SafeZone addZone(String name, LatLng center, int radiusMeters) =>
      _zones.add(name, center, radiusMeters);

  SafeZone updateZone(
      String id, {
        String? name,
        int? radiusMeters,
        LatLng? center,
      }) =>
      _zones.update(id,
          name: name, radiusMeters: radiusMeters, center: center)!;

  void removeZone(String id) => _zones.remove(id);

  void addHistoryPoint(LatLng point) => _history.addPoint(point);

  List<HistoryPoint> historyForDay(DateTime day) =>
      _history.historyForDay(day);

  List<Stay> staysForDay(DateTime day) => _history.staysForDay(day);

  String zoneNameFor(LatLng point) => _zones.zoneNameFor(point);

  void simulateMovement() => _movement.simulate(_members);
}
