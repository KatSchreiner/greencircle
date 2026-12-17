import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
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

  /// Точки маршрута участника за день, от старых к новым
  final List<LatLng> historyPoints;

  @override
  Widget build(BuildContext context) {
    if (isPlacingZone) {
      return _buildHint('Коснись карты, чтобы поставить зону');
    }

    final openIndex = openMemberIndex;
    if (openIndex != null && openIndex < repository.members.length) {
      return _buildMemberCard(context, repository.members[openIndex],
          openIndex);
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
                // ValueKey пересоздаёт карту при смене точки —
                // она всегда центрирована на участнике
                key: ValueKey(point),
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
                        if (historyPoints.length > 1)
                          Polyline(
                            points: historyPoints,
                            strokeWidth: 4,
                            color: AppColors.mint,
                          ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        // Точка старта маршрута
                        if (historyPoints.isNotEmpty)
                          Marker(
                            point: historyPoints.first,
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
          historyPoints: historyPoints,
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

/// Большая карта с историей перемещений участника за день
class _MemberHistoryMapScreen extends StatelessWidget {
  const _MemberHistoryMapScreen({
    required this.memberName,
    required this.currentPoint,
    required this.historyPoints,
  });

  final String memberName;
  final LatLng currentPoint;
  final List<LatLng> historyPoints;

  @override
  Widget build(BuildContext context) {
    final hasTrack = historyPoints.length > 1;

    return Scaffold(
      appBar: AppBar(
        title: Text('История: $memberName'),
      ),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: currentPoint,
          initialZoom: 15,
          // При наличии маршрута — вписываем весь трек в экран
          initialCameraFit: hasTrack
              ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(historyPoints),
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
                  points: historyPoints,
                  strokeWidth: 5,
                  color: AppColors.mint,
                ),
            ],
          ),
          MarkerLayer(
            markers: [
              // Точка старта маршрута
              if (historyPoints.isNotEmpty)
                Marker(
                  point: historyPoints.first,
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[400],
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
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
    );
  }
}
