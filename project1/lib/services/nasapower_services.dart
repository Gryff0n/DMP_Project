import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/temperature_annuelle.dart';
import '../models/place.dart';

class NasaPowerServices {

  static const int depuis = 1981;
  final http.Client client;
  final SharedPreferencesAsync prefs;
  
  NasaPowerServices({required this.client, required this.prefs});

  Future<Temperatures> temperatures(LatLng point) async {
    // On enlève de la précision avec toStringAsFixed car power renvoie dans un rayon de quelques kms
    final lat = point.latitude.toStringAsFixed(2);
    final lon = point.longitude.toStringAsFixed(2);
    final fin = DateTime.now().year-1;
    final cle = 't2m_${lat}_${lon}_$fin';

    final enCache = await prefs.getString(cle);
    if (enCache!=null) {
      return Temperatures(lireRep(enCache), fromCache: true);
    }
//https://power.larc.nasa.gov/api/temporal/monthly/point?parameters=T2M&community=RE&latitude=..&longitude=..&start=1981&end=2025&format=JSON
    final uri = Uri.https('power.larc.nasa.gov', '/api/temporal/monthly/point', {
      'parameters': 'T2M',
      'community': 'RE',
      'latitude': lat,
      'longitude': lon,
      'start': '$depuis',
      'end': '$fin',
      'format': 'JSON',
    }); 

    final rep = await client.get(uri);
    if (rep.statusCode != 200) {
      throw Exception('Erreur de NASA POWER (${rep.statusCode})');
    }

    final annees = lireRep(rep.body);
    if (annees.isEmpty) throw Exception('Aucune données reçues pour ce lieu');
    if (annees.last.annee==fin) await prefs.setString(cle, rep.body); // Si on a une série entière on stocke dans le cache

    return Temperatures(annees, fromCache: false);
  }



  static List<TemperatureAnnuelle> lireRep(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final t2m = json['properties']['parameter']['T2M'] as Map<String, dynamic>;
    return [
      for (final elem in t2m.entries) /*Req MONTHLY possède un 13e mois = moy année*/
        if (elem.key.endsWith('13') && elem.value!=-999)
          TemperatureAnnuelle(int.parse(elem.key.substring(0, 4)),
          (elem.value as num).toDouble()),
    ]..sort((a, b) => a.annee.compareTo(b.annee));
  }
}