import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/tarif_elec.dart';

class CreServices {
  static const _ressource = 'c13d05e5-9e55-4d03-bf7e-042a2ade7e49';

  final http.Client client;
  CreServices({required this.client});

  Future<TarifElec> tarifBase(int puissanceKva) async {
    final uri = Uri.https('tabular-api.data.gouv.fr', '/api/resources/$_ressource/data/', {
      'P_SOUSCRITE__exact': '$puissanceKva',
      'DATE_DEBUT__sort': 'desc',
      'page_size': '10', // l'historique recent suffi
    });

    final rep = await client.get(uri);
    if (rep.statusCode != 200) {
      throw Exception('Erreur de data.gouv.fr (${rep.statusCode})');
    }
    return lireRep(rep.body, DateTime.now());
  }

  /// Retient la ligne valable à la date [jour] : DATE_DEBUT <= jour et
  /// (DATE_FIN absente ou >= jour). Si plusieurs se chevauchent, la plus récente.
  static TarifElec lireRep(String body, DateTime jour) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final lignes = (json['data'] as List<dynamic>).cast<Map<String, dynamic>>();

    TarifElec? meilleur;
    for (final l in lignes) {
      final debut = DateTime.parse(l['DATE_DEBUT'] as String);
      final finTxt = l['DATE_FIN'] as String?;
      final fin = finTxt == null ? null : DateTime.parse(finTxt);

      final valide = !debut.isAfter(jour) && (fin == null || !fin.isBefore(jour));
      if (!valide) continue;
      if (meilleur != null && !debut.isAfter(meilleur.depuis)) continue;

      meilleur = TarifElec(
        prixKwhTtc: (l['PART_VARIABLE_TTC'] as num).toDouble(),
        abonnementTtc: (l['PART_FIXE_TTC'] as num).toDouble(),
        puissanceKva: (l['P_SOUSCRITE'] as num).toInt(),
        depuis: debut,
      );
    }
    if (meilleur == null) throw Exception('Aucun tarif en vigueur trouvé');
    return meilleur;
  }
}