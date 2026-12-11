class TemperatureAnnuelle {
  final int annee;
  final double temp;

  TemperatureAnnuelle(this.annee, this.temp);
}

class Temperatures {
  final List<TemperatureAnnuelle> annees;
  final bool fromCache;

  Temperatures(this.annees, {required this.fromCache});
}