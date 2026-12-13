import 'dart:convert';
import 'package:http/http.dart' as http;
import '../logic/feux.dart';
import '../models/detection_feu.dart';

class FirmsServices {
  final http.Client client;
  final String cle;

  FirmsServices({required this.client, required this.cle});

  /// Détections dans un rectangle de ±[km] autour du point, de [debut] à [fin] (dates UTC).
  Future<List<DetectionFeu>> detections({
    required double lat,
    required double lon,
    required double km,
    required DateTime debut,
    required DateTime fin,
    required DateTime aujourdhui,
  }) async {
    if (cle.isEmpty) {
      throw Exception('Clé FIRMS absente : lancez avec --dart-define=FIRMS_KEY=...');
    }
    final zone = boite(lat, lon, km);

    // Une requête par tranche de 10 jours, en parallèle
    final reponses = await Future.wait([
      for (final (jour, nb) in tranches(debut, fin))
        _tranche(zone, choisirSource(jour.add(Duration(days: nb - 1)), aujourdhui), jour, nb),
    ]);
    return [for (final r in reponses) ...r];
  }

  Future<List<DetectionFeu>> _tranche(String zone, String source, DateTime jour, int nb) async {
    final uri = Uri.https('firms.modaps.eosdis.nasa.gov', '/api/area/csv/$cle/$source/$zone/$nb/${dateApi(jour)}');
    final rep = await client.get(uri);
    if (rep.statusCode != 200) {
      throw Exception('Erreur de NASA FIRMS (${rep.statusCode}) : ${rep.body.trim()}');
    }
    return lireCsv(rep.body);
  }

  /// Lit par nom de colonne, car les colonnes varient selon le capteur.
  static List<DetectionFeu> lireCsv(String body) {
    final lignes = const LineSplitter().convert(body.trim());
    if (lignes.isEmpty) return [];
    final entete = lignes.first.split(',');
    if (!entete.contains('latitude')) {
      // Une clé invalide ou une erreur renvoie du texte, pas un CSV
      throw Exception('Réponse FIRMS inattendue : ${lignes.first}');
    }
    final col = {for (var i = 0; i < entete.length; i++) entete[i]: i};

    return [
      for (final l in lignes.skip(1))
        if (l.trim().isNotEmpty) _ligne(l.split(','), col),
    ];
  }

  static DetectionFeu _ligne(List<String> c, Map<String, int> col) {
    String? v(String nom) => col[nom] == null ? null : c[col[nom]!];
    return DetectionFeu(
      lat: double.parse(v('latitude')!),
      lon: double.parse(v('longitude')!),
      date: v('acq_date') ?? '',
      frp: double.tryParse(v('frp') ?? ''),
      confidence: v('confidence') ?? '',
    );
  }
}