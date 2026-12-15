import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:project1/constants/feux.dart';
import 'package:project1/services/firms_services.dart';

//Pour fake le client donné à la requète
class MockHttpClient extends Mock implements http.Client {}

const entete = 'latitude,longitude,bright_ti4,scan,track,acq_date,acq_time,satellite,instrument,confidence,version,bright_ti5,frp,daynight';
const ligneOk = '47.10,1.90,330.1,0.4,0.4,2026-07-14,1230,N,VIIRS,n,2.0NRT,290.2,5.3,D';

void main() {
  late MockHttpClient client;
  late FirmsServices service;

  const cle = 'CLE_TEST';
  final auj = DateTime.utc(2026, 7, 13);

  // Mocktail n'a pas de valeur 'toute prete' pour Uri donc on lui en fourni une pour les calls Client.get(any()) par ex
  setUpAll(() => registerFallbackValue(Uri()));

  setUp(() {
    client = MockHttpClient();
    service = FirmsServices(client: client, cle: cle);
  });

  void repondre(String body, [int code = 200]) => when(() => client.get(any())).thenAnswer((_) async => http.Response(body, code));

  group('lireCsv', () {
    test('Lit une détection par nom de colonne', () {
      final l = FirmsServices.lireCsv('$entete\n$ligneOk');
      expect(l.length, 1);
      expect(l.single.lat, 47.10);
      expect(l.single.lon, 1.90);
      expect(l.single.date, '2026-07-14');
      expect(l.single.frp, 5.3);
      expect(l.single.confidence, 'n');
    });
    test('Colonnes dans un autre ordre', () {
      final l = FirmsServices.lireCsv('frp,acq_date,longitude,latitude,confidence\n2.5,2026-07-14,1.9,47.1,h');
      expect(l.single.lat, 47.1);
      expect(l.single.lon, 1.9);
      expect(l.single.date, '2026-07-14');
      expect(l.single.frp, 2.5);
      expect(l.single.confidence, 'h');
    });
    test('frp vide ou colonne absente : frp null', () {
      expect(FirmsServices.lireCsv('latitude,longitude,acq_date,frp\n47.1,1.9,2026-07-14,').single.frp, isNull);
      final sansCol = FirmsServices.lireCsv('latitude,longitude,acq_date\n47.1,1.9,2026-07-14').single;
      expect(sansCol.frp, isNull);
      expect(sansCol.confidence, '');
    });
    test('Plusieurs lignes, lignes vides ignorées', () {
      final l = FirmsServices.lireCsv('$entete\n$ligneOk\n\n$ligneOk\n');
      expect(l.length, 2);
    });
    test('Corps vide ou entête seul : liste vide', () {
      expect(FirmsServices.lireCsv(''), isEmpty);
      expect(FirmsServices.lireCsv(entete), isEmpty);
    });
    test('Réponse texte (clé invalide) : exception', () {
      expect(() => FirmsServices.lireCsv('Invalid MAP_KEY.'), throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('inattendue'))));
    });
  });

  group('detections', () {
    Future<List<dynamic>> appel({DateTime? debut, DateTime? fin}) => service.detections(
          lat: 0,
          lon: 0,
          km: 111.32,
          debut: debut ?? DateTime.utc(2026, 7, 1),
          fin: fin ?? DateTime.utc(2026, 7, 12),
          aujourdhui: auj,
        );

    test('Exception si la clé est absente, sans appel réseau', () async {
      final sansCle = FirmsServices(client: client, cle: '');
      await expectLater(
        sansCle.detections(lat: 0, lon: 0, km: 10, debut: auj, fin: auj, aujourdhui: auj),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message', contains('Clé FIRMS absente'))),
      );
      verifyNever(() => client.get(any()));
    });
    test('12 jours = 3 requêtes (5+5+2), résultats concaténés', () async {
      repondre('$entete\n$ligneOk');
      final res = await appel();
      final uris = (verify(() => client.get(captureAny())).captured).cast<Uri>().toList()
        ..sort((a, b) => a.pathSegments[7].compareTo(b.pathSegments[7]));
      expect(uris.length, 3);
      expect(uris.map((u) => u.pathSegments[6]), ['5', '5', '2']); // nb de jours
      expect(uris.map((u) => u.pathSegments[7]), ['2026-07-01', '2026-07-06', '2026-07-11']); // 1er jour
      expect(res.length, 3); // 1 détection par réponse
    });
    test('Appel Api utilise les bons paramètres', () async {
      repondre(entete);
      await appel(debut: DateTime.utc(2026, 7, 1), fin: DateTime.utc(2026, 7, 5));
      final uri = verify(() => client.get(captureAny())).captured.single as Uri;
      expect(uri.host, 'firms.modaps.eosdis.nasa.gov');
      expect(uri.pathSegments.sublist(0, 6), ['api', 'area', 'csv', cle, sourceNrt, '-1.0000,-1.0000,1.0000,1.0000']);
    });
    test('Période ancienne : on interroge l\'archive SP', () async {
      repondre(entete);
      await appel(debut: DateTime.utc(2026, 1, 1), fin: DateTime.utc(2026, 1, 5));
      final uri = verify(() => client.get(captureAny())).captured.single as Uri;
      expect(uri.pathSegments[4], sourceSp);
    });
    test('Exception si code != 200', () async {
      repondre('Invalid MAP_KEY', 500);
      await expectLater(appel(), throwsA(isA<Exception>().having((e) => e.toString(), 'message', allOf(contains('FIRMS'), contains('500')))));
    });
  });
}