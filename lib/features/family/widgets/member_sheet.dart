import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/core/theme/app_colors.dart';

class MemberSheetContent extends StatelessWidget {
  const MemberSheetContent({
    super.key,
    required this.repository,
    required this.isPlacingZone,
    required this.openMemberIndex,
    required this.isExpanded,
    required this.onExpand,
    required this.onOpenFullHistory,
    required this.onOtherMemberHistory,
  });

  final FamilyRepository repository;
  final bool isPlacingZone;
  final int? openMemberIndex;
  final bool isExpanded;
  final VoidCallback onExpand;

  final VoidCallback onOpenFullHistory;

  final void Function(String memberName) onOtherMemberHistory;

  @override
  Widget build(BuildContext context) {
    if (isPlacingZone) {
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 20),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.mint.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: [
            Icon(Icons.shield_outlined, size: 20, color: AppColors.primaryText),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Коснись карты, чтобы выбрать центр зоны',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final index = openMemberIndex;

    if (index == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Мой круг',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryText,
                    ),
                  ),
                  Text(
                    'Тапни по аватару, чтобы выбрать участника',
                    style: TextStyle(fontSize: 12, color: Colors.black45),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final member = repository.members[index];
    final isSelf = index == 0;

    if (!isExpanded) {
      return GestureDetector(
        onTap: onExpand,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Row(
            children: [
              _AvatarBadge(initials: member.initials, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText,
                      ),
                    ),
                    Text(
                      member.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
              BatteryIndicator(battery: member.battery),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _AvatarBadge(initials: member.initials, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText,
                      ),
                    ),
                    Text(
                      member.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              BatteryIndicator(battery: member.battery),
            ],
          ),
          if (isSelf)
            SelfHistoryCard(
              repository: repository,
              onOpenFull: onOpenFullHistory,
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => onOtherMemberHistory(member.name),
                child: const Text(
                  'Где был',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.mint, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryText,
        ),
      ),
    );
  }
}

class BatteryIndicator extends StatelessWidget {
  const BatteryIndicator({super.key, required this.battery});

  final int battery;

  @override
  Widget build(BuildContext context) {
    final isLow = battery <= 20;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isLow ? Icons.battery_alert_rounded : Icons.battery_5_bar_rounded,
          size: 20,
          color: isLow ? Colors.redAccent : Colors.black45,
        ),
        const SizedBox(width: 4),
        Text(
          '$battery%',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isLow ? Colors.redAccent : AppColors.primaryText,
          ),
        ),
      ],
    );
  }
}

class SelfHistoryCard extends StatelessWidget {
  const SelfHistoryCard({
    super.key,
    required this.repository,
    required this.onOpenFull,
  });

  final FamilyRepository repository;
  final VoidCallback onOpenFull;

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final points = repository.historyForDay(DateTime.now());

    final stays = repository.staysForDay(DateTime.now());

    if (points.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Пока пусто: пройдись — маршрут за сегодня появится здесь',
          style: TextStyle(fontSize: 12, color: Colors.black45),
        ),
      );
    }

    final polylinePoints = [for (final item in points) item.point];

    final unique = polylinePoints.toSet().toList();
    final isDegenerate =
        unique.length == 1 ||
        const Distance().as(LengthUnit.Meter, unique.first, unique.last) < 50;

    final timeRange =
        'с ${_formatTime(points.first.timestamp)} до ${_formatTime(points.last.timestamp)}';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onOpenFull,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: polylinePoints.last,
                    initialZoom: 15,
                    minZoom: 3,
                    maxZoom: 18,
                    initialCameraFit: (!isDegenerate && unique.length > 1)
                        ? CameraFit.bounds(
                            bounds: LatLngBounds.fromPoints(unique),
                            padding: const EdgeInsets.all(24),
                          )
                        : null,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    onTap: (_, __) => onOpenFull(),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.green_circle',
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: polylinePoints,
                          strokeWidth: 4,
                          color: AppColors.mint.withValues(alpha: 0.8),
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: polylinePoints.last,
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.mint,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (stays.isNotEmpty) ...[
            const Text(
              'Побывал',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
            const SizedBox(height: 4),
            for (final stay in stays)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Text(
                      '${_formatTime(stay.start)}–${_formatTime(stay.end)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stay.zoneName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black45,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 4),
          Text(
            '${points.length} точек за сегодня, $timeRange',
            style: const TextStyle(fontSize: 12, color: Colors.black45),
          ),
        ],
      ),
    );
  }
}
