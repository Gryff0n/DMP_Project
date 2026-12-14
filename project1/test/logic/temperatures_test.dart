import 'package:flutter_test/flutter_test.dart';
import '../../lib/logic/temperatures.dart';
import '../../lib/models/temperature_annuelle.dart';

List<TemperatureAnnuelle> temps(List<double> temperatures) => [
  for (var i=0; i<temperatures.length; i++)
    TemperatureAnnuelle(1981+i, temperatures[i])
];

void main() {
  group('diffDepuis', () {

    test('Vide', () => expect(diffDepuis([]), "Aucune donnée disponible"));

    test('Moins de 20 années', () {
      final tab = temps(List.filled(19, 6.7));
      expect(diffDepuis(tab), contains("Trop peu d'années"));
    });

    test('Pile 20 années sans diff (on commence à calculer la diff)', () {
      final tab = temps(List.filled(20, 6.7));
      expect(diffDepuis(tab), contains("Entre 1981 et 2000, la température moyenne n'a pas changée."));
    });

    test('Pile 20 années avec différence positive', () {
      final tab = temps([
        ...List.filled(10, 12.3),
        ...List.filled(10, 15.7)]);
      expect(diffDepuis(tab), contains("Entre 1981 et 2000, la température moyenne s'est réchauffée de 3.4°C"));
    });

    test('Pile 20 années avec différence négative', () {
      final tab = temps([
        ...List.filled(10, 15.7),
        ...List.filled(10, 12.3)]);
      expect(diffDepuis(tab), contains("Entre 1981 et 2000, la température moyenne s'est rafraîchie de -3.4°C"));
    });

  });
}