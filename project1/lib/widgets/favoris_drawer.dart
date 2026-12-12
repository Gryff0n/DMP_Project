import 'package:material_ui/material_ui.dart';
import 'package:project1/constants/sources.dart';
import '../models/place.dart';
//import '../constants/sources.dart';

class FavorisDrawer extends StatelessWidget {
  final List<Place> favoris;
  final void Function(Place) onSelect;
  final void Function(Place) onDelete;
  final VoidCallback onLocate;

  const FavorisDrawer({
    super.key,
    required this.favoris,
    required this.onSelect,
    required this.onDelete,
    required this.onLocate,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.my_location),
              title: const Text('Ma position'),
              onTap: () {
                Navigator.pop(context);
                onLocate();
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Sources des données'),
              onTap: () {
                Navigator.pop(context);
                showSourcesDialog(context);
              },
            ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Favoris', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            Expanded(
              child: favoris.isEmpty
                  ? const Center(
                      child: Text("Aucun favori.\nUtilisez l'étoile sur la carte.",
                          textAlign: TextAlign.center))
                  : ListView(
                      children: [
                        for (final p in favoris)
                          ListTile(
                            title: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              Navigator.pop(context);
                              onSelect(p);
                            },
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                Navigator.pop(context); // ferme le drawer pour éviter un affichage périmé
                                onDelete(p);
                              },
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}