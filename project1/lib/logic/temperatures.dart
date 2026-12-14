import '../models/temperature_annuelle.dart';

String diffDepuis(List<TemperatureAnnuelle> l) {
  if (l.isEmpty) return "Aucune donnée disponible";
  if (l.length<20) return "Trop peu d'années se sont écoulées pour calculer un changement significatif.\n";

  double moyDeb = 0.0;
  double moyFin = 0.0;
  for (int i=0; i<10; i++) {
    moyDeb += l[i].temp;
    moyFin += l[l.length-1-i].temp;
  }
  double res = (moyFin - moyDeb)/10;
  if (res==0.0) 
    return "Entre ${l.first.annee} et ${l.last.annee}, la température moyenne n'a pas changée.";
  String diff = res>0 ? "réchauffée" : "rafraîchie";
  return "Entre ${l.first.annee} et ${l.last.annee}, la température moyenne s'est $diff de ${res.toStringAsFixed(1)}°C";
}
