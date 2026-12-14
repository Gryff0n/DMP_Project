import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:project1/services/nasapower_ensoleillement_services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mocktail/mocktail.dart';

//Pour fake le client donné à la requète
class MockHttpClient extends Mock implements http.Client {}
//Pour fake le cache
class MockPrefs extends Mock implements SharedPreferencesAsync {}

String simuJson(Map<String, num> valeurs) => jsonEncode({'properties': {'parameter' : {'ALLSKY_SFC_SW_DWN': valeurs}}});

const Map<String, num> annee = {'JAN': 0.95, 'TST': 99.4, 'MAR': 2.98, 'APR': 4.21, 'MAY': 4.97, 'JUN': 5.48, 'JUL': 5.39, 'AUG': 4.72, 'SEP': 3.58, 'OCT': 2.14, 'NOV': 1.15, 'DEC': 0.78, 'FEB':1.74};
const attendu = [0.95, 1.74, 2.98, 4.21, 4.97, 5.48, 5.39, 4.72, 3.58, 2.14, 1.15, 0.78];

void main() {
  late MockHttpClient client;
  late MockPrefs prefs;
  late NasaPowerEnsoleillementServices service;

  const point = LatLng(47.84535, 1.9325);
  final cle = 'enso_47.8_1.9';


  // Mocktail n'a pas de valeur 'toute prete' pour Uri donc on lui en fourni une pour les calls Client.get(any()) par ex
  setUpAll(() => registerFallbackValue(Uri()));

  setUp(() {
    client = MockHttpClient();
    prefs = MockPrefs();
    service = NasaPowerEnsoleillementServices(client: client, prefs: prefs);

    when(() => prefs.getString(any())).thenAnswer((_) async => null);
    when(() => prefs.setString(any(), any())).thenAnswer((_) async {});
  });

  void repondre(String body, [int code = 200]) => when(() => client.get(any())).thenAnswer((_) async => http.Response(body, code));

  group('lireRep', () {
    test('Construit bien les 12 mois dans l\'ordre sans compter les faux', () {
      final val = NasaPowerEnsoleillementServices.lireRep(simuJson(annee));
      expect(val.length, 12);
      expect(val, attendu);
      expect(val[1], 1.74); // FEB=1.74 mais anne[1]->'TST'=99
    });
    test('Lève une exception si un mois à une no-value -999', () {
      final body = simuJson({...annee, 'JUN': -999});
      expect(() => NasaPowerEnsoleillementServices.lireRep(body), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('Il manque des données'))));
    });
    test('Lève une exception si un mois est absent', () {
      final body = simuJson({...annee}..remove('JUN'));
      expect(() => NasaPowerEnsoleillementServices.lireRep(body), throwsA(isA<TypeError>()));
    });
    test('Renvoie une erreur si mauvais type de données', () => expect(() => NasaPowerEnsoleillementServices.lireRep('<html>Malicieux</html>'), throwsFormatException));
  });

  group('ensoleillement depuis le cache', () {
    test('Renvoie bien celles du cache sans appeler', () async {
      when(() => prefs.getString(cle)).thenAnswer((_) async => simuJson(annee));
      final res = await service.ensoleillement(point);
      expect(res.fromCache, isTrue);
      expect(res.valMensuelle, attendu);
      verifyNever(() => client.get(any()));
      verifyNever(() => prefs.setString(any(), any()));
    });
    test('Cherche une clé correspondante', () async {
      repondre(simuJson(annee));
      await service.ensoleillement(point);
      verify(() => prefs.getString(cle)).called(1);
    });
  });

  group('ensoleillement sans le cache', () {
      test('Renvoie bien celles d\'un appel api', () async {
        repondre(simuJson(annee));
        final res = await service.ensoleillement(point);
        expect(res.fromCache, isFalse);
        expect(res.valMensuelle, attendu);
      });
      test('Appel Api utilise les bon paramètres', () async {
        repondre(simuJson(annee));
        await service.ensoleillement(point);
        final uri = verify(() => client.get(captureAny())).captured.single as Uri;
        expect(uri.scheme, 'https');
        expect(uri.host, 'power.larc.nasa.gov');
        expect(uri.path, '/api/temporal/climatology/point');
        expect(uri.queryParameters, {
          'parameters': 'ALLSKY_SFC_SW_DWN',
          'community': 'RE',
          'latitude': '47.8',
          'longitude': '1.9',
          'format': 'JSON',
      });
    });
      test('Enregistre bien dans le cache', () async {
        final body = simuJson(annee);
        repondre(body);
        await service.ensoleillement(point);
        verify(() => prefs.setString(cle, body)).called(1);
      });
  });

  group('ensoleillement erreur', () {
    test('Exception si code != 200', () async {
      repondre('Erreur serveur', 500);
      await expectLater(service.ensoleillement(point), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('500'))));
      verifyNever(() => prefs.setString(any(), any()));
    });
    test('Ne sauvegarde pas si données incomplètes', () async {
      repondre(simuJson({...annee, 'JUL': -999}));
      await expectLater(service.ensoleillement(point), throwsA(isA<Exception>()));
      verifyNever(() => prefs.setString(any(), any()));
    });
  });

}