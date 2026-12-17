import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:greencircle/features/chat/screens/family_chat_screen.dart';
import 'package:greencircle/features/settings/screens/notifications_screen.dart';
import 'package:greencircle/features/settings/screens/settings_screen.dart';
import 'package:greencircle/features/location/screens/location_history_screen.dart';
import 'package:greencircle/features/location/models/history_point.dart';
import 'package:greencircle/features/family/models/member.dart';
import 'package:greencircle/core/theme/app_colors.dart';
import 'package:greencircle/features/family/repositories/family_repository.dart';
import 'package:greencircle/features/family/family_circle_view_model.dart';
import 'package:greencircle/features/family/widgets/action_panel.dart';
import 'package:greencircle/features/family/widgets/zone_dialogs.dart';
import 'package:greencircle/features/family/widgets/sos_button.dart';
import 'package:greencircle/features/family/widgets/member_sheet.dart';
import 'package:greencircle/features/family/widgets/member_avatar_column.dart';

class FamilyCircleScreen extends StatefulWidget {
  const FamilyCircleScreen({super.key});

  @override
  State<FamilyCircleScreen> createState() => _FamilyCircleScreenState();
}

class _FamilyCircleScreenState extends State<FamilyCircleScreen>
    with TickerProviderStateMixin {
  late final FamilyCircleViewModel _vm = FamilyCircleViewModel(
    repository: FamilyRepository(),
  );

  final MapController _mapController = MapController();

  AnimationController? _flyController;

  final DraggableScrollableController _sheetController =
  DraggableScrollableController();

  // Ступени раскрытия карточки:
  // 1 — свёрнутая, 2 — промежуточная, 3 — на весь экран (карточка участника)
  static const double _collapsedSheetSize = 0.15;
  static const double _middleSheetSize = 0.4;

  bool _isSheetExpanded = false;

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message)),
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

  void _openChat() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FamilyChatScreen()),
    );
  }

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetChanged);

    _vm.onMessage = _showMessage;
    _vm.onFlyTo = _flyTo;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _vm.init();
    });
  }

  @override
  void dispose() {
    _vm.onMessage = null;
    _vm.onFlyTo = null;
    _vm.dispose();
    _sheetController.removeListener(_onSheetChanged);
    _sheetController.dispose();
    _flyController?.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Widget _buildBottomArea() {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.75,
            child: DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: _collapsedSheetSize,
              minChildSize: _collapsedSheetSize,
              maxChildSize: _vm.openMemberIndex == null
                  ? _middleSheetSize
                  : 1.0,
              snap: true,
              snapSizes: const [
                _collapsedSheetSize,
                _middleSheetSize,
              ],
              builder: (context, scrollController) {
                if (_sheetController.isAttached) {
                  debugPrint('sheet size: ${_sheetController.size}, '
                      'openMemberIndex: ${_vm.openMemberIndex}');
                }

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
                        repository: _vm.repository,
                        isPlacingZone: _vm.isPlacingZone,
                        openMemberIndex: _vm.openMemberIndex,
                        isExpanded: _isSheetExpanded,
                        onExpand: _expandSheet,
                        onOpenFullHistory: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LocationHistoryScreen(
                                historyRepository:
                                _vm.repository.historyRepository,
                                zoneRepository:
                                _vm.repository.zoneRepository,
                              ),
                            ),
                          );
                        },
                        onOtherMemberHistory: (name) => _showMessage(
                          'История перемещений $name — подключим, '
                              'когда будет бэкенд',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          ActionPanel(
            canListenAround: _vm.canListenAround,
            isPlacingZone: _vm.isPlacingZone,
            movingZoneId: _vm.movingZoneId,
            onSignal: () => _showMessage(
              'Громкий сигнал — подключим, когда будет бэкенд',
            ),
            onChat: _openChat,
            onListen: () => _showMessage(
              'Звук вокруг — подключим, когда будет бэкенд',
            ),
            onZoneToggle: _vm.toggleZoneMode,
          ),
          // Подложка под системный зазор того же цвета, что и панель
          Container(
            color: Colors.white,
            height: bottomInset,
          ),
        ],
      ),
    );
  }

  List<Marker> get _memberMarkers {
    return [
      if (_vm.myLocation != null)
        Marker(
          point: _vm.myLocation!,
          width: 36,
          height: 36,
          alignment: Alignment.center,
          child: GestureDetector(
            onTap: _vm.pulseMyLocation,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(_vm.myLocationPulse),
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

      for (final member in _vm.members)
        if (member.point != null)
          Marker(
            point: member.point!,
            width: 36,
            height: 36,
            alignment: Alignment.center,
            child: GestureDetector(
              onTap: () => _vm.openMemberCard(_vm.members.indexOf(member)),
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

      for (final zone in _vm.zones)
        Marker(
          point: zone.center,
          width: 140,
          height: 56,
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () => showZoneEditDialog(
              context: context,
              zone: zone,
              onSave: (name, radius) =>
                  _vm.updateZone(zone.id, name: name, radiusMeters: radius),
              onStartMoving: () => _vm.startMovingZone(zone.id),
              onRemove: () => showZoneRemoveDialog(
                context: context,
                zone: zone,
                onRemove: () => _vm.removeZone(zone.id),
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
                    if (_vm.membersInZone(zone).isNotEmpty)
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
                            _vm.membersInZone(zone)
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
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        return Scaffold(
          body: Stack(
            children: [
              if (!_vm.ready)
                const Center(child: CircularProgressIndicator())
              else
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter:
                    _vm.myLocation ?? FamilyCircleViewModel.spbCenter,
                    initialZoom: _vm.myLocation != null ? 16 : 13,
                    onTap: (tapPosition, point) {
                      if (_vm.movingZoneId != null) {
                        _vm.moveZoneCenterTo(point);
                      } else if (_vm.isPlacingZone) {
                        showZoneCreateDialog(
                          context: context,
                          point: point,
                          onSave: (name, radius) =>
                              _vm.addZone(name, point, radius),
                        );
                      } else {
                        // Тап по карте — просто сворачиваем панель,
                        // выбранный участник сохраняется
                        _collapseSheet();
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.green_circle',
                    ),
                    CircleLayer(
                      circles: [
                        for (final zone in _vm.zones)
                          CircleMarker(
                            point: zone.center,
                            radius: zone.radiusMeters.toDouble(),
                            useRadiusInMeter: true,
                            color: _vm.membersInZone(zone).isNotEmpty
                                ? AppColors.mint.withValues(alpha: 0.30)
                                : AppColors.mint.withValues(alpha: 0.15),
                            borderColor: _vm.membersInZone(zone).isNotEmpty
                                ? AppColors.mint
                                : AppColors.mint.withValues(alpha: 0.6),
                            borderStrokeWidth:
                            _vm.membersInZone(zone).isNotEmpty ? 4 : 2,
                          ),
                      ],
                    ),
                    MarkerLayer(markers: _memberMarkers),
                  ],
                ),

              SafeArea(
                child: Padding(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                                        builder: (_) =>
                                        const NotificationsScreen(),
                                      ),
                                    );
                                    _vm.markNotificationsRead();
                                  },
                                ),
                                if (_vm.unreadNotifications > 0)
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
                                        '${_vm.unreadNotifications}',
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

              MemberAvatarColumn(
                members: _vm.members,
                selectedIndex: _vm.selectedMemberIndex,
                onMemberTap: (index) {
                  final isSameOpen =
                      _vm.selectedMemberIndex == index &&
                          _vm.openMemberIndex != null;

                  if (isSameOpen) {
                    // Повторный тап по той же аватарке — закрыть карточку
                    _vm.closeMemberCard();
                    _collapseSheet();
                  } else {
                    _vm.openMemberCard(index);
                    _sheetController.animateTo(
                      _middleSheetSize,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  }
                },
              ),

              SosButton(
                onSend: () =>
                    _showMessage('SOS — подключим, когда будет бэкенд'),
              ),

              _buildBottomArea(),
            ],
          ),
        );
      },
    );
  }
}
