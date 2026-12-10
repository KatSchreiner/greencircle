import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/data/repositories/family_repository.dart';

class LocationHistoryScreen extends StatelessWidget {
  const LocationHistoryScreen({super.key, required this.repository});

  final FamilyRepository repository;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final points = repository.historyForDay(now);

    final polylinePoints = [
      for (final item in points) item.point,
    ];

    final timeRange = points.isEmpty
        ? ''
        : 'с ${_formatTime(points.first.timestamp)} до ${_formatTime(points.last.timestamp)}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Где был'),
      ),
      body: points.isEmpty
          ? const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Пока пусто. Включи геолокацию и пройдись — маршрут за сегодня появится здесь',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: Colors.black45,
            ),
          ),
        ),
      )
          : FlutterMap(
        options: MapOptions(
          initialCenter: polylinePoints.last,
          initialZoom: 15,
          initialCameraFit: polylinePoints.length > 1
              ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(polylinePoints),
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
                width: 24,
                height: 24,
                alignment: Alignment.center,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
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
      bottomSheet: points.isEmpty
          ? null
          : Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black26, blurRadius: 12),
          ],
        ),
        child: SafeArea(
          child: Text(
            '${points.length} точек за сегодня, $timeRange',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText,
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
