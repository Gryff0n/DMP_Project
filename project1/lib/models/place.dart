import 'package:latlong2/latlong.dart';

class Place {
  final String name;
  final LatLng point;
  final Map<String, String> details;

  const Place({required this.name, required this.point, this.details = const {}});
}