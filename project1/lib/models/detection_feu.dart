class DetectionFeu {
  final double lat;
  final double lon;
  final String date;     // acq_date, AAAA-MM-JJ
  final double? frp;     // puissanc du feu absente parfois
  final String confidence;

  const DetectionFeu({
    required this.lat,
    required this.lon,
    required this.date,
    this.frp,
    this.confidence = '',
  });
}