import 'package:latlong2/latlong.dart';

class Member {
  Member({
    required this.id,
    required this.name,
    required this.initials,
    required this.isChild,
    required this.battery,
    required this.address,
    required this.point,
  });

  final String id;
  final String name;
  final String initials;
  final bool isChild;
  final int battery;
  final String address;

  LatLng? point;
}