import 'package:latlong2/latlong.dart';

const _distance = Distance();

double distanceMeters(LatLng a, LatLng b) =>
    _distance.as(LengthUnit.Meter, a, b);
