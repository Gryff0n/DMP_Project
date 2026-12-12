// ignore_for_file: curly_braces_in_flow_control_structures

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/place.dart';

class NominatimServices {
  final http.Client client;
  final Map<String, String> headers;

  NominatimServices({required this.client, this.headers = const {}});

  Future<List<Place>> search(String query) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', { //on créé l'uri
      'q': query,
      'format': 'json',
      'limit': '5',   //on récupère 5 propositions a afficher dans la liste
      'addressdetails': '1', //on active les tags ville, numéro adresse etc pour mapper dans une variable
    });

    final response = await client.get(uri, headers: headers);
    //200 = success, donc si pas 200 => erreur
    if (response.statusCode != 200)
      throw Exception('Erreur du service de recherche (${response.statusCode})');

    final res = jsonDecode(response.body) as List<dynamic>;
    return res.map((r) => Place(
      name: r['display_name'] as String,
      point: LatLng(double.parse(r['lat'] as String), double.parse(r['lon'] as String)),
      details: _mapDetails(r['address']),
    )).toList();
  }

  Map<String, String> _mapDetails(dynamic response) {
    if (response is! Map) return {};
    return response.map((cle, valeur) => MapEntry(cle.toString(), valeur.toString()));
  }

  Future<Place?> pointToAddr(LatLng point) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', { //on créé l'uri
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'format': 'json',
    });

    final response = await client.get(uri, headers: headers);
    if (response.statusCode != 200)
      throw Exception('Erreur du service de recherche inversée (${response.statusCode})');


    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final name = data['display_name'] as String?;
    if (name==null) return null; //pas d'adresse ici

    return Place(name: name, point: point, details: _mapDetails(data['address']));
  }

}