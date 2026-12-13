import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ensoleillement.dart';

class NasaPowerEnsoleillementServices {
  final http.Client client;
  final SharedPreferencesAsync prefs;

  NasaPowerEnsoleillementServices({required this.client, required this.prefs});

  static const _mois = {'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'};

  Future<Ensoleillement> ensoleillement(LatLng point) async {
    final lat = point.latitude.toStringAsFixed(1);
    final lon = point.longitude.toStringAsFixed(1);
    final cle = 'enso_${lat}_$lon';

    final enCache = await prefs.getString(cle);
    if (enCache!=null) {
      return Ensoleillement(lireRep(enCache), fromCache: true);
    }

    final uri = Uri.https('power.larc.nasa.gov', '/api/temporal/climatology/point', {
      'parameters': 'ALLSKY_SFC_SW_DWN', //On ne choisi pas CLRSKY car trop optimiste
      'community': 'RE',
      'latitude': lat,
      'longitude': lon,
      'format': 'JSON',
    });

    final rep = await client.get(uri);
    if (rep.statusCode!=200) {
      throw Exception('Erreur de NASA POWER (${rep.statusCode})');
    }

    final mensuel = lireRep(rep.body);
    await prefs.setString(cle, rep.body);
    return Ensoleillement(mensuel, fromCache: false);
  }

    static List<double> lireRep(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final p = json['properties']['parameter']['ALLSKY_SFC_SW_DWN'] as Map<String, dynamic>;
    final valeurs = [for (final m in _mois) (p[m] as num).toDouble()];
    if (valeurs.any((v) => v==-999)) throw Exception('Il manque des données pour ce lieu');
    return valeurs;
    }
}