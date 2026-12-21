import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/features/location/models/stay.dart';
import 'package:greencircle/core/theme/app_colors.dart';

/// Выбор дня в карточке истории
enum _DayTab { today, yesterday }

/// Контент нижней панели.
/// Пока участник выбран, панель никогда не пустая:
/// в свёрнутом состоянии показывает компактную шапку,
/// в раскрытом — карточку с последним переходом «Откуда → Куда»,
/// таймлайном истории и кнопкой перехода к большой карте.
///
/// История фильтруется по выбранному дню — «Сегодня» / «Вчера».
/// Контент НЕ прокручивается сам — скроллит внешний
/// CustomScrollView панели.
class MemberSheetContent extends StatefulWidget {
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

  /// История участника за всё время, от старых к новым.
  /// Фильтрацию по дню панель делает сама
  final List<HistoryPoint> historyPoints;

  /// Места, где участник стоял от 5 минут — для меток на большой карте
  final List<Stay> stays;

  @override
  State<MemberSheetContent> createState() => _MemberSheetContentState();
}

class _MemberSheetContentState extends State<MemberSheetContent> {
  _DayTab _selectedDay = _DayTab.today;

  FamilyRepository get repository => widget.repository;
  List<HistoryPoint> get historyPoints => widget.historyPoints;
  List<Stay> get stays => widget.stays;

  @override
  Widget build(BuildContext context) {
    if (widget.isPlacingZone) {
      return _buildHint('Коснись карты, чтобы поставить зону');
    }

    final openIndex = widget.openMemberIndex;
    if (openIndex != null && openIndex < repository.members.length) {
      return _buildMemberCard(
          context, repository.members[openIndex], openIndex);
    }

    final collapsedIndex = widget.selectedMemberIndex;
    if (collapsedIndex != null && collapsedIndex < repository.members.length) {
      return _buildCollapsedHeader(
        repository.members[collapsedIndex],
        collapsedIndex,
      );
    }

    return const SizedBox.shrink();
  }

  // --- Фильтрация по дню ----------------------------------------------------

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime get _selectedDate {
    final now = DateTime.now();
    return switch (_selectedDay) {
      _DayTab.today => now,
      _DayTab.yesterday => now.subtract(const Duration(days: 1)),
    };
  }

  /// Точки выбранного дня, от старых к новым
  List<HistoryPoint> get _dayPoints {
    final day = _selectedDate;
    return [
      for (final item in historyPoints)
        if (_isSameDay(item.timestamp, day)) item,
    ];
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
            color: AppColors.darkGray,
          ),
        ],
      ),
    );
  }

  // --- Карточка участника ---------------------------------------------------

  Widget _buildMemberCard(BuildContext context, Member member, int index) {
    // Свежие интервалы сверху
    final spans = _groupedHistory(_dayPoints).reversed.toList();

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

          // Последний переход: откуда → где сейчас
          ...switch (_lastMove) {
            null => [],
            final move => [
              const SizedBox(height: 8),
              _buildMoveCard(move),
            ],
          },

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

          // Переключатель дня: Сегодня / Вчера
          Row(
            children: [
              _buildDayChip('Сегодня', _DayTab.today),
              const SizedBox(width: 8),
              _buildDayChip('Вчера', _DayTab.yesterday),
            ],
          ),

          const SizedBox(height: 12),

          // Таймлайн: точка — время — адрес под ним — линия вниз
          if (spans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _selectedDay == _DayTab.today
                    ? 'Точек пока нет — подвигайся, история запишется сама'
                    : 'За вчера точек нет',
                style: const TextStyle(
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

  Widget _buildDayChip(String label, _DayTab tab) {
    final selected = _selectedDay == tab;

    return GestureDetector(
      onTap: () {
        if (_selectedDay != tab) {
          setState(() {
            _selectedDay = tab;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.mint
              : AppColors.mint.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.mint : AppColors.lightGray,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.darkGray,
          ),
        ),
      ),
    );
  }

  /// Подряд идущие точки с одинаковым адресом
  /// схлопываются в один интервал «с … до …»
  List<_HistorySpan> _groupedHistory(List<HistoryPoint> points) {
    final spans = <_HistorySpan>[];

    for (final item in points) {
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

  /// Последний переход: свежий интервал — «куда», предыдущий — «откуда».
  /// Один спан = участник весь день на одном месте, перехода нет
  _LastMove? get _lastMove {
    final spans = _groupedHistory(_dayPoints).reversed.toList();
    if (spans.isEmpty || spans.length < 2) {
      return null;
    }
    return _LastMove(from: spans[1], to: spans.first);
  }

  // --- Карточка перехода: Откуда → Где сейчас -------------------------------

  Widget _buildMoveCard(_LastMove move) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          // Откуда: адрес и когда ушёл
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Откуда',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGray,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  move.from.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ушёл в ${_formatTime(move.from.end.timestamp)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.darkGray,
                  ),
                ),
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: AppColors.mint,
            ),
          ),

          // Куда: адрес и когда пришёл
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Где сейчас',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGray,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  move.to.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'с ${_formatTime(move.to.start.timestamp)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.darkGray,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
    // На большую карту уходит история именно выбранного дня
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MemberHistoryMapScreen(
          memberName: member.name,
          currentPoint: widget.memberPoint,
          history: _dayPoints,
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

/// Последний переход участника: откуда ушёл и где оказался
class _LastMove {
  _LastMove({required this.from, required this.to});

  final _HistorySpan from;
  final _HistorySpan to;
}

/// Кластер точек истории в пределах радиуса — место долгого пребывания.
/// Хранит все свои точки, чтобы соседние кластеры одного места
/// можно было слить в один
class _StayCluster {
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

/// Большая карта с историей: маршрут за выбранный день и кругляшки
/// на местах, где участник стоял долго. Места вычисляются из самой
/// истории — соседние точки в пределах 50 метров и дольше 5 минут.
/// Пока карта открыта, кластеры и трек пересчитываются раз в 30 секунд,
/// а текущая позиция продлевает последний кластер — метка «я здесь уже
/// N минут» появляется, даже если геолокатор молчит
class _MemberHistoryMapScreen extends StatefulWidget {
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

  @override
  State<_MemberHistoryMapScreen> createState() =>
      _MemberHistoryMapScreenState();
}

class _MemberHistoryMapScreenState extends State<_MemberHistoryMapScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    // Кластеры и трек пересчитываются, пока карта открыта
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  List<LatLng> get _trackPoints => [
    for (final p in widget.history) p.point,
  ];

  /// Группируем подряд идущие точки: пока соседние в пределах 50 метров —
  /// одна стоянка. Сливаем кластеры, центры которых совпали
  /// (отошёл на 30 м и вернулся), и оставляем только те,
  /// что длятся дольше 5 минут
  List<_StayCluster> _buildClusters() {
    const clusterRadius = 50.0; // метров
    const minDuration = Duration(minutes: 5);

    final distance = const Distance();
    final clusters = <_StayCluster>[];

    _StayCluster? current;
    for (final item in widget.history) {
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

    // Стоим на месте прямо сейчас: последний кластер продлеваем
    // до текущего момента, даже если новых точек ещё не было
    final now = DateTime.now();
    final currentPoint = widget.currentPoint;
    if (currentPoint != null && clusters.isNotEmpty) {
      final last = clusters.last;
      if (distance(last.center, currentPoint) <= clusterRadius) {
        last.add(HistoryPoint(point: currentPoint, timestamp: now));
      }
    }

    // Кластеры, центры которых ближе clusterRadius — одно и то же место.
    // Сливаем, иначе плашки налезают друг на друга
    final merged = <_StayCluster>[];
    for (final cluster in clusters) {
      if (merged.isNotEmpty &&
          distance(merged.last.center, cluster.center) <= clusterRadius) {
        for (final item in cluster.items) {
          merged.last.add(item);
        }
      } else {
        merged.add(cluster);
      }
    }

    merged.removeWhere((c) => c.duration < minDuration);
    return merged;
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

  void _showStayDetails({
    required Duration duration,
    required DateTime start,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Стоянка ${_formatDuration(duration)} — с ${_formatTime(start)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasTrack = _trackPoints.length > 1;

    final clusters = _buildClusters();
    final showClusterMarkers = clusters.isNotEmpty;

    final center = widget.currentPoint ??
        (_trackPoints.isNotEmpty
            ? _trackPoints.first
            : (widget.stays.isNotEmpty
            ? widget.stays.first.point
            : const LatLng(59.9343, 30.3351)));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        title: Text(
          'История: ${widget.memberName}',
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
              // Текущая позиция — первой в списке, чтобы была ПОД метками
              if (widget.currentPoint != null)
                Marker(
                  point: widget.currentPoint!,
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

              // Места долгого пребывания из кластеров истории
              if (showClusterMarkers)
                for (final cluster in clusters)
                  Marker(
                    point: cluster.center,
                    width: 130,
                    height: 50,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => _showStayDetails(
                        duration: cluster.duration,
                        start: cluster.start!,
                      ),
                      child: _buildStayMarker(
                        '${_formatDuration(cluster.duration)} · '
                            '${_formatTime(cluster.start!)}',
                      ),
                    ),
                  ),

              // Запасной вариант: стоянки из репозитория
              if (!showClusterMarkers)
                for (final stay in widget.stays)
                  Marker(
                    point: stay.point,
                    width: 130,
                    height: 50,
                    alignment: Alignment.center,
                    child: GestureDetector(
                      onTap: () => _showStayDetails(
                        duration: stay.end.difference(stay.start),
                        start: stay.start,
                      ),
                      child: _buildStayMarker(
                        '${_formatDuration(stay.end.difference(stay.start))} · '
                            '${_formatTime(stay.start)}',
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
