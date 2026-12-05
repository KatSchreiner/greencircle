import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';

class FamilyCircleScreen extends StatefulWidget {
  const FamilyCircleScreen({super.key});

  @override
  State<FamilyCircleScreen> createState() => _FamilyCircleScreenState();
}

class _FamilyCircleScreenState extends State<FamilyCircleScreen> {
  static const _spbCenter = LatLng(59.9343, 30.3351);

  final List<_Member> _members = const [
    _Member(name: 'Ты', initials: 'Я', isChild: false, battery: null, point: null),
    _Member(name: 'Мама', initials: 'М', isChild: false, battery: 68, point: LatLng(59.9343, 30.3351)),
    _Member(name: 'Папа', initials: 'П', isChild: false, battery: 23, point: LatLng(59.9390, 30.3158)),
    _Member(name: 'Саша', initials: 'С', isChild: true, battery: 41, point: LatLng(59.9410, 30.3300)),
  ];

  int? _selectedMemberIndex;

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

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: isDanger ? Colors.redAccent : AppColors.primaryText,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDanger ? Colors.redAccent : AppColors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Marker> get _memberMarkers {
    return [
      for (final member in _members)
        if (member.point != null)
          Marker(
            point: member.point!,
            width: 36,
            height: 36,
            alignment: Alignment.center,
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
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            options: const MapOptions(
              initialCenter: _spbCenter,
              initialZoom: 13,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.green_circle',
              ),
              MarkerLayer(markers: _memberMarkers),
            ],
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                          icon: Icons.emergency_rounded,
                          label: 'SOS',
                          isDanger: true,
                          onTap: () => _showStub('SOS'),
                        ),
                      ),
                      if (_hasRemoteMemberSelected)
                        Expanded(
                          child: _buildActionButton(
                            icon: Icons.message_outlined,
                            label: 'Написать',
                            onTap: () => _showStub('Написать ${_selectedMember!.name}'),
                          ),
                        ),
                      if (_hasRemoteMemberSelected)
                        Expanded(
                          child: _buildActionButton(
                            icon: Icons.battery_5_bar_rounded,
                            label: 'Заряд',
                            onTap: () => _showStub(
                              'Заряд ${_selectedMember!.name}: ${_selectedMember!.battery}%',
                            ),
                          ),
                        ),
                      if (_canListenAround)
                        Expanded(
                          child: _buildActionButton(
                            icon: Icons.hearing_rounded,
                            label: 'Звук вокруг',
                            onTap: () => _showStub('Звук вокруг'),
                          ),
                        ),
                    ],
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
