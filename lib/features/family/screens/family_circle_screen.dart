import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:greencircle/features/chat/screens/family_chat_screen.dart';
import 'package:greencircle/features/settings/screens/notifications_screen.dart';
import 'package:greencircle/features/settings/screens/settings_screen.dart';
import 'package:greencircle/features/location/screens/location_history_screen.dart';
import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/location/models/safe_zone.dart';
import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/family/widgets/action_panel.dart';
import 'package:greencircle/features/family/widgets/zone_dialogs.dart';
import 'package:greencircle/features/family/widgets/sos_button.dart';
import 'package:greencircle/features/family/widgets/member_sheet.dart';

class FamilyCircleScreen extends StatefulWidget {
  const FamilyCircleScreen({super.key});

  @override
  State<FamilyCircleScreen> createState() => _FamilyCircleScreenState();
}

class _FamilyCircleScreenState extends State<FamilyCircleScreen>
    with TickerProviderStateMixin {
  static const _spbCenter = LatLng(59.9343, 30.3351);

  // Свернутый лист: чуть выше, чтобы аватар, имя и адрес были видны полностью
  static const double _collapsedSheetSize = 0.32;

  final FamilyRepository _repository = FamilyRepository();

  final MapController _mapController = MapController();

  AnimationController? _flyController;

  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  LatLng? _myLocation;

  StreamSubscription<Position>? _positionSubscription;

  Timer? _movementTimer;

  int _myLocationPulse = 0;

  bool _ready = false;

  bool _isSheetExpanded = false;

  int? _selectedMemberIndex;

  int? _openMemberIndex;

  int _unreadNotifications = 3;

  bool _isPlacingZone = false;

  // Режим передвижения центра: id зоны, которую переносим
  String? _movingZoneId;

  // В каких зонах сейчас находится пользователь — по последней известной позиции
  final Set<String> _insideZoneIds = {};

  bool get _canListenAround =>
      _selectedMemberIndex != null &&
      _repository.members[_selectedMemberIndex!].isChild;

  void _showStub(String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action — подключим, когда будет бэкенд')),
    );
  }

  void _expandSheet() {
    _sheetController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _collapseSheet() {
    _sheetController.animateTo(
      _collapsedSheetSize,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _openMemberCard(int index) {
    setState(() {
      _selectedMemberIndex = index;
      _openMemberIndex = index;
      _isSheetExpanded = false;
    });
    // Тап по аватару показывает только свёрнутую полоску с именем и адресом
    _collapseSheet();
    final target = index == 0 ? _myLocation : _repository.members[index].point;
    if (target != null) {
      _flyTo(target);
    }
  }

  void _onSheetChanged() {
    final expanded = _sheetController.size >= 0.95;
    if (expanded != _isSheetExpanded) {
      setState(() {
        _isSheetExpanded = expanded;
      });
    }
  }

  void _flyTo(LatLng target) {
    final start = _mapController.camera.center;
    final startZoom = _mapController.camera.zoom;
    const targetZoom = 16.0;

    _flyController?.dispose();
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _flyController = controller;

    controller.addListener(() {
      final t = Curves.easeInOut.transform(controller.value);
      _mapController.move(
        LatLng(
          start.latitude + (target.latitude - start.latitude) * t,
          start.longitude + (target.longitude - start.longitude) * t,
        ),
        startZoom + (targetZoom - startZoom) * t,
      );
    });
    controller.forward();
  }

  void _startPlacingZone() {
    setState(() {
      _isPlacingZone = true;
    });
    // Подсказка показывается прямо в полоске листа
  }

  // Проверяет, вошёл или вышел ли пользователь из зон.
  // Уведомления участникам — заглушка до бэкенда: локально только себе.
  void _checkZones(LatLng? point) {
    if (point == null) {
      return;
    }

    final insideNow = {
      for (final zone in _repository.zones)
        if (zone.contains(point)) zone.id,
    };

    for (final zone in _repository.zones) {
      final wasInside = _insideZoneIds.contains(zone.id);
      final isInside = insideNow.contains(zone.id);

      if (wasInside && !isInside) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ты покинул зону «${zone.name}»')),
        );
        _showStub('Уведомление родителям: покинул зону «${zone.name}»');
      } else if (!wasInside && isInside) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ты в зоне «${zone.name}»')));
      }
    }

    _insideZoneIds
      ..clear()
      ..addAll(insideNow);
  }

  List<Member> _membersInZone(SafeZone zone) {
    return [
      if (_myLocation != null && zone.contains(_myLocation!))
        _repository.members.first,
      for (final member in _repository.members.skip(1))
        if (member.point != null && zone.contains(member.point!)) member,
    ];
  }

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetChanged);
    _repository.load().then((_) {
      if (mounted) {
        setState(() {
          _checkZones(_myLocation);
        });
      }
    });
    _initLocation();

    _movementTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _repository.simulateMovement();
      });
    });
  }

  Future<void> _initLocation() async {
    LatLng? cached;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    var permission = LocationPermission.denied;
    if (serviceEnabled) {
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Геолокация запрещена навсегда — включи её в настройках приложения',
              ),
            ),
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Включи геолокацию в настройках телефона'),
          ),
        );
      }
    }

    final hasPermission =
        permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    if (hasPermission) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          cached = LatLng(last.latitude, last.longitude);
        }
      } catch (_) {}
    }

    setState(() {
      _myLocation = cached;
      _ready = true;
      if (cached != null) {
        _selectedMemberIndex = 0;
        _openMemberIndex = 0;
      }
    });
    _checkZones(cached);

    if (hasPermission) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );
        final point = LatLng(position.latitude, position.longitude);

        final meters = const Distance().as(
          LengthUnit.Meter,
          _mapController.camera.center,
          point,
        );

        if (cached == null || meters > 200) {
          setState(() {
            _myLocation = point;
            _selectedMemberIndex ??= 0;
            _openMemberIndex ??= 0;
          });
          _flyTo(point);
        } else {
          setState(() {
            _myLocation = point;
          });
        }
        _checkZones(point);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Не получилось уточнить местоположение'),
            ),
          );
        }
      }
    }

    _startPositionStream(hasPermission);
  }

  void _startPositionStream(bool hasPermission) {
    if (!hasPermission) {
      return;
    }

    _positionSubscription?.cancel();

    _positionSubscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen((position) {
          final point = LatLng(position.latitude, position.longitude);

          if (!mounted) {
            return;
          }

          setState(() {
            _myLocation = point;
          });

          _checkZones(point);

          _repository.addHistoryPoint(point);
        });
  }

  @override
  void dispose() {
    _movementTimer?.cancel();
    _positionSubscription?.cancel();
    _sheetController.removeListener(_onSheetChanged);
    _sheetController.dispose();
    _flyController?.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FamilyChatScreen()),
    );
  }

  void _toggleZoneMode() {
    if (_isPlacingZone || _movingZoneId != null) {
      setState(() {
        _isPlacingZone = false;
        _movingZoneId = null;
      });
    } else {
      _startPlacingZone();
    }
  }

  Widget _buildBottomArea() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 280,
                child: DraggableScrollableSheet(
                  controller: _sheetController,
                  initialChildSize: _collapsedSheetSize,
                  minChildSize: _collapsedSheetSize,
                  maxChildSize: _openMemberIndex == null
                      ? _collapsedSheetSize
                      : 1.0,
                  snap: true,
                  snapSizes: const [_collapsedSheetSize],
                  builder: (context, scrollController) {
                    return Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        boxShadow: [
                          BoxShadow(color: Colors.black26, blurRadius: 12),
                        ],
                      ),
                      child: ListView(
                        controller: scrollController,
                        padding: EdgeInsets.zero,
                        physics: const ClampingScrollPhysics(),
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
                          MemberSheetContent(
                            repository: _repository,
                            isPlacingZone: _isPlacingZone,
                            openMemberIndex: _openMemberIndex,
                            isExpanded: _isSheetExpanded,
                            onExpand: _expandSheet,
                            onOpenFullHistory: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => LocationHistoryScreen(
                                    repository: _repository,
                                  ),
                                ),
                              );
                            },
                            onOtherMemberHistory: (name) => _showStub(
                              'История перемещений $name за сегодня',
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              ActionPanel(
                canListenAround: _canListenAround,
                isPlacingZone: _isPlacingZone,
                movingZoneId: _movingZoneId,
                onSignal: () => _showStub('Громкий сигнал'),
                onChat: _openChat,
                onListen: () => _showStub('Звук вокруг'),
                onZoneToggle: _toggleZoneMode,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Marker> get _memberMarkers {
    return [
      if (_myLocation != null)
        Marker(
          point: _myLocation!,
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _myLocationPulse++;
              });
              _flyTo(_myLocation!);
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(_myLocationPulse),
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOut,
                  builder: (context, t, child) {
                    return Container(
                      width: 36,
                      height: 36,
                      transform: Matrix4.diagonal3Values(
                        1 + 1.2 * t,
                        1 + 1.2 * t,
                        1,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.mint.withValues(alpha: 0.4 * (1 - t)),
                      ),
                    );
                  },
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 6),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

      for (final member in _repository.members)
        if (member.point != null)
          Marker(
            point: member.point!,
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: GestureDetector(
              onTap: () => _openMemberCard(_repository.members.indexOf(member)),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.mint, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 6),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
            ),
          ),

      for (final zone in _repository.zones)
        Marker(
          point: zone.center,
          width: 140,
          height: 56,
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () => showZoneEditDialog(
              context: context,
              zone: zone,
              onSave: (name, radius) {
                setState(() {
                  _repository.updateZone(
                    zone.id,
                    name: name,
                    radiusMeters: radius,
                  );
                });
                _checkZones(_myLocation);
              },
              onStartMoving: () {
                setState(() {
                  _movingZoneId = zone.id;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Коснись карты, чтобы перенести центр зоны'),
                  ),
                );
              },
              onRemove: () => showZoneRemoveDialog(
                context: context,
                zone: zone,
                onRemove: () {
                  setState(() {
                    _repository.removeZone(zone.id);
                  });
                },
              ),
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.primaryText,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 6),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    // Бейдж с инициалами тех, кто внутри зоны
                    if (_membersInZone(zone).isNotEmpty)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.mint,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                          child: Text(
                            _membersInZone(zone)
                                .map((member) => member.initials)
                                .join(''),
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 4),
                    ],
                  ),
                  child: Text(
                    zone.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          if (!_ready)
            const Center(child: CircularProgressIndicator())
          else
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _myLocation ?? _spbCenter,
                initialZoom: _myLocation != null ? 16 : 13,
                onTap: (tapPosition, point) {
                  if (_movingZoneId != null) {
                    setState(() {
                      _repository.updateZone(_movingZoneId!, center: point);
                      _movingZoneId = null;
                    });
                    _checkZones(_myLocation);
                  } else if (_isPlacingZone) {
                    showZoneCreateDialog(
                      context: context,
                      point: point,
                      onSave: (name, radius) {
                        setState(() {
                          _repository.addZone(name, point, radius);
                        });
                        _checkZones(_myLocation);
                      },
                    );
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.green_circle',
                ),
                CircleLayer(
                  circles: [
                    for (final zone in _repository.zones)
                      CircleMarker(
                        point: zone.center,
                        radius: zone.radiusMeters.toDouble(),
                        useRadiusInMeter: true,
                        color: _membersInZone(zone).isNotEmpty
                            ? AppColors.mint.withValues(alpha: 0.30)
                            : AppColors.mint.withValues(alpha: 0.15),
                        borderColor: _membersInZone(zone).isNotEmpty
                            ? AppColors.mint
                            : AppColors.mint.withValues(alpha: 0.6),
                        borderStrokeWidth: _membersInZone(zone).isNotEmpty
                            ? 4
                            : 2,
                      ),
                  ],
                ),
                MarkerLayer(markers: _memberMarkers),
              ],
            ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Text(
                        'Мой круг',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 6),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.notifications_none_rounded,
                                color: AppColors.primaryText,
                              ),
                              onPressed: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const NotificationsScreen(),
                                  ),
                                );
                                setState(() {
                                  _unreadNotifications = 0;
                                });
                              },
                            ),
                            if (_unreadNotifications > 0)
                              Positioned(
                                right: 8,
                                top: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.redAccent,
                                    shape: BoxShape.circle,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  child: Text(
                                    '$_unreadNotifications',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: AppColors.primaryText,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, member) in _repository.members.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildMemberAvatar(index, member),
                      ),
                  ],
                ),
              ),
            ),
          ),

          SosButton(onSend: () => _showStub('SOS')),

          _buildBottomArea(),
        ],
      ),
    );
  }

  Widget _buildMemberAvatar(int index, Member member) {
    final isSelected = _selectedMemberIndex == index;

    return GestureDetector(
      onTap: () => _openMemberCard(index),

      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primaryText : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? AppColors.mint : Colors.transparent,
                width: 2,
              ),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 6),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              member.initials,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppColors.primaryText,
              ),
            ),
          ),

          const SizedBox(height: 4),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 4),
              ],
            ),
            child: Text(
              member.name,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
