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

  // --- Свёрнутая панель: компактная шапка участника -------------------------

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
            color: AppColors.primaryText,
          ),
        ],
      ),
    );
  }

  // --- Карточка участника ---------------------------------------------------

  Widget _buildMemberCard(BuildContext context, Member member, int index) {
    // Свежие интервалы сверху
    final spans = _groupedHistory.reversed.toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Шапка: всегда видна, даже когда панель полураскрыта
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

          // Кнопка сразу после шапки: видна уже на первой ступени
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

          // Таймлайн: точка — время — адрес под ним — линия вниз
          if (spans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Точек пока нет — подвигайся, история запишется сама',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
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

      // Адрес ещё не подтянулся — не группируем,
      // чтобы не склеить разные места под «Адрес уточняется»
      if (address == null || address.isEmpty) {
        spans.add(_HistorySpan(item, item));
        continue;
      }

      final last = spans.isNotEmpty ? spans.last : null;
      if (last != null && last.address == address) {
        // Тот же адрес подряд — растягиваем интервал
        last.end = item;
      } else {
        spans.add(_HistorySpan(item, item));
      }
    }

    return spans;
  }

  // --- Таймлайн: точка + время сверху, адрес под ними, линия вниз -----------

  Widget _buildTimelineItem(_HistorySpan span, {required bool isLast}) {
    final timeText = span.start.timestamp == span.end.timestamp
        ? _formatTime(span.start.timestamp)
        : '${_formatTime(span.start.timestamp)} – ${_formatTime(span.end.timestamp)}';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Колонка точки и соединительной линии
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

          // Время и адрес
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timeText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey[600],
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
      color = Colors.redAccent;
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
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey[600],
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

/// Большая карта с историей: маршрут за день, метки мест
/// пребывания и текущая позиция. Список адресов остался
/// на панели — здесь только карта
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
  final List<Stay> stays;

  List<LatLng> get _trackPoints => [
    for (final p in history) p.point,
  ];

  @override
  Widget build(BuildContext context) {
    final hasTrack = _trackPoints.length > 1;
    final center = currentPoint ?? _trackPoints.first;

    return Scaffold(
      appBar: AppBar(
        title: Text('История: $memberName'),
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: center,
          initialZoom: 15,
          // При наличии маршрута — вписываем весь трек в экран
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
              // Места, где стоял дольше 5 минут
              for (final stay in stays)
                Marker(
                  point: stay.point,
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryText,
                        width: 2,
                      ),
                    ),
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
