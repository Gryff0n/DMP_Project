import 'package:flutter_test/flutter_test.dart';
import '../../lib/constants/solaire.dart';
import '../../lib/logic/rentabilite.dart';


Hypotheses _simple({
  double cout = 1000,
  double autoconso = 0.5,
  double prixKwh = 0.2,
  double tarifRachat = 0.10,
  double degradation = 0.0,
  double evolutionPrix = 0.0,
}) => Hypotheses(cout: cout, autoconso: autoconso, prixKwh: prixKwh, tarifRachat: tarifRachat, degradation: degradation, evolutionPrix: evolutionPrix);



void main() {
  group('prixInstallation (données)', () {
    test('Au moins deux valeurs à comparer', () => expect(prixParKwc.length, greaterThanOrEqualTo(2)));
    test('Triées par puissances croissante', () {
      for (var i=0; i<prixParKwc.length-1; i++)
        expect(prixParKwc[i+1].$1, greaterThan(prixParKwc[i].$1));
    });
    test('Prix positifs', () {
      for (var i=0; i<prixParKwc.length; i++)
        expect(prixParKwc[i].$2, greaterThan(0));
      });
  });

  group('prixInstallation', () {
    test('0kwc = prix nul', () => expect(prixInstallation(0), 0.0));
  });

  group('hypotheses', () {
    test('On se sert bien des constantes si vides', () {
      const h = Hypotheses(cout: 6700, autoconso: 69, prixKwh: 0.18);
      expect(h.tarifRachat, tarifRachatSurplus);
      expect(h.degradation, degradationAnnuelle);
      expect(h.evolutionPrix, evolutionPrixElec);
    });
    test('Les valeurs données prennent le dessus', () {
      const h = Hypotheses(cout: 6700, autoconso: 69, prixKwh: 0.18, tarifRachat: 0.2, degradation: 0.03, evolutionPrix: 0.04);
      expect(h.tarifRachat, 0.2);
      expect(h.degradation, 0.03);
      expect(h.evolutionPrix, 0.04);
    });

  });

  group('gainAnnee', () {
    test('Pas de production = pas de gains', () => expect(gainAnnee(0,_simple(),1).roundToDouble(), 0));
    test('Calcul bien égal à prod * (autoconso * prix + (1-autoconso) * rachat )', () => expect(gainAnnee(1000,_simple(),1).roundToDouble(), 150));// 1000 * (0.5*0.2+0.5*0.10) = 150
    test('100% autoconso', () => expect(gainAnnee(1000,_simple(autoconso: 1),1).roundToDouble(), 200));
    test('0% autoconso', () => expect(gainAnnee(1000,_simple(autoconso: 0),1).roundToDouble(), 100));

    test('Dégradation affecte bien la rentabilité', () => expect(gainAnnee(1000,_simple(degradation: 0.01),10).roundToDouble(), lessThan(150)));
    test('Augmentation du prix augment de gain', () => expect(gainAnnee(1000,_simple(evolutionPrix: 0.01),10).roundToDouble(), greaterThan(150)));
    test('Pas de dégradation ni evolution alors constant', () => expect(gainAnnee(1000,_simple(),10).roundToDouble(), 150));    
  });

  group('calculRentabilite', () {
    test('gainAnnee1 correspond bien', () {
      final r = calculerRentabilite(1000, _simple());
      expect(r.gainAnnee1, gainAnnee(1000, _simple(), 1));
    });
    test('On utilise bien la constante horizonAnnees', () => expect(calculerRentabilite(1000, _simple()).gainsCumules.length, horizonAnnees));
    test('On peut remplacer horizonAnnees par une variable donnée', () => expect(calculerRentabilite(1000, _simple(), horizon: 50).gainsCumules.length, 50));
    test('Horizon null, on ne fait rien', () {
      final r = calculerRentabilite(1000, _simple(), horizon: 0);
      expect(r.gainsCumules, isEmpty);
      expect(r.retourAns, isNull);
    });
    test('Pas amorti avant l\'horizon donc empty', () {
      final r = calculerRentabilite(1000, _simple(), horizon: 2);
      expect(r.retourAns, isNull);
      expect(r.gainsCumules.last, lessThan(0));
    });
    test('Amorti a l\'horizon', () {
      final r = calculerRentabilite(1000, _simple(), horizon: 4);
      expect(r.retourAns, isNull);
    });
    test('Aucun cout donc renta immédiate', () {
      final r = calculerRentabilite(1000, _simple(cout: 0.0), horizon: 4);
      expect(r.retourAns, 0.0);
    });
    test('Frais rentabilisés donc gainCumules positifs à la fin', () {
      final r = calculerRentabilite(1000, _simple(cout: 10.0), horizon: 10);
      expect(r.gainsCumules.last, greaterThan(0));
    });
  }); 

}