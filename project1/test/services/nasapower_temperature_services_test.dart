import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:project1/services/nasapower_temperature_services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../lib/models/temperature_annuelle.dart';
import 'package:mocktail/mocktail.dart';

//Pour fake le client donné à la requète
class MockHttpClient extends Mock implements http.Client {}
//Pour fake le cache
class MockPrefs extends Mock implements SharedPreferencesAsync {}

String simuJson(Map<String, num> t2m) => jsonEncode({'properties': {'parameter' : {'T2M': t2m}}});

void main() {
  late MockHttpClient client;
  late MockPrefs prefs;
  late NasaPowerTemperatureServices service;

  final fin = DateTime.parse('2026-12-14').year-1; //on remplace .now() pour éviter l'appel
  const point = LatLng(47.84535, 1.9325);
  final cle = 't2m_47.85_1.93_$fin';

  // Mocktail n'a pas de valeur 'toute prete' pour Uri donc on lui en fourni une pour les calls Client.get(any()) par ex
  setUpAll(() => registerFallbackValue(Uri()));

  setUp(() {
    client = MockHttpClient();
    prefs = MockPrefs();
    service = NasaPowerTemperatureServices(client: client, prefs: prefs);

    when(() => prefs.getString(any())).thenAnswer((_) async => null);
    when(() => prefs.setString(any(), any())).thenAnswer((_) async {});
  });

  void repondre(String body, [int code = 200]) => when(() => client.get(any())).thenAnswer((_) async => http.Response(body, code));

  group('lireRep', () {
    test('On ne prends que le 13e mois (moyenne de l\'année)', () {
      final body = simuJson({
        '202501': 3.15,
        '202502': 4.23,
        '202503': 7.82,
        '202504': 12.14,
        '202505': 15.14,
        '202506': 21.15,
        '202507': 21.42,
        '202508': 21.5,
        '202509': 16.25,
        '202510': 12.4,
        '202511': 8.07,
        '202512': 5.75,
        '202513': 12.46,
      });
      final annees = NasaPowerTemperatureServices.lireRep(body);
      expect(annees.length, 1);
      expect(annees.single.annee, 2025);
      expect(annees.single.temp, 12.46);
    });
    test('On ne prends que le 13e mois (moyenne de l\'année)', () {
      final body = simuJson({
        '202113': 11.27,
        '202213': -999,
        '202313': -999,
        '202413': 12.07,
        '202513': 12.46,
      });
      final annees = NasaPowerTemperatureServices.lireRep(body);
      expect(annees.length, 3);
    });
    test('Converti un int en double si besoin', () {
      final body = simuJson({
        '202113': 11,
        '202413': 12,
        '202513': 12,
      });
      final annees = NasaPowerTemperatureServices.lireRep(body);
      expect(annees.first.temp, 11.0);
      expect(annees.last.temp, 12.0);
    });
    test('Liste vide si pas de moyenne annuelle', () {
      final body = simuJson({'202101': 11.1,});
      final annees = NasaPowerTemperatureServices.lireRep(body);
      expect(annees, isEmpty);
    });
    test('Renvoie une erreur si mauvais type de données', () => expect(() => NasaPowerTemperatureServices.lireRep('<html>Malicieux</html>'), throwsFormatException));
  });

  group('températures depuis le cache', () {
    test('Renvoie bien celles du cache sans appeler', () async {
      when(() => prefs.getString(cle)).thenAnswer((_) async => simuJson({'202513': 12.7}));
      final res = await service.temperatures(point);
      expect(res.fromCache, isTrue);
      expect(res.annees.single.annee, 2025);
      expect(res.annees.single.temp, 12.7);
      verifyNever(() => client.get(any()));
      verifyNever(() => prefs.setString(any(), any()));
    });
    test('Cherche une clé correspondante', () async {
      repondre(simuJson({'${fin}13': 12.7}));
      await service.temperatures(point);
      verify(() => prefs.getString(cle)).called(1);
    });
  });

    group('températures sans le cache', () {
      test('Renvoie bien celles d\'un appel api', () async {
        repondre(simuJson({'${fin-1}13': 11.4, '${fin}13': 11.5}));
        final res = await service.temperatures(point);
        expect(res.fromCache, isFalse);
        expect(res.annees.first.annee, 2024);
        expect(res.annees.last.annee, 2025);
      });
      test('Appel Api utilise les bon paramètres', () async {
        repondre(simuJson({'${fin}13': 12.7}));
        await service.temperatures(point);
        final uri = verify(() => client.get(captureAny())).captured.single as Uri;
        expect(uri.scheme, 'https');
        expect(uri.host, 'power.larc.nasa.gov');
        expect(uri.path, '/api/temporal/monthly/point');
        expect(uri.queryParameters, {
          'parameters': 'T2M',
          'community': 'RE',
          'latitude': '47.85',
          'longitude': '1.93',
          'start': '1981',
          'end': '$fin',
          'format': 'JSON',
      });
    });
      test('Enregistre bien dans le cache si série complète', () async {
        final body = simuJson({'${fin}13': 12.7});
        repondre(body);
        await service.temperatures(point);
        verify(() => prefs.setString(cle, body)).called(1);
      });
      test('N\'enregistre pas si la série n\'est pas complète', () async {
        repondre(simuJson({'${fin-1}13': 12.7}));
        final res = await service.temperatures(point);
        expect(res.annees.single.annee, fin-1);
        verifyNever(() => prefs.setString(any(), any()));
      });
      test('N\'enregistre pas si la série finie  sur une no-value', () async {
        repondre(simuJson({'${fin}13': -999, '${fin-1}13': 12.7}));
        await service.temperatures(point);
        verifyNever(() => prefs.setString(any(), any()));
      });
  });

  group('temperatures erreur', () {
    test('Exception si code != 200', () async {
      repondre('Erreur serveur', 500);
      await expectLater(service.temperatures(point), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('500'))));
      verifyNever(() => prefs.setString(any(), any()));
    });
    test('Aucune donnée exploitable reçues', () async {
      repondre(simuJson({'${fin}13': -999}));
      await expectLater(service.temperatures(point), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('Aucune données'))));
      verifyNever(() => prefs.setString(any(), any()));
    });
  });
}