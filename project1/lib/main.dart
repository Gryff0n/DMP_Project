import 'package:material_ui/material_ui.dart';  // base


import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart'; //pour la map

import 'package:http/http.dart' as http;  //pour les reqêtes

import 'dart:convert';  //pour json.decode ou encode

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Climat et solaire',
      home: HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();  //controleur de la barre de recherche
  final MapController _mapController = MapController();   //controleur de la map  
  LatLng? _selected;    //position selectionnée pour la map

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _onSearch(String query) async {
    if (query.trim().isEmpty) return; //si la barre de recherche est vide...

    final uri = Uri.https('nominatim.openstreetmap.org', '/search', { //on créé l'uri
      'q': query,
      'format': 'json',
      'limit': '1',
    });

    try {
      final response = await http.get(uri, headers: {
        'User-Agent': 'fr.univ_orleans.projet_Climat',
      });


      //200 = success, donc si pas 200 => error
      if (response.statusCode != 200) {   
        _showMessage('Erreur du service de recherche (${response.statusCode})');
        return;
      }

      //on entre dans le cas où la requête est succesful
      final results = jsonDecode(response.body) as List<dynamic>;
      if (results.isEmpty) {
        _showMessage('Lieu introuvable');
        return;
      }

      //on récupère les infos qui nous intéresse dans la réponse
      final lat = double.parse(results[0]['lat'] as String);
      final lon = double.parse(results[0]['lon'] as String);
      final point = LatLng(lat, lon);

      setState(() => _selected = point);    //MAJ de l'état avec le nouveau point
      _mapController.move(point, 12);
    } catch (e) {
      _showMessage('Recherche impossible : $e');
    }
  }

  void _showMessage(String text) {
    if (!mounted) return; //au cas ou le user est parti de la page entre la validation de la search et l'affichage du warning
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));  //affichage du warning
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [

            Expanded(
              child: FlutterMap(
                mapController: _mapController,
                options: const MapOptions(
                  initialCenter: LatLng(47.9029, 1.9093), // Orléans, remplacer par position du user a terme.
                  initialZoom: 6,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'fr.univ_orleans.projet_Climat',
                  ),
                   if (_selected != null) //si un lieu est trouvé on met un marqueur a cet endroit
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selected!,
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.red,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Barre de recherche en bas
            Padding(
              padding: const EdgeInsets.all(8), //une marge sur tout les côtés, de 8 pixels
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,  //touche entrée == valider la saisie
                onSubmitted: _onSearch,
                decoration: const InputDecoration(
                  hintText: 'Rechercher un lieu', //le texte qu'il y a dans la barre de recherche a l'init
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}