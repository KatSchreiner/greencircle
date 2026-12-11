import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';
import '../models/safe_zone.dart';

class SafeZoneRepository {
  static const _key = 'safe_zones';

  final List<SafeZone> _zones = [];
  int _nextZoneId = 0;

  List<SafeZone> get zones => List.unmodifiable(_zones);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _zones
        ..clear()
        ..addAll([
          for (final item in list) SafeZone.fromJson(item as Map<String, dynamic>),
        ]);

      final maxId = _zones.fold(0, (acc, zone) {
        final match = RegExp(r'(\d+)$').firstMatch(zone.id);
        final value = match == null ? 0 : int.parse(match.group(1)!);
        return value > acc ? value : acc;
      });
      _nextZoneId = maxId + 1;
    } catch (_) {
      _zones.clear(); // повреждённые данные игнорируем
    }
  }

  SafeZone add(String name, LatLng center, int radiusMeters) {
    final zone = SafeZone(
      id: 'zone_${_nextZoneId++}',
      name: name.isEmpty ? 'Зона' : name,
      center: center,
      radiusMeters: radiusMeters,
    );
    _zones.add(zone);
    _save();
    return zone;
  }

  /// Возвращает null, если зоны с таким id нет.
  SafeZone? update(String id, {String? name, int? radiusMeters, LatLng? center}) {
    final index = _zones.indexWhere((zone) => zone.id == id);
    if (index == -1) return null;

    final old = _zones[index];
    final updated = SafeZone(
      id: old.id,
      center: center ?? old.center,
      name: (name == null || name.isEmpty) ? old.name : name,
      radiusMeters: radiusMeters ?? old.radiusMeters,
    );

    _zones[index] = updated;
    _save();
    return updated;
  }

  void remove(String id) {
    _zones.removeWhere((zone) => zone.id == id);
    _save();
  }

  /// Название зоны, содержащей точку, или «в пути».
  String zoneNameFor(LatLng point) {
    for (final zone in _zones) {
      if (zone.contains(point)) return zone.name;
    }
    return 'в пути';
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final zone in _zones) zone.toJson()]),
    );
  }
}
