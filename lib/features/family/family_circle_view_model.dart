import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/features/location/models/safe_zone.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/settings/repositories/notification_repository.dart';
import 'package:greencircle/features/settings/models/notification_event.dart';

/// Состояние и логика экрана «Мой круг».
/// Ничего не знает про Flutter-виджеты: сообщения и перелёты камеры
/// отдаёт через колбэки, которые подключает экран.
class FamilyCircleViewModel extends ChangeNotifier {
  FamilyCircleViewModel({required this.repository});

  final FamilyRepository repository;

  /// Хранилище событий ленты: вход/выход из зоны, позже SOS и звук.
  /// Переживает перезапуск через SharedPreferences
  final NotificationRepository notifications = NotificationRepository();

  /// Сообщение пользователю (снекбар на экране)
  void Function(String message)? onMessage;

  /// Попросить экран перелететь камерой на точку
  void Function(LatLng target)? onFlyTo;

  static const spbCenter = LatLng(59.9343, 30.3351);

  LatLng? myLocation;

  int myLocationPulse = 0;

  bool ready = false;

  int? selectedMemberIndex;

  int? openMemberIndex;

  /// Непрочитанные события — из репозитория, не константа.
  /// Бейдж в шапке «Мой круг» читает его напрямую
  int get unreadNotifications => notifications.unreadCount;

  bool isPlacingZone = false;

  String? movingZoneId;

  final Set<String> _insideZoneIds = {};

  bool _zonesAnnounced = false;

  Timer? _movementTimer;

  Timer? _stayTimer;

  StreamSubscription<Position>? _positionSubscription;

  List<Member> get members => repository.members;

  List<SafeZone> get zones => repository.zones;

  bool get canListenAround =>
      selectedMemberIndex != null &&
          repository.members[selectedMemberIndex!].isChild;

  List<Member> membersInZone(SafeZone zone) {
    return [
      if (myLocation != null && zone.contains(myLocation!))
        repository.members.first,
      for (final member in repository.members.skip(1))
        if (member.point != null && zone.contains(member.point!)) member,
    ];
  }

  Future<void> init() async {
    await repository.load();
    await notifications.load();
    _checkZones(myLocation);
    notifyListeners();
    await _initLocation();

    _movementTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      repository.simulateMovement();
      notifyListeners();
    });

    // Раз в минуту фиксируем текущее место, даже если не двигались:
    // без этого стоянка никогда не наберёт длительность —
    // геолокатор молчит, пока не сдвинешься на 10 метров
    _stayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final point = myLocation;
      if (point != null) {
        repository.addHistoryPoint(point);
        notifyListeners();
      }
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
        onMessage?.call(
          'Геолокация запрещена навсегда — включи её в настройках приложения',
        );
      }
    } else {
      onMessage?.call('Включи геолокацию в настройках телефона');
    }

    final hasPermission = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    if (hasPermission) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          cached = LatLng(last.latitude, last.longitude);
        }
      } catch (_) {}
    }

    myLocation = cached;
    ready = true;
    if (cached != null) {
      selectedMemberIndex = 0;
      openMemberIndex = 0;
    }
    _checkZones(cached);
    notifyListeners();

    if (hasPermission) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings:
          const LocationSettings(accuracy: LocationAccuracy.high),
        );
        final point = LatLng(position.latitude, position.longitude);

        if (cached == null) {
          myLocation = point;
          selectedMemberIndex ??= 0;
          openMemberIndex ??= 0;
          onFlyTo?.call(point);
        } else {
          myLocation = point;
        }
        _checkZones(point);
        notifyListeners();
      } catch (_) {
        onMessage?.call('Не получилось уточнить местоположение');
      }
    }

    _startPositionStream(hasPermission);
  }

  void _startPositionStream(bool hasPermission) {
    if (!hasPermission) {
      return;
    }

    _positionSubscription?.cancel();

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((position) {
      final point = LatLng(position.latitude, position.longitude);

      myLocation = point;
      _checkZones(point);

      repository.addHistoryPoint(point);
      notifyListeners();
    });
  }

  void _checkZones(LatLng? point) {
    if (point == null) {
      return;
    }

    final insideNow = {
      for (final zone in repository.zones)
        if (zone.contains(point)) zone.id,
    };

    for (final zone in repository.zones) {
      final wasInside = _insideZoneIds.contains(zone.id);
      final isInside = insideNow.contains(zone.id);

      if (_zonesAnnounced) {
        if (wasInside && !isInside) {
          onMessage?.call('Ты покинул зону «${zone.name}»');
          notifications.add(
            NotificationEventType.zoneExit,
            'Ты покинул зону «${zone.name}»',
          );
        } else if (!wasInside && isInside) {
          onMessage?.call('Ты в зоне «${zone.name}»');
          notifications.add(
            NotificationEventType.zoneEnter,
            'Ты в зоне «${zone.name}»',
          );
        }
      }
    }

    _insideZoneIds
      ..clear()
      ..addAll(insideNow);
    _zonesAnnounced = true;
  }

  void openMemberCard(int index) {
    selectedMemberIndex = index;
    openMemberIndex = index;
    notifyListeners();

    final target = index == 0 ? myLocation : repository.members[index].point;
    if (target != null) {
      onFlyTo?.call(target);
    }
  }

  void closeMemberCard() {
    openMemberIndex = null;
    notifyListeners();
  }

  void pulseMyLocation() {
    myLocationPulse++;
    notifyListeners();
    if (myLocation != null) {
      onFlyTo?.call(myLocation!);
    }
  }

  void markNotificationsRead() {
    notifications.markAllRead();
    notifyListeners();
  }

  void toggleZoneMode() {
    if (isPlacingZone || movingZoneId != null) {
      isPlacingZone = false;
      movingZoneId = null;
    } else {
      isPlacingZone = true;
    }
    notifyListeners();
  }

  void startMovingZone(String id) {
    isPlacingZone = false;
    movingZoneId = id;
    onMessage?.call('Коснись карты, чтобы перенести центр зоны');
    notifyListeners();
  }

  void cancelZoneMode() {
    isPlacingZone = false;
    movingZoneId = null;
    notifyListeners();
  }

  void addZone(String name, LatLng point, int radius) {
    repository.addZone(name, point, radius);
    isPlacingZone = false;
    _checkZones(myLocation);
    notifyListeners();
  }

  void updateZone(
      String id, {
        String? name,
        int? radiusMeters,
      }) {
    repository.updateZone(id, name: name, radiusMeters: radiusMeters);
    _checkZones(myLocation);
    notifyListeners();
  }

  void removeZone(String id) {
    repository.removeZone(id);
    notifyListeners();
  }

  void moveZoneCenterTo(LatLng point) {
    final id = movingZoneId;
    if (id == null) {
      return;
    }
    repository.updateZone(id, center: point);
    movingZoneId = null;
    _checkZones(myLocation);
    notifyListeners();
  }

  @override
  void dispose() {
    repository.historyRepository.removeListener(notifyListeners);
    _movementTimer?.cancel();
    _stayTimer?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }
}
