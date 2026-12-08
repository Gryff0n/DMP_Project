import 'package:material_ui/material_ui.dart';  // base

import 'package:flutter_map_animations/flutter_map_animations.dart'; // 
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart'; //pour la map

import 'package:http/http.dart' as http;  //pour les reqêtes

import 'dart:convert';   //pour json.decode ou encode

import 'package:project1/place.dart'; //petite classe composée d'un nom et latlong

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

class _HomePageState extends State<HomePage> with TickerProviderStateMixin{
  final TextEditingController _searchController = TextEditingController();  //controleur de la barre de recherche
  late final _mapController = AnimatedMapController(vsync: this); //controleur de la map (Changement pour AnimatedMapcontroller pour fluidifier)
  LatLng? _selected;    //position selectionnée pour la map
  String? _addr; //adresse de la position selectionnée pour la map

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
      'limit': '5',   //on récupère 5 propositions a afficher dans la liste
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
      final places = results  //on parse les différents résultats dans une map pour les afficher dans la liste
        .map((r) => Place(
              name: r['display_name'] as String,
              point: LatLng(
                double.parse(r['lat'] as String),
                double.parse(r['lon'] as String),
              ),
            ))
        .toList();

      if (places.isEmpty) { //si il y a aucun résultat
        _showMessage('Lieu introuvable');
        return;
      }

      if (places.length == 1) { //un seul lieu = on y va
        _goTo(places.first.point, addr: places.first.name);
        return;
      }

      if (!mounted) return; //si le user est parti de la page on arrête
      final chosen = await _askPlace(places); //on ask l'endroit
      if (chosen != null) _goTo(chosen.point, addr: chosen.name);  
    } catch (e) {
      _showMessage('Recherche impossible : $e');
    }
  }

  Future<void> _pointToAddr(LatLng point) async {
  // On prépare la requete
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', { //on créé l'uri
      'lat': point.latitude.toString(),
      'lon': point.longitude.toString(),
      'format': 'json',
    });

    try {
      final response = await http.get(uri, headers: {
        'User-Agent': 'fr.univ_orleans.projet_Climat',
      });
      if (response.statusCode!=200) return; // Problème avec la requête, on stoppe

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final name = data['display_name'] as String?;

      if (!mounted || _selected!=point || name==null) return; // Si on a bougé ou autre, on stoppe
      setState(() => _addr=name);
    } catch (_) {} // On ne fait rien car si on n'obtiens pas d'adresse les coordonnées sont affichées
  }

  void _showMessage(String text) {
    if (!mounted) return; //au cas ou le user est parti de la page entre la validation de la search et l'affichage du warning
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));  //affichage du warning
  }

  //appelée quand on appuie longtemps a un endroit sur la map.
  void _selectPoint(LatLng point) {
    final coords = '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}'; //Coordonées à afficher en attendant si une adresse existe
    _goTo(point, zoom: _mapController.mapController.camera.zoom, addr: coords);
    _pointToAddr(point);
  }

  //appelée quand on choisi un lieu
  void _goTo(LatLng point, {double zoom = 12, String? addr}) {
    setState(() {
      _selected = point;
      _addr = addr;
    });
    _mapController.animateTo(dest: point);
  }

  Future<Place?> _askPlace(List<Place> places) {
    return showModalBottomSheet<Place>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final place in places)
            ListTile(
              title: Text(place.name),
              onTap: () => Navigator.pop(context, place), //on ferme la liste et on return le lieu choisi
            ),
        ],
      ),
    );
  }

  void _popupPlusInfos() {
    showDialog(context: context,
    builder: (dialogContext) {
      final size = MediaQuery.of(dialogContext).size;

      return Dialog(
        insetPadding: const EdgeInsets.all(10),
        child: SizedBox(
          width: size.width*0.85,
          height: size.height*0.7,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, 40, 20, 20),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Column(
                    children: [
                      Text("Informations sur l'adresse :",
                        textAlign: TextAlign.center, 
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(_addr ?? "Aucune info",
                        textAlign: TextAlign.center, 
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    onPressed: () => Navigator.pop(dialogContext), 
                    icon: const Icon(Icons.close)),
                )
            ],
          ),
        ),
      );
    },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      drawer: Drawer(),
      body: SafeArea(
        child: Column(
          children: [

            Expanded(
              child: FlutterMap(
                mapController: _mapController.mapController,
                options: MapOptions(
                  initialCenter: const LatLng(47.9029, 1.9093), // Orléans, remplacer par position du user a terme.
                  initialZoom: 6,
                  onLongPress: (tapPosition, point) => _selectPoint(point), //appui long sur la map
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
                          width: 240,
                          height: 170,
                          alignment: Alignment.topCenter,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _addr ?? 'Aucune info',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                      TextButton(onPressed: () => _popupPlusInfos(),
                                      child: const Text('Plus d\'infos')),
                                    ],
                                  ),
                                ),
                              ),
                              const Icon(Icons.location_on, color: Colors.blueAccent, size: 30),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SimpleAttributionLayer(
                    builder: (context) =>
                        const Text('OpenStreetMap contributors'),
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