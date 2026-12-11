import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/geo.dart';
import '../models/history_point.dart';
import '../models/stay.dart';
import 'safe_zone_repository.dart';

class LocationHistoryRepository {
  static const _key = 'location_history';

  static const _historyLimit = 500;

  final SafeZoneRepository _zones;
  LocationHistoryRepository(this._zones);

  final List<HistoryPoint> _history = [];

  List<HistoryPoint> get history => List.unmodifiable(_history);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;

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

  /// Вызывается из стрима геолокации — сам стрим уже прорежен
  /// по расстоянию (distanceFilter: 10).
  void addPoint(LatLng point) {
    _history.add(HistoryPoint(point: point, timestamp: DateTime.now()));

    if (_history.length > _historyLimit) {
      _history.removeRange(0, _history.length - _historyLimit);
    }
    _save();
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

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final item in _history) item.toJson()]),
    );
  }
}
