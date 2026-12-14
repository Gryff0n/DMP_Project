import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/constants/feux.dart';
import '../../lib/logic/feux.dart';
import '../../lib/models/detection_feu.dart';

DetectionFeu _d(String date, [double? frp]) => DetectionFeu(lat: 0.0, lon: 0.0, date: date, frp: frp);

List<double> _decoupe(String s) => s.split(',').map(double.parse).toList();

main() {
  group('constantes', () {
    test('Cap jours par requetes respecté', () => expect(maxJoursParRequete, inInclusiveRange(1, 5)));
    test('rayon & seuil positifs', () {
      expect(rayonFeuxKm, greaterThan(0));
      expect(joursNrt, greaterThan(0));
    });
    test('NRT & SP ont des sources distinctes', () {
      expect(sourceNrt, isNot(sourceSp));
      expect(sourceNrt, endsWith('_NRT'));
      expect(sourceSp, endsWith('_SP'));
    });
  });

  group('boite', () {
    test('equateur 1° ont ajoute juste 111.32km', () => expect(boite(0,0, 111.32), '-1.0000,-1.0000,1.0000,1.0000'));
    test('le rayon est bine pris en compte, rayon nul boite=point', () => expect(boite(1.8,5.8,0), '5.8000,1.8000,5.8000,1.8000'));
    test('ouest < est && sud < nord', () {
      final v = _decoupe(boite(6.7,12.0, rayonFeuxKm));
      expect(v[0], lessThan(v[2]));
      expect(v[1], lessThan(v[3]));
    });
    test('Le point est bien au centre de la boite', () {
      final v = _decoupe(boite(6.7,12.0, rayonFeuxKm));
      expect(((v[0]+v[2])/2), closeTo(12.0, 0.001));
      expect(((v[3]+v[1])/2), closeTo(6.7, 0.001));
    });
  });

  group('bornes', () {
    test('Nord +90° max', () => expect(_decoupe(boite(89.7, 0.0, 111.32))[3], 90.0));
    test('Sud -90° max', () => expect(_decoupe(boite(-89.7, 0.0, 111.32))[1], -90.0));
    test('Est +180° max', () => expect(_decoupe(boite(0, 179.8, 111.32))[2], 180.0));
    test('Ouest -180° max', () => expect(_decoupe(boite(0, -179.8, 111.32))[0], -180.0));
    test('On fait bien le tout le tour au pole', () {
      final v = _decoupe(boite(90,0.0, rayonFeuxKm));
      expect(v[0], -180.0);
      expect(v[2], 180.0);
    });
  });

  group('tranches', () {
    final debut = DateTime.utc(2025, 1, 1);
    DateTime ajoute(int jours) => debut.add(Duration(days: jours));
    test('Un seul jour = un tranche d\'un jour', () => expect(tranches(debut, debut), [(debut, 1)]));
    test('une tranche va jusqu\'à la limite de jours', () => expect(tranches(debut, ajoute(maxJoursParRequete-1)), [(debut, maxJoursParRequete)]));
    test('Si on dépasse la limite de jours, nouvelle tranche', () => expect(tranches(debut, ajoute(maxJoursParRequete)), [(debut, maxJoursParRequete),(ajoute(maxJoursParRequete), 1)]));
    test('Si on dépasse beaucoup limite de jours, nouvelles tranches dont seule la dernière peux ne pas être complète', () {
      final tab = tranches(debut, ajoute(16));
      for (var i=0; i<tab.length-2; i++) {
        expect(tab[i].$1, ajoute(i*maxJoursParRequete));
        expect(tab[i].$2, maxJoursParRequete);
      }
      expect(tab[tab.length-1].$2, lessThanOrEqualTo(maxJoursParRequete));
    });
    test('Changement mois', () {
      final tab = tranches(DateTime.utc(2025, 1, 28), DateTime.utc(2025, 2, 4));
      expect(tab.length, 2);
      expect(tab.first.$1, DateTime.utc(2025, 1, 28));
      expect(tab.last.$1, DateTime.utc(2025, 2, 2));
    });
    test('Changement mois', () {
      final tab = tranches(DateTime.utc(2025, 12, 28), DateTime.utc(2026, 1, 4));
      expect(tab.length, 2);
      expect(tab.first.$1, DateTime.utc(2025, 12, 28));
      expect(tab.last.$1, DateTime.utc(2026, 1, 2));
    });
  });

  group('choisirSource', () {
    final auj = DateTime.utc(2026, 12, 14);
    test('Un seul jour', () => expect(choisirSource(auj, auj), sourceNrt));
    test('Une semaine', () => expect(choisirSource(auj.subtract(const Duration(days: 7)), auj), sourceNrt));
    test('Pile la limite joursNrt', () => expect(choisirSource(auj.subtract(const Duration(days: joursNrt)), auj), sourceNrt));
    test('joursNrt+1 = on bascule sur SP', () => expect(choisirSource(auj.subtract(const Duration(days: joursNrt+1)), auj), sourceSp));
    test('Un an entier', () => expect(choisirSource(auj.subtract(const Duration(days: 366)), auj), sourceSp));
  });

  group('statsFeux', () {
    test('Si la liste est vide', () {
      final tab = statsFeux([]);
      expect(tab.total, 0);
      expect(tab.jourActif, isNull);
      expect(tab.nbJourActif, 0);
      expect(tab.frpMax, isNull);
    });
    test('Si la liste contient une détéction', () {
      final tab = statsFeux([_d('2026-06-06', 12.5)]);
      expect(tab.total, 1);
      expect(tab.jourActif, '2026-06-06');
      expect(tab.nbJourActif, 1);
      expect(tab.frpMax, 12.5);
    });
    test('Test jour plus actif && frpMax null car aucune valeur', () {
      final tab = statsFeux([
        _d('2026-01-12'),
        _d('2026-06-22'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        ]);
      expect(tab.total, 5);
      expect(tab.jourActif, '2026-07-06');
      expect(tab.nbJourActif, 3);
      expect(tab.frpMax, isNull);
    });
    test('Pas forcément le dernier qui est le plus actif', () {
      final tab = statsFeux([
        _d('2026-01-12'),
        _d('2026-06-22'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        _d('2026-08-19'),
        _d('2026-08-19'),
        _d('2026-11-01'),
        ]);
      expect(tab.total, 8);
      expect(tab.jourActif, '2026-07-06');
      expect(tab.nbJourActif, 3);
    });
    test('Si égalité on prends le premier trouvé', () {
      final tab = statsFeux([
        _d('2026-08-19'),
        _d('2026-06-22'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        _d('2026-07-06'),
        _d('2026-08-19'),
        _d('2026-08-19'),
        _d('2026-11-01'),
        ]);
      expect(tab.total, 8);
      expect(tab.jourActif, '2026-08-19');
      expect(tab.nbJourActif, 3);
    });
    test('On prends bien frpMax', () {
      final tab = statsFeux([
        _d('2026-08-19',6.7),
        _d('2026-06-22',69.0),
        _d('2026-08-19',4.20),
        _d('2026-11-01',11.5),
        ]);
      expect(tab.frpMax, 69.0);
    });
    test('Fonctionne même avec des valeurs manquantes', () {
      final tab = statsFeux([
        _d('2026-08-19'),
        _d('2026-06-22'),
        _d('2026-08-19',4.20),
        _d('2026-11-01'),
        ]);
      expect(tab.frpMax, 4.20);
    });
  });

  group('dateApi', () {
    test('Format AAAA-MM-JJ (ewww)', () => expect(dateApi(DateTime.utc(2025, 12, 24)), '2025-12-24'));
    test('Pas un copier-coller sale, on oublie pas le 0', () => expect(dateApi(DateTime.utc(2025, 1, 4)), '2025-01-04'));
    test('Date invalide se fait convertir', () => expect(dateApi(DateTime.utc(2025,13,32)), '2026-02-01'));
    test('Heure ne s\'ajoute pas car intule pour l\'app', () => expect(dateApi(DateTime.utc(2025,1,1,14,52,11)), '2025-01-01'));
  });

}