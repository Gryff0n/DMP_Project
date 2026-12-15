import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:mocktail/mocktail.dart';
import 'package:project1/services/nominatim_services.dart';

//Pour fake le client donné à la requète
class MockHttpClient extends Mock implements http.Client {}

void main() {
  late MockHttpClient client;
  late NominatimServices service;

  const entetes = {'User-Agent': 'test-agent'};
  const point = LatLng(47.9029, 1.9093);

  // Mocktail n'a pas de valeur 'toute prete' pour Uri donc on lui en fourni une pour les calls Client.get(any()) par ex
  setUpAll(() => registerFallbackValue(Uri()));

  setUp(() {
    client = MockHttpClient();
    service = NominatimServices(client: client, headers: entetes);
  });

  // Le service passe toujours ses headers à client.get
  void repondre(String body, [int code = 200]) =>
      when(() => client.get(any(), headers: any(named: 'headers'))).thenAnswer((_) async => http.Response(body, code));

  group('search', () {
    test('Transforme le JSON en Place', () async {
      repondre(jsonEncode([
        {
          'display_name': 'Orléans, Loiret, France',
          'lat': '47.9029',
          'lon': '1.9093',
          'address': {'city': 'Orléans', 'postcode': '45000'},
        }
      ]));
      final res = await service.search('Orléans');
      expect(res.length, 1);
      expect(res.single.name, 'Orléans, Loiret, France');
      expect(res.single.point, point);
      expect(res.single.details['city'], 'Orléans');
      expect(res.single.details['postcode'], '45000');
    });
    test('Pas d\'address : details vide', () async {
      repondre(jsonEncode([
        {'display_name': 'Quelque part', 'lat': '1.5', 'lon': '2.5'}
      ]));
      final res = await service.search('x');
      expect(res.single.details, isEmpty);
    });
    test('Aucun résultat : liste vide', () async {
      repondre('[]');
      expect(await service.search('zzzzzz'), isEmpty);
    });
    test('Appel Api utilise les bons paramètres', () async {
      repondre('[]');
      await service.search('Orléans');
      final uri = verify(() => client.get(captureAny(), headers: any(named: 'headers'))).captured.single as Uri;
      expect(uri.host, 'nominatim.openstreetmap.org');
      expect(uri.path, '/search');
      expect(uri.queryParameters, {'q': 'Orléans', 'format': 'json', 'limit': '5', 'addressdetails': '1'});
    });
    test('Le User-Agent est bien envoyé', () async {
      repondre('[]');
      await service.search('Orléans');
      final h = verify(() => client.get(any(), headers: captureAny(named: 'headers'))).captured.single as Map<String, String>;
      expect(h['User-Agent'], 'test-agent');
    });
    test('Exception si code != 200', () async {
      repondre('Erreur', 500);
      await expectLater(service.search('x'), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('500'))));
    });
  });

  group('pointToAddr', () {
    test('Renvoie une Place avec l\'adresse trouvée', () async {
      repondre(jsonEncode({
        'display_name': '1 Rue Test, Orléans',
        'address': {'road': 'Rue Test', 'house_number': '1'},
      }));
      final p = await service.pointToAddr(point);
      expect(p, isNotNull);
      expect(p!.name, '1 Rue Test, Orléans');
      expect(p.point, point);
      expect(p.details['road'], 'Rue Test');
    });
    test('Pas d\'adresse à cet endroit : null', () async {
      repondre(jsonEncode({'error': 'Unable to geocode'}));
      expect(await service.pointToAddr(point), isNull);
    });
    test('Appel Api utilise les bons paramètres', () async {
      repondre(jsonEncode({'error': 'Unable to geocode'}));
      await service.pointToAddr(point);
      final uri = verify(() => client.get(captureAny(), headers: any(named: 'headers'))).captured.single as Uri;
      expect(uri.path, '/reverse');
      expect(uri.queryParameters['lat'], '47.9029');
      expect(uri.queryParameters['lon'], '1.9093');
      expect(uri.queryParameters['format'], 'json');
    });
    test('Exception si code != 200', () async {
      repondre('Erreur', 500);
      await expectLater(service.pointToAddr(point), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('500'))));
    });
  });
}