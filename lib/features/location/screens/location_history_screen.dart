import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/location/repositories/location_history_repository.dart';
import 'package:greencircle/features/location/repositories/safe_zone_repository.dart';
import 'package:latlong2/latlong.dart';
import 'package:greencircle/features/location/models/history_point.dart';

class LocationHistoryScreen extends StatefulWidget {
  const LocationHistoryScreen({
    super.key,
    required this.historyRepository,
    required this.zoneRepository,
  });

  final LocationHistoryRepository historyRepository;
  final SafeZoneRepository zoneRepository;

  @override
  State<LocationHistoryScreen> createState() => _LocationHistoryScreenState();
}

class _LocationHistoryScreenState extends State<LocationHistoryScreen> {
  final MapController _mapController = MapController();

  final DraggableScrollableController _sheetController =
  DraggableScrollableController();

  // Лист стартует открытым: хронология сразу на виду,
  // но карте остаётся достаточно места. Свёрнутая полоска — по желанию.
  static const double _minSheetSize = 0.14;
  static const double _openSheetSize = 0.38;

  void _flyTo(LatLng target) {
    _mapController.move(target, 16.0);
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  // «1 точка, 2 точки, 5 точек»
  String _pointsWord(int count) {
    final mod10 = count % 10;
    final mod100 = count % 100;
    if (mod10 == 1 && mod100 != 11) {
      return 'точка';
    }
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return 'точки';
    }
    return 'точек';
  }

  // Подпись места: адрес (если геокодер успел) → зона → время
  String _placeFor(HistoryPoint point) {
    final address = point.address;
    if (address != null && address.isNotEmpty) {
      return address;
    }
    final zone = widget.zoneRepository.zoneNameFor(point.point);
    return zone == 'в пути' ? _formatTime(point.timestamp) : zone;
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Где был'),
      ),
      body: ListenableBuilder(
        listenable: widget.historyRepository,
        builder: (context, _) {
          final now = DateTime.now();
          final points = widget.historyRepository.historyForDay(now);

          final polylinePoints = [
            for (final item in points) item.point,
          ];

          final timeRange = points.isEmpty
              ? ''
              : 'с ${_formatTime(points.first.timestamp)} '
              'до ${_formatTime(points.last.timestamp)}';

          return points.isEmpty
              ? const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Пока пусто. Включи геолокацию и пройдись — '
                    'маршрут за сегодня появится здесь',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black45,
                ),
              ),
            ),
          )
              : Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: polylinePoints.last,
                  initialZoom: 15,
                  initialCameraFit: polylinePoints.length > 1
                      ? CameraFit.bounds(
                    bounds:
                    LatLngBounds.fromPoints(polylinePoints),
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
                      for (final item in points)
                        Marker(
                          point: item.point,
                          width: 12,
                          height: 12,
                          alignment: Alignment.center,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.mint,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      Marker(
                        point: polylinePoints.last,
                        width: 20,
                        height: 20,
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
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      height: 260,
                      child: DraggableScrollableSheet(
                        controller: _sheetController,
                        initialChildSize: _openSheetSize,
                        minChildSize: _minSheetSize,
                        maxChildSize: 0.6,
                        snap: true,
                        snapSizes: const [
                          _minSheetSize,
                          _openSheetSize,
                          0.6,
                        ],
                        builder: (context, scrollController) {
                          return Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: ListView(
                              controller: scrollController,
                              padding: EdgeInsets.zero,
                              children: [
                                Center(
                                  child: Container(
                                    width: 36,
                                    height: 4,
                                    margin: const EdgeInsets.only(
                                      top: 8,
                                      bottom: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black12,
                                      borderRadius:
                                      BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Text(
                                    '${points.length} '
                                        '${_pointsWord(points.length)} '
                                        'за сегодня, $timeRange',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryText,
                                    ),
                                  ),
                                ),
                                _HistoryTimeline(
                                  points: points,
                                  placeFor: _placeFor,
                                  formatTime: _formatTime,
                                  onTap: _flyTo,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({
    required this.points,
    required this.placeFor,
    required this.formatTime,
    required this.onTap,
  });

  final List points;
  final String Function(HistoryPoint) placeFor;
  final String Function(DateTime) formatTime;
  final void Function(LatLng) onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = points.length - 1; i >= 0; i--)
          _HistoryRow(
            place: placeFor(points[i]),
            time: formatTime(points[i].timestamp),
            onTap: () => onTap(points[i].point),
          ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.place,
    required this.time,
    required this.onTap,
  });

  final String place;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 8),
                      decoration: const BoxDecoration(
                        color: AppColors.mint,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        width: 2,
                        color: AppColors.mint.withValues(alpha: 0.3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                      Text(
                        time,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black45,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
