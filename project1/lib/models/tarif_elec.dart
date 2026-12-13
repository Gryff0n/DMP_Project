class TarifElec {
  final double prixKwhTtc;      // €/kWh TTC
  final double abonnementTtc;   // €/an TTC
  final int puissanceKva;
  final DateTime depuis;

  const TarifElec({
    required this.prixKwhTtc,
    required this.abonnementTtc,
    required this.puissanceKva,
    required this.depuis,
  });
}