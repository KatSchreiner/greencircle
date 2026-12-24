import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/geo.dart';
import '../models/history_point.dart';
import '../models/stay.dart';
import 'safe_zone_repository.dart';

class LocationHistoryRepository extends ChangeNotifier {
  static const _key = 'location_history';

  /// Предохранитель от аномалии: основной ретеншн — по времени.
  /// 2000 точек при heartbeat раз в минуту — больше суток,
  /// значит «Вчера» доживает до вечера гарантированно
  static const _historyLimit = 2000;

  /// Сколько дней хранить историю
  static const _retention = Duration(days: 7);

  final SafeZoneRepository _zones;
  LocationHistoryRepository(this._zones);

  final Geocoding _geocoding = Geocoding();

  final List<HistoryPoint> _history = [];

  /// Очередь геокодинга: запросы идут строго по одному.
  /// Параллельный шквал вызовов placemarkFromCoordinates
  /// геокодер и ОС-сервис не любят — часть может отвалиться молча
  Future<void> _geocodeQueue = Future.value();

  Timer? _saveDebounce;

  List<HistoryPoint> get history => List.unmodifiable(_history);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _history
          ..clear()
          ..addAll([
            for (final item in list)
              HistoryPoint.fromJson(item as Map<String, dynamic>),
          ]);
      } catch (_) {
        _history.clear();
      }
    }

    _pruneOld();

    for (final item in _history) {
      if (item.address == null) {
        _enqueueGeocode(item);
      }
    }
  }

  /// Вызывается из стрима геолокации — сам стрим уже прорежен
  /// по расстоянию (distanceFilter: 10).
  void addPoint(LatLng point) {
    final entry = HistoryPoint(point: point, timestamp: DateTime.now());
    _history.add(entry);

    if (_history.length > _historyLimit) {
      _history.removeRange(0, _history.length - _historyLimit);
    }
    _pruneOld();
    _scheduleSave();
    notifyListeners();

    _enqueueGeocode(entry);
  }

  /// Удаляем точки старше срока хранения.
  /// Вызывается при загрузке и после каждой новой точки —
  /// список всегда остаётся в пределах 7 дней
  void _pruneOld() {
    final cutoff = DateTime.now().subtract(_retention);
    _history.removeWhere((item) => item.timestamp.isBefore(cutoff));
  }

  /// Сохраняем не на каждую точку, а с дебаунсом:
  /// последняя точка за 5 секунд до убитого приложения
  /// потеряется — для трекера это приемлемая цена
  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(seconds: 5), _saveNow);
  }

  Future<void> _saveNow() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final item in _history) item.toJson()]),
    );
  }

  void _enqueueGeocode(HistoryPoint entry) {
    _geocodeQueue = _geocodeQueue.then((_) => _resolveAddress(entry));
  }

  Future<void> _resolveAddress(HistoryPoint entry) async {
    if (entry.address != null) return;

    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        entry.point.latitude,
        entry.point.longitude,
      );
      final address =
      _formatPlacemark(placemarks.isEmpty ? null : placemarks.first);

      if (address == null || entry.address != null) return;

      entry.address = address;
      notifyListeners();
    } catch (_) {
    }
  }

  /// Улица, дом — или город, если улицу понять не удалось
  String? _formatPlacemark(Placemark? place) {
    if (place == null) return null;

    final street = (place.street ?? '').isNotEmpty
        ? place.street!
        : (place.thoroughfare ?? '');
    final house = place.subThoroughfare ?? '';

    if (street.isNotEmpty) {
      return house.isEmpty ? street : '$street, $house';
    }

    final locality = place.locality ?? '';
    return locality.isEmpty ? null : locality;
  }

  List<HistoryPoint> historyForDay(DateTime day) {
    return [
      for (final item in _history)
        if (item.timestamp.year == day.year &&
            item.timestamp.month == day.month &&
            item.timestamp.day == day.day)
          item,
    ];
  }

  /// Подряд идущие точки не дальше 100 м, стояние от 5 минут.
  List<Stay> staysForDay(DateTime day) {
    final points = historyForDay(day);
    final stays = <Stay>[];
    var segmentStart = 0;

    for (var i = 1; i <= points.length; i++) {
      final isBoundary = i == points.length ||
          distanceMeters(points[i - 1].point, points[i].point) > 100;

      if (!isBoundary) continue;

      final segment = points.sublist(segmentStart, i);
      final duration =
      segment.last.timestamp.difference(segment.first.timestamp);

      if (duration >= const Duration(minutes: 5)) {
        final center = segment[segment.length ~/ 2].point;
        stays.add(Stay(
          start: segment.first.timestamp,
          end: segment.last.timestamp,
          point: center,
          zoneName: _zones.zoneNameFor(center),
        ));
      }
      segmentStart = i;
    }
    return stays;
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    super.dispose();
  }
}
