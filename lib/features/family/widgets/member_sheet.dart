import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/features/location/models/stay.dart';
import 'package:greencircle/core/theme/app_colors.dart';

/// Контент нижней панели.
/// Пока участник выбран, панель никогда не пустая:
/// в свёрнутом состоянии показывает компактную шапку,
/// в раскрытом — карточку с таймлайном истории
/// и кнопкой перехода к большой карте.
///
/// Контент НЕ прокручивается сам — скроллит внешний
/// CustomScrollView панели, поэтому никаких вложенных
/// списков и Expanded здесь нет.
class MemberSheetContent extends StatelessWidget {
  const MemberSheetContent({
    super.key,
    required this.repository,
    required this.isPlacingZone,
    required this.openMemberIndex,
    required this.selectedMemberIndex,
    required this.memberPoint,
    required this.onSelectMember,
    this.historyPoints = const [],
    this.stays = const [],
  });

  final FamilyRepository repository;
  final bool isPlacingZone;

  /// Полностью раскрытая карточка (вторая ступень и выше)
  final int? openMemberIndex;

  /// Выбранный участник — шапка видна даже на свернутой панели
  final int? selectedMemberIndex;

  final LatLng? memberPoint;
  final void Function(int index)? onSelectMember;

  /// История участника за день, от старых к новым
  final List<HistoryPoint> historyPoints;

  /// Места, где участник стоял от 5 минут — для меток на большой карте
  final List<Stay> stays;

  @override
  Widget build(BuildContext context) {
    if (isPlacingZone) {
      return _buildHint('Коснись карты, чтобы поставить зону');
    }

    final openIndex = openMemberIndex;
    if (openIndex != null && openIndex < repository.members.length) {
      return _buildMemberCard(
          context, repository.members[openIndex], openIndex);
    }

    final collapsedIndex = selectedMemberIndex;
    if (collapsedIndex != null && collapsedIndex < repository.members.length) {
      return _buildCollapsedHeader(
        repository.members[collapsedIndex],
        collapsedIndex,
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildCollapsedHeader(Member member, int index) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.mint, width: 1.5),
            ),
            child: Text(
              member.initials,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ),
          _buildBattery(member.battery),
          const SizedBox(width: 8),
          const Icon(
            Icons.expand_less,
            color: AppColors.darkGray,
          ),
        ],
      ),
    );
  }

  Widget _buildMemberCard(BuildContext context, Member member, int index) {
    final spans = _groupedHistory.reversed.toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.mint.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.mint, width: 1.5),
                ),
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  member.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
              _buildBattery(member.battery),
            ],
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openHistoryMap(context, member),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.mint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.map_outlined, size: 20),
              label: const Text(
                'Открыть карту',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          if (spans.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Точек пока нет — подвигайся, история запишется сама',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.darkGray,
                ),
              ),
            )
          else
            for (var i = 0; i < spans.length; i++)
              _buildTimelineItem(spans[i], isLast: i == spans.length - 1),
        ],
      ),
    );
  }

  /// Подряд идущие точки с одинаковым адресом
  /// схлопываются в один интервал «с … до …»
  List<_HistorySpan> get _groupedHistory {
    final spans = <_HistorySpan>[];

    for (final item in historyPoints) {
      final address = item.address;

      if (address == null || address.isEmpty) {
        spans.add(_HistorySpan(item, item));
        continue;
      }

      final last = spans.isNotEmpty ? spans.last : null;
      if (last != null && last.address == address) {
        last.end = item;
      } else {
        spans.add(_HistorySpan(item, item));
      }
    }

    return spans;
  }

  Widget _buildTimelineItem(_HistorySpan span, {required bool isLast}) {
    final timeText = span.start.timestamp == span.end.timestamp
        ? _formatTime(span.start.timestamp)
        : '${_formatTime(span.start.timestamp)} – ${_formatTime(span.end.timestamp)}';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(top: 3),
                decoration: const BoxDecoration(
                  color: AppColors.mint,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: AppColors.mint.withValues(alpha: 0.3),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timeText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGray,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    span.address,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.primaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void _openHistoryMap(BuildContext context, Member member) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MemberHistoryMapScreen(
          memberName: member.name,
          currentPoint: memberPoint,
          history: historyPoints,
          stays: stays,
        ),
      ),
    );
  }

  Widget _buildBattery(int level) {
    final IconData icon;
    final Color color;

    if (level >= 50) {
      icon = Icons.battery_full;
      color = AppColors.mint;
    } else if (level >= 20) {
      icon = Icons.battery_4_bar;
      color = Colors.orange;
    } else {
      icon = Icons.battery_1_bar;
      color = AppColors.danger;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        Text(
          '$level%',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildHint(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.darkGray,
        ),
      ),
    );
  }
}

/// Один интервал истории: от точки старта до точки конца
/// с одинаковым адресом
class _HistorySpan {
  _HistorySpan(this.start, this.end);

  final HistoryPoint start;
  HistoryPoint end;

  String get address => start.address ?? 'Адрес уточняется';
}

/// Кластер точек истории в пределах радиуса — место долгого пребывания
class _StayCluster {
  double latSum = 0;
  double lonSum = 0;
  int count = 0;
  DateTime? start;
  DateTime? end;

  void add(HistoryPoint item) {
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

/// Большая карта с историей: маршрут за день и кругляшки на местах,
/// где участник стоял долго. Места вычисляются из самой истории —
/// соседние точки в пределах 50 метров и дольше 5 минут,
/// так метки появляются даже без staysForDay
class _MemberHistoryMapScreen extends StatelessWidget {
  const _MemberHistoryMapScreen({
    required this.memberName,
    required this.currentPoint,
    required this.history,
    required this.stays,
  });

  final String memberName;
  final LatLng? currentPoint;
  final List<HistoryPoint> history;

  /// Стоянки из репозитория — запасной источник меток
  final List<Stay> stays;

  List<LatLng> get _trackPoints => [
    for (final p in history) p.point,
  ];

  /// Группируем подряд идущие точки: пока соседние в пределах 50 метров —
  /// одна стоянка. Оставляем только кластеры дольше 5 минут
  List<_StayCluster> _buildClusters() {
    const clusterRadius = 50.0; // метров
    const minDuration = Duration(minutes: 5);

    final distance = const Distance();
    final clusters = <_StayCluster>[];

    _StayCluster? current;
    for (final item in history) {
      if (current == null) {
        current = _StayCluster()..add(item);
        continue;
      }

      final drift = distance(current.center, item.point);
      if (drift <= clusterRadius) {
        current.add(item);
      } else {
        if (current.duration >= minDuration) {
          clusters.add(current);
        }
        current = _StayCluster()..add(item);
      }
    }
    if (current != null && current.duration >= minDuration) {
      clusters.add(current);
    }

    return clusters;
  }

  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Длительность пребывания: «45 мин», «2 ч 10 мин»
  String _formatDuration(Duration duration) {
    final total = duration.inMinutes;
    if (total < 60) {
      return '$total мин';
    }
    final hours = total ~/ 60;
    final minutes = total % 60;
    return minutes == 0 ? '$hours ч' : '$hours ч $minutes мин';
  }

  /// Метка места долгого пребывания: иконка + плашка с длительностью
  Widget _buildStayMarker(String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primaryText,
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.location_on_outlined,
            size: 14,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            border: Border.all(color: AppColors.lightGray, width: 1),
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 4),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasTrack = _trackPoints.length > 1;

    final clusters = _buildClusters();
    final showClusterMarkers = clusters.isNotEmpty;

    final center = currentPoint ??
        (_trackPoints.isNotEmpty
            ? _trackPoints.first
            : (stays.isNotEmpty
            ? stays.first.point
            : const LatLng(59.9343, 30.3351)));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        title: Text(
          'История: $memberName',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.primaryText),
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: center,
          initialZoom: 15,
          initialCameraFit: hasTrack
              ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(_trackPoints),
            padding: const EdgeInsets.all(48),
          )
              : null,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.green_circle',
          ),
          PolylineLayer(
            polylines: [
              if (hasTrack)
                Polyline(
                  points: _trackPoints,
                  strokeWidth: 5,
                  color: AppColors.mint,
                ),
            ],
          ),
          MarkerLayer(
            markers: [
              if (showClusterMarkers)
                for (final cluster in clusters)
                  Marker(
                    point: cluster.center,
                    width: 130,
                    height: 46,
                    alignment: Alignment.center,
                    child: _buildStayMarker(
                      '${_formatDuration(cluster.duration)} · '
                          '${_formatTime(cluster.start!)}',
                    ),
                  ),

              if (!showClusterMarkers)
                for (final stay in stays)
                  Marker(
                    point: stay.point,
                    width: 130,
                    height: 46,
                    alignment: Alignment.center,
                    child: _buildStayMarker(
                      '${_formatDuration(stay.end.difference(stay.start))} · '
                          '${_formatTime(stay.start)}',
                    ),
                  ),

              // Текущая позиция
              if (currentPoint != null)
                Marker(
                  point: currentPoint!,
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 6),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
