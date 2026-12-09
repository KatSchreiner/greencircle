import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

import 'family_chat_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';

import '../theme/app_colors.dart';
import 'package:material_symbols_icons/symbols.dart';

class FamilyCircleScreen extends StatefulWidget {
  const FamilyCircleScreen({super.key});

  @override
  State<FamilyCircleScreen> createState() => _FamilyCircleScreenState();
}

class _FamilyCircleScreenState extends State<FamilyCircleScreen>
    with TickerProviderStateMixin {
  static const _spbCenter = LatLng(59.9343, 30.3351);

  final MapController _mapController = MapController();

  AnimationController? _flyController;

  LatLng? _myLocation;

  int _myLocationPulse = 0;

  bool _ready = false;

  final List<_Member> _members = const [
    _Member(name: 'Ты', initials: 'Я', isChild: false, battery: null, point: null),
    _Member(name: 'Мама', initials: 'М', isChild: false, battery: 68, point: LatLng(59.9343, 30.3351)),
    _Member(name: 'Папа', initials: 'П', isChild: false, battery: 23, point: LatLng(59.9390, 30.3158)),
    _Member(name: 'Саша', initials: 'С', isChild: true, battery: 41, point: LatLng(59.9410, 30.3300)),
  ];

  int? _selectedMemberIndex;

  int _unreadNotifications = 3;

  bool _isPanelExpanded = false;

  final List<Marker> _customMarkers = [];

  bool _isPlacingLabel = false;

  _Member? get _selectedMember =>
      _selectedMemberIndex == null ? null : _members[_selectedMemberIndex!];

  bool get _hasRemoteMemberSelected =>
      _selectedMember != null && _selectedMemberIndex != 0;

  bool get _canListenAround =>
      _selectedMemberIndex != null &&
          _members[_selectedMemberIndex!].isChild;

  void _showStub(String action) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action — подключим, когда будет бэкенд')),
    );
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

  void _addLabelAt(LatLng point) {
    setState(() {
      _isPlacingLabel = false;

      final index = _customMarkers.length;

      _customMarkers.add(
        Marker(
          point: point,
          width: 32,
          height: 48,
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () => _confirmRemoveLabel(index),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 6),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 4),
                    ],
                  ),
                  child: const Text(
                    'Метка',
                    style: TextStyle(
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
      );
    });
  }

  void _startPlacingLabel() {
    setState(() {
      _isPlacingLabel = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text('Коснись карты, чтобы поставить метку'),
      ),
    );
  }

  void _confirmRemoveLabel(int index) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Убрать метку?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _removeLabel(index);
            },
            child: const Text(
              'Убрать',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  void _removeLabel(int index) {
    setState(() {
      _customMarkers.removeAt(index);
    });
  }

  @override
  void initState() {
    super.initState();
    _initLocation();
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
              content: Text('Геолокация запрещена навсегда — включи её в настройках приложения'),
            ),
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Включи геолокацию в настройках телефона')),
        );
      }
    }

    final hasPermission = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    // Мгновенный кэш: карта откроется уже на тебе, без прыжка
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
      }
    });

    // Точный фикс в фоне: летим только если камера реально не там
    if (hasPermission) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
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
          });
          _flyTo(point);
        } else {
          setState(() {
            _myLocation = point;
          });
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Не получилось уточнить местоположение')),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _flyController?.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool isDanger = false,
    bool isEnabled = true,
    bool isActive = false,
  }) {
    final Color color;
    if (!isEnabled) {
      color = Colors.black26;
    } else if (isDanger) {
      color = Colors.redAccent;
    } else {
      color = AppColors.primaryText;
    }

    return GestureDetector(
      onTap: isEnabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.mint.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSosButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: SafeArea(
          child: GestureDetector(
            onTap: () => _confirmSos(),
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 10),
                ],
              ),
              alignment: Alignment.center,
              child: const Text(
                'SOS',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _confirmSos() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Отправить SOS?'),
        content: const Text(
          'Близким придёт сигнал тревоги с твоей геопозицией',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _showStub('SOS');
            },
            child: const Text(
              'Отправить',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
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

      for (final member in _members)
        if (member.point != null)
          Marker(
            point: member.point!,
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: GestureDetector(
              onTap: () {
                _flyTo(member.point!);
                setState(() {
                  _selectedMemberIndex = _members.indexOf(member);
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.mint,
                    width: 2,
                  ),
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
                  if (_isPlacingLabel) {
                    _addLabelAt(point);
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.green_circle',
                ),
                MarkerLayer(markers: [..._memberMarkers, ..._customMarkers]),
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
                    for (final (index, member) in _members.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildMemberAvatar(index, member),
                      ),
                  ],
                ),
              ),
            ),
          ),

          _buildSosButton(),

          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 12),
                    ],
                  ),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildActionButton(
                                icon: Icons.notifications_active_rounded,
                                label: 'Сигнал',
                                onTap: () => _showStub('Громкий сигнал'),
                              ),
                            ),
                            Expanded(
                              child: _buildActionButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Чат',
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const FamilyChatScreen(),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Expanded(
                              child: _buildActionButton(
                                icon: Icons.hearing_rounded,
                                label: 'Слушать',
                                isEnabled: _canListenAround,
                                onTap: _canListenAround
                                    ? () => _showStub('Звук вокруг')
                                    : null,
                              ),
                            ),
                            Expanded(
                              child: _buildActionButton(
                                icon: _isPanelExpanded
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.keyboard_arrow_up_rounded,
                                label: _isPanelExpanded ? 'Скрыть' : 'Ещё',
                                onTap: () {
                                  setState(() {
                                    _isPanelExpanded = !_isPanelExpanded;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        if (_isPanelExpanded) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: _buildActionButton(
                                  icon: Icons.battery_5_bar_rounded,
                                  label: 'Заряд',
                                  isEnabled: _hasRemoteMemberSelected,
                                  onTap: _hasRemoteMemberSelected
                                      ? () => _showStub(
                                      'Заряд ${_selectedMember!.name}: ${_selectedMember!.battery}%')
                                      : null,
                                ),
                              ),
                              Expanded(
                                child: _buildActionButton(
                                  icon: _isPlacingLabel
                                      ? Icons.location_on_rounded
                                      : Icons.location_on_outlined,
                                  label: _isPlacingLabel ? 'Ставим…' : 'Метка',
                                  isActive: _isPlacingLabel,
                                  onTap: _isPlacingLabel
                                      ? () {
                                    setState(() {
                                      _isPlacingLabel = false;
                                    });
                                  }
                                      : _startPlacingLabel,
                                ),
                              ),
                              Expanded(
                                child: _buildActionButton(
                                  icon: Icons.shield_outlined,
                                  label: 'Зона',
                                  onTap: () => _showStub('Создать безопасную зону'),
                                ),
                              ),
                              Expanded(
                                child: _buildActionButton(
                                  icon: Symbols.footprint,
                                  label: 'Где был',
                                  isEnabled: _hasRemoteMemberSelected,
                                  onTap: _hasRemoteMemberSelected
                                      ? () => _showStub('История перемещений ${_selectedMember!.name} за сегодня')
                                      : null,
                                ),
                              ),
                              const Expanded(child: SizedBox()),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberAvatar(int index, _Member member) {
    final isSelected = _selectedMemberIndex == index;

    return GestureDetector(
      onTap: () {
        if (!isSelected) {
          final target = index == 0 ? _myLocation : member.point;
          if (target != null) {
            _flyTo(target);
          }
        }
        setState(() {
          _selectedMemberIndex = isSelected ? null : index;
        });
      },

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

class _Member {
  const _Member({
    required this.name,
    required this.initials,
    required this.isChild,
    required this.battery,
    required this.point,
  });

  final String name;
  final String initials;
  final bool isChild;
  final int? battery;
  final LatLng? point;
}
