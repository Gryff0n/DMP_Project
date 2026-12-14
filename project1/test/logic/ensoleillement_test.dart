import 'package:flutter_test/flutter_test.dart';
import '../../lib/logic/ensoleillement.dart';

main() {
  group('jours', () { 
    test('Contient douze mois', () => expect(jours.length, 12));
    test('365 jours au total', () => expect(jours.reduce((a,b) => a+b), 365));
  });

  group('kwc', () {
    test('Rendement par défaut = 20%', () => expect(kwc(1), 0.2));
    test('Rendement donné en param prends le relais', () => expect(kwc(15,rendement: 0.5), 7.5));
    test('Surface nulle = aucune puisance cote crete', () => expect(kwc(0), 0.0));
    test('Surface nulle rendement bon = toujours aucune puisance cote crete', () => expect(kwc(0,rendement: 1.5), 0.0));
  });

  group('prodMensuelle', () {
    test('Retourne bien une valeur par mois', () {
      final tab = prodMensuelle(List.filled(12, 6.9), 1);
      expect(tab.length, 12);
    });

    test('Calcul bien égal à ensoleillement * nbJours * kwc * PR (de base 80%)', () {
      final tab = prodMensuelle(List.filled(12, 5.0), 3);
      expect(tab[0], 5*31*3*0.8); // Janvier 31 jours
      expect(tab[1], 5*28*3*0.8); // Février 28 jours
      expect(tab[3], 5*30*3*0.8); // Avrail 30 jours
    });

    test('Un PR donné prévaut', () {
      final tab = prodMensuelle(List.filled(12, 5.0), 3, pr: 1.0);
      expect(tab[0], 5*31*3*1);
    });

    test('N\'altère pas les données d\'entrée', () {
      List<double> tab = List.filled(12, 5.0);
      prodMensuelle(tab, 3.0);
      expect(tab, List.filled(12, 5.0));
    });
  });

  group('prodAnuelle', () {
    test('Fais bien la somme des 12 mois', () {
      final mensuelle = [for (var i=0; i<12; i++) i.toDouble()*10];
      expect(prodAnnuelle(mensuelle), 660.0);
    });

    test('Procution nulle', () {
      final mensuelle = List.filled(12, 0.0);
      expect(prodAnnuelle(mensuelle), 0.0);
    });
  });
}