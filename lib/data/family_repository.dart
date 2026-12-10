import 'dart:convert';
import 'dart:math';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Member {
  Member({
    required this.id,
    required this.name,
    required this.initials,
    required this.isChild,
    required this.battery,
    required this.address,
    required this.point,
  });

  final String id;
  final String name;
  final String initials;
  final bool isChild;
  final int battery;
  final String address;

  // Не финальное: позиция мок-участников обновляется генератором движения
  LatLng? point;
}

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

/// Мок-реализация: участники — в памяти с генератором движения,
/// зоны — в локальном хранилище. Когда появится бэкенд, мок-движение
/// заменится подпиской на realtime-канал — интерфейс останется тем же.
class FamilyRepository {
  static const _zonesKey = 'safe_zones';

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

  final List<SafeZone> _zones = [];

  final Random _random = Random();

  // Стартовые точки участников: от них отсчитываем допустимый «радиус гуляния»
  final Map<String, LatLng> _anchors = {};

  int _nextZoneId = 0;

  List<Member> get members => List.unmodifiable(_members);

  List<SafeZone> get zones => List.unmodifiable(_zones);

  /// Загружает сохранённые зоны. Вызвать один раз при старте экрана.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final raw = prefs.getString(_zonesKey);
    if (raw == null) {
      return;
    }

    try {
      final list = jsonDecode(raw) as List<dynamic>;

      _zones
        ..clear()
        ..addAll([
          for (final item in list)
            SafeZone.fromJson(item as Map<String, dynamic>),
        ]);

      final maxId = _zones.fold(0, (acc, zone) {
        final match = RegExp(r'(\d+)$').firstMatch(zone.id);
        final value = match == null ? 0 : int.parse(match.group(1)!);
        return value > acc ? value : acc;
      });
      _nextZoneId = maxId + 1;
    } catch (_) {
      // Повреждённые данные игнорируем и начинаем с пустого списка
      _zones.clear();
    }
  }

  SafeZone addZone(String name, LatLng center, int radiusMeters) {
    final zone = SafeZone(
      id: 'zone_${_nextZoneId++}',
      name: name.isEmpty ? 'Зона' : name,
      center: center,
      radiusMeters: radiusMeters,
    );
    _zones.add(zone);
    _saveZones();
    return zone;
  }

  /// Обновляет название и радиус зоны. Центр не меняется —
  /// чтобы передвинуть зону, проще удалить и создать заново.
  SafeZone updateZone(String id, {String? name, int? radiusMeters}) {
    final index = _zones.indexWhere((zone) => zone.id == id);
    final old = _zones[index];

    final updated = SafeZone(
      id: old.id,
      center: old.center,
      name: (name == null || name.isEmpty) ? old.name : name,
      radiusMeters: radiusMeters ?? old.radiusMeters,
    );

    _zones[index] = updated;
    _saveZones();
    return updated;
  }

  void removeZone(String id) {
    _zones.removeWhere((zone) => zone.id == id);
    _saveZones();
  }

  Future<void> _saveZones() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _zonesKey,
      jsonEncode([for (final zone in _zones) zone.toJson()]),
    );
  }

  /// Один шаг мок-движения: каждый участник с геопозицией сдвигается
  /// на 5–15 м в случайную сторону, но не дальше 300 м от своей
  /// стартовой точки — «гуляет» вокруг района, а не уезжает в другой город.
  void simulateMovement() {
    for (final member in _members) {
      final point = member.point;
      if (point == null) {
        continue;
      }

      final anchor = _anchors.putIfAbsent(member.id, () => point);

      final angle = _random.nextDouble() * 2 * pi;
      final step = 5.0 + _random.nextDouble() * 10.0;

      final dLat = step / 111320.0 * cos(angle);
      final dLng =
          step / (111320.0 * cos(point.latitude * pi / 180)) * sin(angle);

      final candidate = LatLng(point.latitude + dLat, point.longitude + dLng);

      if (const Distance().as(LengthUnit.Meter, anchor, candidate) > 300) {
        // Ушли слишком далеко — делаем шаг обратно к стартовой точке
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
