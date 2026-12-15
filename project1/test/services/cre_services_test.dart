import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:project1/services/cre_services.dart';

//Pour fake le client donné à la requète
class MockHttpClient extends Mock implements http.Client {}

/// Une ligne du jeu de données CRE (tarif Base)
Map<String, dynamic> ligne(String debut, String? fin, double prix, {double fixe = 150.0, int kva = 6}) => {
      'DATE_DEBUT': debut,
      'DATE_FIN': fin,
      'P_SOUSCRITE': kva,
      'PART_VARIABLE_TTC': prix,
      'PART_FIXE_TTC': fixe,
    };

String simuJson(List<Map<String, dynamic>> lignes) => jsonEncode({'data': lignes});

void main() {
  late MockHttpClient client;
  late CreServices service;

  final jour = DateTime(2026, 6, 1);

  // Mocktail n'a pas de valeur 'toute prete' pour Uri donc on lui en fourni une pour les calls Client.get(any()) par ex
  setUpAll(() => registerFallbackValue(Uri()));

  setUp(() {
    client = MockHttpClient();
    service = CreServices(client: client);
  });

  void repondre(String body, [int code = 200]) => when(() => client.get(any())).thenAnswer((_) async => http.Response(body, code));

  group('lireRep', () {
    test('Retient la ligne en vigueur, DATE_FIN absente', () {
      final t = CreServices.lireRep(simuJson([ligne('2025-08-01', null, 0.1952, fixe: 160.5)]), jour);
      expect(t.prixKwhTtc, 0.1952);
      expect(t.abonnementTtc, 160.5);
      expect(t.puissanceKva, 6);
      expect(t.depuis, DateTime(2025, 8, 1));
    });
    test('Ignore une ligne expirée', () {
      final body = simuJson([
        ligne('2023-01-01', '2024-12-31', 0.10),
        ligne('2025-01-01', null, 0.20),
      ]);
      expect(CreServices.lireRep(body, jour).prixKwhTtc, 0.20);
    });
    test('Ignore une ligne qui n\'est pas encore en vigueur', () {
      final body = simuJson([
        ligne('2027-01-01', null, 0.30),
        ligne('2025-01-01', null, 0.20),
      ]);
      expect(CreServices.lireRep(body, jour).prixKwhTtc, 0.20);
    });
    test('Si plusieurs lignes se chevauchent, la plus récente gagne (quel que soit l\'ordre)', () {
      final ancienne = ligne('2025-01-01', null, 0.20);
      final recente = ligne('2025-08-01', null, 0.25);
      expect(CreServices.lireRep(simuJson([recente, ancienne]), jour).prixKwhTtc, 0.25);
      expect(CreServices.lireRep(simuJson([ancienne, recente]), jour).prixKwhTtc, 0.25);
    });
    test('Exception si aucun tarif en vigueur', () {
      final body = simuJson([ligne('2023-01-01', '2024-12-31', 0.10)]);
      expect(() => CreServices.lireRep(body, jour), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('Aucun tarif'))));
    });
    test('Exception si aucune ligne', () {
      expect(() => CreServices.lireRep(simuJson([]), jour), throwsA(isA<Exception>()));
    });
  });

  group('tarifBase', () {
    test('Renvoie le tarif en vigueur aujourd\'hui', () async {
      repondre(simuJson([ligne('2000-01-01', null, 0.2516)]));
      final t = await service.tarifBase(6);
      expect(t.prixKwhTtc, 0.2516);
    });
    test('Appel Api utilise les bons paramètres', () async {
      repondre(simuJson([ligne('2000-01-01', null, 0.2516, kva: 9)]));
      await service.tarifBase(9);
      final uri = verify(() => client.get(captureAny())).captured.single as Uri;
      expect(uri.scheme, 'https');
      expect(uri.host, 'tabular-api.data.gouv.fr');
      expect(uri.path, startsWith('/api/resources/'));
      expect(uri.path, endsWith('/data/'));
      expect(uri.queryParameters['P_SOUSCRITE__exact'], '9');
      expect(uri.queryParameters['DATE_DEBUT__sort'], 'desc');
    });
    test('Exception si code != 200', () async {
      repondre('Erreur serveur', 500);
      await expectLater(service.tarifBase(6), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('500'))));
    });
  });
}