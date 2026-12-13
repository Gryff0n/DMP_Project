import '../constants/solaire.dart';

double prixInstallation(double kwc) {
  final pts = prixParKwc;
  if (kwc <= pts.first.$1) return kwc * pts.first.$2;
  if (kwc >= pts.last.$1) return kwc * pts.last.$2;
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i], b = pts[i + 1];
    if (kwc <= b.$1) {
      final t = (kwc - a.$1) / (b.$1 - a.$1);
      return kwc * (a.$2 + t * (b.$2 - a.$2));
    }
  }
  return kwc * pts.last.$2;
}

class Hypotheses {
  final double cout;          // € (devis)
  final double autoconso;     // 0..1
  final double prixKwh;       // € TTC (CRE)
  final double tarifRachat;   // €/kWh
  final double degradation;   // /an
  final double evolutionPrix; // /an

  const Hypotheses({
    required this.cout,
    required this.autoconso,
    required this.prixKwh,
    this.tarifRachat = tarifRachatSurplus,
    this.degradation = degradationAnnuelle,
    this.evolutionPrix = evolutionPrixElec,
  });
}

class Rentabilite {
  final double gainAnnee1;
  final double? retourAns;        // null : jamais amorti sur l'horizon
  final List<double> gainsCumules; // net du coût, année 1..horizon

  const Rentabilite(this.gainAnnee1, this.retourAns, this.gainsCumules);
}

/// Gain de l'année [n] (n >= 1) : chaque kWh autoconsommé évite d'acheter
/// au prix du réseau, chaque kWh injecté est payé au tarif de rachat.
double gainAnnee(double prodAnnee1, Hypotheses h, int n) {
  final prod = prodAnnee1 * _pow(1 - h.degradation, n - 1);
  final prix = h.prixKwh * _pow(1 + h.evolutionPrix, n - 1);
  return prod * (h.autoconso * prix + (1 - h.autoconso) * h.tarifRachat);
}

Rentabilite calculerRentabilite(double prodAnnee1, Hypotheses h, {int horizon = horizonAnnees}) {
  final cumules = <double>[];
  double cumul = -h.cout;
  double? retour;
  for (var n = 1; n <= horizon; n++) {
    final g = gainAnnee(prodAnnee1, h, n);
    final avant = cumul;
    cumul += g;
    cumules.add(cumul);
    // Premier passage au-dessus de 0 : on interpole dans l'année pour une durée fractionnaire
    if (retour == null && cumul >= 0) retour = (n - 1) + (-avant / g);
  }
  return Rentabilite(gainAnnee(prodAnnee1, h, 1), retour, cumules);
}

double _pow(double base, int exp) {
  double r = 1;
  for (var i = 0; i < exp; i++) {
    r *= base;
  }
  return r;
}