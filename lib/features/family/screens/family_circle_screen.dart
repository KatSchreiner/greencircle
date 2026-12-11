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

  // Пресеты зон: название + рекомендованный радиус.
  // Тап по пресету подставляет и то, и другое в диалог.
  static const _zonePresets = [
    (name: 'Дом', radiusMeters: 200),
    (name: 'Школа', radiusMeters: 300),
    (name: 'Работа', radiusMeters: 400),
    (name: 'Спортзал', radiusMeters: 200),
    (name: 'Магазин', radiusMeters: 100),
  ];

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

  Widget _buildBatteryIndicator(int battery) {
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ты в зоне «${zone.name}»')),
        );
      }
    }

    _insideZoneIds
      ..clear()
      ..addAll(insideNow);
  }

  // Кто сейчас внутри зоны: свои пины участника + твоя живая позиция.
  // Считается на лету: участников и зон мало, пересчёт дешёвый.
  List<Member> _membersInZone(SafeZone zone) {
    return [
      if (_myLocation != null && zone.contains(_myLocation!))
        _repository.members.first,
      for (final member in _repository.members.skip(1))
        if (member.point != null && zone.contains(member.point!)) member,
    ];
  }

  // Человеко-понятная подсказка для радиуса зоны
  String _radiusHint(int meters) {
    if (meters <= 100) {
      return 'Дом, двор или конкретное здание';
    }
    if (meters <= 300) {
      return 'Двор с площадкой и парковкой';
    }
    if (meters <= 500) {
      return 'Квартал вокруг места';
    }
    return 'Несколько кварталов — широкая зона';
  }

  // После выбора точки на карте спрашиваем название и радиус новой зоны
  void _showZoneDialog(LatLng point) {
    setState(() {
      _isPlacingZone = false;
    });

    final nameController = TextEditingController();
    var radius = 200.0;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Новая зона'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLength: 24,
                decoration: const InputDecoration(
                  hintText: 'Например: Школа',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _zonePresets)
                    ActionChip(
                      label: Text(preset.name),
                      onPressed: () {
                        setDialogState(() {
                          nameController.text = preset.name;
                          radius = preset.radiusMeters.toDouble();
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Радиус: ${radius.round()} м',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              Slider(
                value: radius,
                min: 50,
                max: 1000,
                divisions: 19,
                onChanged: (value) {
                  setDialogState(() {
                    radius = value;
                  });
                },
              ),
              Text(
                _radiusHint(radius.round()),
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black45,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                setState(() {
                  _repository.addZone(
                    nameController.text.trim(),
                    point,
                    radius.round(),
                  );
                });
                // Свежая позиция есть — сразу проверим, внутри ли мы
                _checkZones(_myLocation);
              },
              child: const Text(
                'Сохранить',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Тап по пину зоны: редактирование названия, радиуса,
  // передвижение центра или удаление
  void _showZoneEditDialog(String id) {
    final zone = _repository.zones.firstWhere((zone) => zone.id == id);

    final nameController = TextEditingController(text: zone.name);
    var radius = zone.radiusMeters.toDouble();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Редактировать зону'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLength: 24,
                decoration: const InputDecoration(
                  labelText: 'Название',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _zonePresets)
                    ActionChip(
                      label: Text(preset.name),
                      onPressed: () {
                        setDialogState(() {
                          nameController.text = preset.name;
                          radius = preset.radiusMeters.toDouble();
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Радиус: ${radius.round()} м',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
              Slider(
                value: radius,
                min: 50,
                max: 1000,
                divisions: 19,
                onChanged: (value) {
                  setDialogState(() {
                    radius = value;
                  });
                },
              ),
              Text(
                _radiusHint(radius.round()),
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black45,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _confirmRemoveZone(id);
              },
              child: const Text(
                'Убрать',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                setState(() {
                  _movingZoneId = id;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Коснись карты, чтобы перенести центр зоны'),
                  ),
                );
              },
              child: const Text('Передвинуть'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                setState(() {
                  _repository.updateZone(
                    id,
                    name: nameController.text.trim(),
                    radiusMeters: radius.round(),
                  );
                });
                // Радиус мог вырасти так, что мы теперь внутри зоны
                _checkZones(_myLocation);
              },
              child: const Text(
                'Сохранить',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmRemoveZone(String id) {
    final zone = _repository.zones.firstWhere((zone) => zone.id == id);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Убрать зону «${zone.name}»?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              setState(() {
                _repository.removeZone(id);
              });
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

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetChanged);
    _repository.load().then((_) {
      if (mounted) {
        setState(() {
          // После загрузки зон сразу проверим, не находимся ли уже внутри
          _checkZones(_myLocation);
        });
      }
    });
    _initLocation();

    // Мок-движение участников: каждые 3 секунды небольшое смещение.
    // Когда появится бэкенд — таймер заменится подпиской на realtime-канал.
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
                  'Геолокация запрещена навсегда — включи её в настройках приложения'),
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
        _openMemberIndex = 0;
      }
    });
    _checkZones(cached);

    // Точный фикс в фоне: летим только если камера реально не там
    if (hasPermission) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings:
          const LocationSettings(accuracy: LocationAccuracy.high),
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
            const SnackBar(content: Text('Не получилось уточнить местоположение')),
          );
        }
      }
    }

    _startPositionStream(hasPermission);
  }

  // Живая позиция: пин обновляется по мере движения,
  // зоны проверяются на каждый апдейт.
  void _startPositionStream(bool hasPermission) {
    if (!hasPermission) {
      return;
    }

    _positionSubscription?.cancel();

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // обновление каждые 10 метров движения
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

      // Каждая точка стрима — запись в историю своих перемещений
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

  Widget _buildActionPanel() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 12),
        ],
      ),
      child: Row(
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
              onTap: _canListenAround ? () => _showStub('Звук вокруг') : null,
            ),
          ),
          Expanded(
            child: _buildActionButton(
              icon: _isPlacingZone || _movingZoneId != null
                  ? Icons.shield
                  : Icons.shield_outlined,
              label: _isPlacingZone
                  ? 'Выбери точку…'
                  : _movingZoneId != null
                  ? 'Переноси…'
                  : 'Зона',
              isActive: _isPlacingZone || _movingZoneId != null,
              onTap: _isPlacingZone || _movingZoneId != null
                  ? () {
                setState(() {
                  _isPlacingZone = false;
                  _movingZoneId = null;
                });
              }
                  : _startPlacingZone,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberCardContent() {
    final index = _openMemberIndex;

    // Режим постановки зоны: подсказка вместо обычного содержимого полоски
    if (_isPlacingZone) {
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 20),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.mint.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.shield_outlined,
              size: 20,
              color: AppColors.primaryText,
            ),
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

    // Никто не выбран: подсказка в свернутой полоске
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
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final member = _repository.members[index];
    final isSelf = index == 0;

    // Свёрнутое состояние: аватар, имя, адрес и заряд справа
    if (!_isSheetExpanded) {
      return GestureDetector(
        onTap: _expandSheet,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.mint, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 6),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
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
              _buildBatteryIndicator(member.battery),
            ],
          ),
        ),
      );
    }

    // Развёрнутая карточка: заряд в правом углу шапки, без крестика
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.mint, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 6),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  member.initials,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText,
                  ),
                ),
              ),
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
              _buildBatteryIndicator(member.battery),
            ],
          ),
          if (isSelf)
            _buildSelfHistory()
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _showStub(
                    'История перемещений ${member.name} за сегодня'),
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

  Widget _buildSelfHistory() {
    final points = _repository.historyForDay(DateTime.now());

    final stays = _repository.staysForDay(DateTime.now());

    // Пока точек нет — просто подсказка вместо карты
    if (points.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Пока пусто: пройдись — маршрут за сегодня появится здесь',
          style: TextStyle(
            fontSize: 12,
            color: Colors.black45,
          ),
        ),
      );
    }

    final polylinePoints = [
      for (final item in points) item.point,
    ];

    final timeRange =
        'с ${_formatTime(points.first.timestamp)} до ${_formatTime(points.last.timestamp)}';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LocationHistoryScreen(
                    repository: _repository,
                  ),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: polylinePoints.last,
                    initialZoom: 15,
                    // Несколько точек — подгоняем камеру под весь маршрут
                    initialCameraFit: polylinePoints.length > 1
                        ? CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(polylinePoints),
                      padding: const EdgeInsets.all(24),
                    )
                        : null,
                    // Панорамирование и зум отключены: мини-карта не должна
                    // перехватывать жесты у тянущегося листа.
                    // Тап по карте открывает полный экран истории.
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    onTap: (_, __) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => LocationHistoryScreen(
                            repository: _repository,
                          ),
                        ),
                      );
                    },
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
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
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
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black45,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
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
              // Тянущийся лист: полоска с именем и адресом <-> карточка участника
              SizedBox(
                height: 280,
                child: DraggableScrollableSheet(
                  controller: _sheetController,
                  initialChildSize: _collapsedSheetSize,
                  minChildSize: _collapsedSheetSize,
                  // Без выбранного участника лист не тянется вверх
                  maxChildSize:
                  _openMemberIndex == null ? _collapsedSheetSize : 1.0,
                  snap: true,
                  snapSizes: const [_collapsedSheetSize],
                  builder: (context, scrollController) {
                    return Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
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
                          _buildMemberCardContent(),
                        ],
                      ),
                    );
                  },
                ),
              ),
              // Панель прижата к листу без зазора — выглядит как единый блок
              _buildActionPanel(),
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

      for (final member in _repository.members)
        if (member.point != null)
          Marker(
            point: member.point!,
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: GestureDetector(
              onTap: () =>
                  _openMemberCard(_repository.members.indexOf(member)),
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

      // Пины зон: тап открывает редактирование названия, радиуса,
      // перенос центра и удаление
      for (final zone in _repository.zones)
        Marker(
          point: zone.center,
          width: 140,
          height: 56,
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () => _showZoneEditDialog(zone.id),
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
                      _repository.updateZone(
                        _movingZoneId!,
                        center: point,
                      );
                      _movingZoneId = null;
                    });
                    // Радиус не менялся, но центр уехал —
                    // проверим, не оказались ли мы теперь внутри
                    _checkZones(_myLocation);
                  } else if (_isPlacingZone) {
                    _showZoneDialog(point);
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
                        borderStrokeWidth:
                        _membersInZone(zone).isNotEmpty ? 4 : 2,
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

          _buildSosButton(),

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
