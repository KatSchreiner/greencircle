import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/core/theme/app_colors.dart';

/// Контент нижней панели.
/// Пока участник выбран, панель никогда не пустая:
/// в свёрнутом состоянии показывает компактную шапку,
/// в раскрытом — карточку с мини-картой.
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

  List<LatLng> get _trackPoints => [
    for (final p in historyPoints) p.point,
  ];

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
    final point = memberPoint;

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

          if (point != null) ...[
            const SizedBox(height: 12),
            // Тап по мини-карте — большой экран с историей перемещений.
            // Тап обрабатывается в MapOptions.onTap: FlutterMap
            // перехватывает жесты, внешний GestureDetector их не получает
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 140,
                // Ключ по участнику, а не по точке: карта создаётся один раз
                // и живёт, пока открыт этот участник — маршрут на ней
                // только наращивается, камера не дёргается
                key: ValueKey('mini_map_$index'),
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 15,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    onTap: (tapPosition, tapped) =>
                        _openHistoryMap(context, member),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.green_circle',
                    ),
                    PolylineLayer(
                      polylines: [
                        if (_trackPoints.length > 1)
                          Polyline(
                            points: _trackPoints,
                            strokeWidth: 4,
                            color: AppColors.mint,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        // Точка старта маршрута
                        if (_trackPoints.isNotEmpty)
                          Marker(
                            point: _trackPoints.first,
                            width: 14,
                            height: 14,
                            alignment: Alignment.center,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey[400],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        // Текущая позиция
                        Marker(
                          point: point,
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),
          Text(
            'Коснись мини-карты — откроется история перемещений',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  void _openHistoryMap(BuildContext context, Member member) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MemberHistoryMapScreen(
          memberName: member.name,
          currentPoint: memberPoint!,
          history: historyPoints,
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

/// Большая карта с историей перемещений участника за день:
/// маршрут + окошко с адресами, где человек был
class _MemberHistoryMapScreen extends StatelessWidget {
  const _MemberHistoryMapScreen({
    required this.memberName,
    required this.currentPoint,
    required this.history,
  });

  final String memberName;
  final LatLng currentPoint;
  final List<HistoryPoint> history;

  List<LatLng> get _trackPoints => [
    for (final p in history) p.point,
  ];

  String _formatTime(DateTime time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final hasTrack = _trackPoints.length > 1;
    final screenHeight = MediaQuery.sizeOf(context).height;

    // Свежие точки сверху
    final shown = history.reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('История: $memberName'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: currentPoint,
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
                urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                  // Точка старта маршрута
                  if (_trackPoints.isNotEmpty)
                    Marker(
                      point: _trackPoints.first,
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.grey[400],
                          shape: BoxShape.circle,
                          border:
                          Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  // Текущая позиция
                  Marker(
                    point: currentPoint,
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

          // Окошко с адресами, где человек был
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              constraints: BoxConstraints(maxHeight: screenHeight * 0.35),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 10),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Где был(а) сегодня',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ),
                        Text(
                          '${shown.length} точек',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: [
                        for (final item in shown)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _formatTime(item.timestamp),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    item.address ?? 'Адрес уточняется',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.primaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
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
}
