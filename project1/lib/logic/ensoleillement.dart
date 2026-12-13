const jours = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

// Rendement d'un module varie entre 18% et 23~24% pour les plus récents, considérons 20% comme un juste millieu
double kwc(double m2, {double rendement = 0.20}) => m2 * rendement;

List<double> prodMensuelle(List<double> ensoleillement, double kwc, {double pr=0.8}) {
  return [for (var i=0; i<12; i++) ensoleillement[i] * jours[i] * kwc * pr];
}

double prodAnnuelle(List <double> mensuelle) {
  double res = 0.0;
  for (int i=0; i<12; i++)
    res += mensuelle[i];
  return res;
}