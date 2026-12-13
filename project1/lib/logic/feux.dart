import 'dart:math';
import '../constants/feux.dart';
import '../models/detection_feu.dart';

const _kmParDegre = 111.32;

/// Rectangle de ±[km] autour du point, au format API : "ouest,sud,est,nord".
/// Un degré de latitude vaut ~111 km partout, mais un degré de longitude se réduit
/// de cos(latitude) : il faut donc élargir la boîte en longitude loin de l'équateur.
/// Limite : un rectangle qui franchit l'antiméridien (±180°) n'est pas géré.
String boite(double lat, double lon, double km) {
  final dLat = km / _kmParDegre;
  final dLon = km / (_kmParDegre * cos(lat * pi / 180));
  final ouest = (lon - dLon).clamp(-180.0, 180.0);
  final est = (lon + dLon).clamp(-180.0, 180.0);
  final sud = (lat - dLat).clamp(-90.0, 90.0);
  final nord = (lat + dLat).clamp(-90.0, 90.0);
  return [ouest, sud, est, nord].map((v) => v.toStringAsFixed(4)).join(',');
}

/// Découpe [debut..fin] (inclus, dates en UTC) en tranches de 10 jours maximum :
/// (premier jour, nombre de jours).
List<(DateTime, int)> tranches(DateTime debut, DateTime fin) {
  final res = <(DateTime, int)>[];
  var d = debut;
  while (!d.isAfter(fin)) {
    final reste = fin.difference(d).inDays + 1;
    final n = reste < maxJoursParRequete ? reste : maxJoursParRequete;
    res.add((d, n));
    d = d.add(Duration(days: n));
  }
  return res;
}

/// Archive (_SP) pour les tranches anciennes, temps réel (_NRT) pour les récentes.
String choisirSource(DateTime finTranche, DateTime aujourdhui) =>
    aujourdhui.difference(finTranche).inDays > joursNrt ? sourceSp : sourceNrt;

class StatsFeux {
  final int total;
  final String? jourActif;  // jour avec le plus de détections
  final int nbJourActif;
  final double? frpMax;     // détection la plus intense (MW)

  const StatsFeux(this.total, this.jourActif, this.nbJourActif, this.frpMax);
}

StatsFeux statsFeux(List<DetectionFeu> l) {
  final parJour = <String, int>{};
  double? frpMax;
  for (final d in l) {
    parJour[d.date] = (parJour[d.date] ?? 0) + 1;
    if (d.frp != null && (frpMax == null || d.frp! > frpMax)) frpMax = d.frp;
  }
  String? jour;
  var nb = 0;
  parJour.forEach((j, n) {
    if (n > nb) {
      jour = j;
      nb = n;
    }
  });
  return StatsFeux(l.length, jour, nb, frpMax);
}

String dateApi(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';