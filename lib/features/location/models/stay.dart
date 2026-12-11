import 'package:latlong2/latlong.dart';

class Stay {
  const Stay({
    required this.start,
    required this.end,
    required this.point,
    required this.zoneName,
  });

  final DateTime start;
  final DateTime end;
  final LatLng point;
  final String zoneName;
}
