import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/history_point.dart';

/// Единые правила «что считать местом» — одни и те же для нижней панели,
/// большой карты и репозитория стоянок. Раньше эти константы жили
/// в трёх копиях; поменяешь порог здесь — поменяется везде
class LocationTimelineService {
  /// Радиус для группировки истории в панели: подряд идущие точки
  /// не дальше этого расстояния от НАЧАЛА места — одно место
  static const placeRadius = 100.0;

  /// Радиус для кластеров на большой карте — строже панельного,
  /// чтобы метки мест не расползались по двору
  static const clusterRadius = 50.0;

  /// Минимальная длительность «настоящего» места: короче — шум,
  /// светофоры и очереди в историю не попадают
  static const minStayDuration = Duration(minutes: 5);

  final Distance _distance = const Distance();

  /// Места из истории: подряд идущие точки в пределах placeRadius
  /// от ПЕРВОЙ точки. Якорь — начало места: как только участник ушёл
  /// дальше радиуса от него, место заканчивается. Так дорога
  /// и переезд не «затягивают» старую запись в новый адрес
  List<HistorySpan> spans(List<HistoryPoint> points) {
    final spans = <HistorySpan>[];

    for (final item in points) {
      final last = spans.isNotEmpty ? spans.last : null;
      if (last != null &&
          _distance(last.start.point, item.point) <= placeRadius) {
        last.add(item);
      } else {
        spans.add(HistorySpan(item));
      }
    }

    return spans;
  }

  /// Кластеры для большой карты: та же якорная логика, но радиус строже,
  /// кластеры с близкими центрами сливаются (отошёл на 30 м и вернулся —
  /// одно место), а текущая позиция продлевает последний кластер —
  /// метка «я здесь уже N минут» появляется, даже если геолокатор молчит
  List<StayCluster> clusters(
      List<HistoryPoint> history, {
        LatLng? currentPoint,
      }) {
    final clusters = <StayCluster>[];

    StayCluster? current;
    for (final item in history) {
      if (current == null) {
        current = StayCluster()..add(item);
        continue;
      }

      // Якорь — первая точка кластера: ушла дальше радиуса —
      // кластер закончился
      final drift = _distance(current.items.first.point, item.point);
      if (drift <= clusterRadius) {
        current.add(item);
      } else {
        if (current.duration >= minStayDuration) {
          clusters.add(current);
        }
        current = StayCluster()..add(item);
      }
    }
    if (current != null && current.duration >= minStayDuration) {
      clusters.add(current);
    }

    // Стоим на месте прямо сейчас: последний кластер продлеваем
    // до текущего момента, даже если новых точек ещё не было
    if (currentPoint != null && clusters.isNotEmpty) {
      final last = clusters.last;
      if (_distance(last.items.first.point, currentPoint) <= clusterRadius) {
        last.add(HistoryPoint(point: currentPoint, timestamp: DateTime.now()));
      }
    }

    // Кластеры с центрами ближе радиуса — одно и то же место,
    // сливаем, иначе плашки налезают друг на друга
    final merged = <StayCluster>[];
    for (final cluster in clusters) {
      if (merged.isNotEmpty &&
          _distance(merged.last.center, cluster.center) <= clusterRadius) {
        for (final item in cluster.items) {
          merged.last.add(item);
        }
      } else {
        merged.add(cluster);
      }
    }

    merged.removeWhere((c) => c.duration < minStayDuration);
    return merged;
  }
}

/// Место пребывания: подряд идущие точки в пределах радиуса.
/// Хранит все свои точки — адрес берёт из самой свежей, у которой он есть
class HistorySpan {
  HistorySpan(HistoryPoint first) {
    add(first);
  }

  final List<HistoryPoint> items = [];

  double latSum = 0;
  double lonSum = 0;

  void add(HistoryPoint item) {
    items.add(item);
    latSum += item.point.latitude;
    lonSum += item.point.longitude;
  }

  HistoryPoint get start => items.first;
  HistoryPoint get end => items.last;

  LatLng get center => LatLng(latSum / items.length, lonSum / items.length);

  Duration get duration => end.timestamp.difference(start.timestamp);

  /// Самый свежий известный адрес среди точек места.
  /// Если место чуть «ползло» в пределах радиуса,
  /// карточка покажет актуальный адрес, а не первоначальный
  String get address {
    for (final item in items.reversed) {
      final value = item.address;
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return 'Адрес уточняется';
  }
}

/// Кластер точек истории в пределах радиуса — место долгого пребывания
/// на карте. Хранит все свои точки, чтобы соседние кластеры
/// одного места можно было слить в один
class StayCluster {
  final List<HistoryPoint> items = [];

  double latSum = 0;
  double lonSum = 0;
  int count = 0;
  DateTime? start;
  DateTime? end;

  void add(HistoryPoint item) {
    items.add(item);
    latSum += item.point.latitude;
    lonSum += item.point.longitude;
    count++;
    if (start == null || item.timestamp.isBefore(start!)) {
      start = item.timestamp;
    }
    if (end == null || item.timestamp.isAfter(end!)) {
      end = item.timestamp;
    }
  }

  LatLng get center => LatLng(latSum / count, lonSum / count);

  Duration get duration =>
      start == null || end == null ? Duration.zero : end!.difference(start!);
}