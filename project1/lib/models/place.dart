import 'package:latlong2/latlong.dart';

class Place {
  final String name;
  final LatLng point;
  final Map<String, String> details;

  const Place({required this.name, required this.point, this.details = const {}});


    //utilisé pour géolocator
  Map<String, dynamic> toJson() => {
        'name': name,
        'lat': point.latitude,
        'lon': point.longitude,
        'details': details,
      };

  factory Place.fromJson(Map<String, dynamic> json) => Place(
        name: json['name'] as String,
        point: LatLng(json['lat'] as double, json['lon'] as double),
        details: Map<String, String>.from(json['details'] as Map),
      );
}

