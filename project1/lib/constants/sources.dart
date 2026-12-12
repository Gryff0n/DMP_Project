import 'package:material_ui/material_ui.dart';

// Une source de données
class Source {
  final String nom;
  final String usage;
  final String url;
  const Source(this.nom, this.usage, this.url);
}

// Une constante par source
const nasaPower = Source('NASA POWER', 'Températures et ensoleillement', 'https://power.larc.nasa.gov/');
const nasaFirms = Source('NASA FIRMS', 'Détections de feux actifs', 'https://firms.modaps.eosdis.nasa.gov/');
const cre = Source('CRE / data.gouv.fr', "Tarifs réglementés de l'électricité", 'https://www.data.gouv.fr/');
const photovoltaiqueInfo = Source('photovoltaique.info', "Tarif de rachat et prix d'installation", 'https://www.photovoltaique.info/');
const osm = Source('OpenStreetMap / Nominatim', 'Fond de carte et géocodage', 'https://www.openstreetmap.org/copyright');

// Liste complèt affiché dans le Drawer
const sources = [nasaPower, nasaFirms, cre, photovoltaiqueInfo, osm];

// Ligne discrète placer en bas d'un écran
class SourceLabel extends StatelessWidget {
  final List<Source> sources;
  const SourceLabel(this.sources, {super.key});

  @override
  Widget build(BuildContext context) {
    final noms = sources.map((s) => s.nom).join(', ');
    return Text('Source : $noms', style: const TextStyle(fontSize: 11));
  }
}

void showSourcesDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Sources des données'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in sources)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('${s.nom}\n${s.usage}\n${s.url}'),
              ),
            const Text('© OpenStreetMap contributors'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fermer')),
      ],
    ),
  );
}