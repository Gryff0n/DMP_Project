// ignore_for_file: unintended_html_in_doc_comment, slash_for_doc_comments, unnecessary_set_literal, curly_braces_in_flow_control_structures

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';  // base
import 'package:http/http.dart' as http;  //pour les reqêtes

import 'package:flutter_map_animations/flutter_map_animations.dart'; // 
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart'; //pour la map

import 'package:project1/models/place.dart'; //petite classe composée d'un nom et latlong
import 'package:project1/services/cre_services.dart';
import 'package:project1/services/nasapower_ensoleillement_services.dart';
import 'package:project1/services/nominatim_services.dart'; // Fonctions API Nominatim
import 'package:project1/services/nasapower_temperature_services.dart'; //    "       "  NASA POWER
import 'package:project1/widgets/ensoleillement.dart';
import 'package:project1/widgets/rentabilite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:project1/widgets/temperatures.dart';
import 'package:project1/services/favoris_services.dart';
import 'package:project1/widgets/favoris_drawer.dart';
import 'package:project1/constants/feux.dart';
import 'package:project1/services/firms_services.dart';
import 'package:project1/widgets/feux.dart';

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
  final _client = http.Client();
  final _headers = {'User-Agent': 'fr.univ_orleans.projet_Climat'};
  late final _nominatim = NominatimServices(client: _client, headers: _headers);
  late final _temp = NasaPowerTemperatureServices(client: _client, prefs: SharedPreferencesAsync());
  late final _enso = NasaPowerEnsoleillementServices(client: _client, prefs: SharedPreferencesAsync());
  late final _cre = CreServices(client: _client);
  late final _firms = FirmsServices(client: _client, cle: firmsKey);
  LatLng? _selected;    //position selectionnée pour la map
  String? _addr; //adresse de la position selectionnée pour la map
  int _mode = 0;
  Map<String, String> _details = {}; //addr mais pas en un seul string, en mode propre

  //favoris
  late final _favorisService = FavorisServices(prefs: SharedPreferencesAsync());
  List<Place> _favoris = [];

  bool get _estFavori => _selected != null && _favoris.any((p) => p.point == _selected);

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // Méthodes pour gérer la localisation du device
  @override
  void initState() {
    super.initState();
    _chargerFavoris();
    // Après la 1re image : la carte doit être affichée avant de piloter le contrôleur
    WidgetsBinding.instance.addPostFrameCallback((_) => _locateDevice());
  }

  Future<void> _locateDevice({bool manual = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (manual) _showMessage('Localisation désactivée sur cet appareil');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (manual) _showMessage('Permission de localisation refusée');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low, // suffisant
          timeLimit: Duration(seconds: 10),
        ),
      );
      final point = LatLng(pos.latitude, pos.longitude);

      //on ne ecrase pas un lieu que l'utilisateur a deja choisi
      if (!mounted || (!manual && _selected != null)) return;
      _goTo(point, zoom: 12, addr: _coords(point));
      _pointToAddr(point);
    } catch (e) {
      if (manual) _showMessage('Position indisponible : $e');
      // Au démarrage : on reste silencieusement sur Orléans
    }
  }

  Future<void> _onSearch(String query) async {
    if (query.trim().isEmpty) return; //si la barre de recherche est vide...

    try {
      final places = await _nominatim.search(query);
      if (!mounted) return;
      if (places.isEmpty) { _showMessage('Lieu introuvable'); return; }

      final chosen = places.length==1 ? places.first : await _askPlace(places);
      if (chosen!=null && mounted)
        _goTo(chosen.point, addr: chosen.name, details: chosen.details);
    
    } catch (e) {
      _showMessage('Recherche impossible : $e');
    }
  }

  Future<void> _pointToAddr(LatLng point) async {

    try {
      final place = await _nominatim.pointToAddr(point);

      if (!mounted || _selected!=point || place==null) return; // Si on a bougé ou autre, on stoppe
      setState(() {
        _addr = place.name;
        _details = place.details;
        });
    } catch (_) {} // On ne fait rien car si on n'obtiens pas d'adresse les coordonnées sont affichées
  }

  void _showMessage(String text) {
    if (!mounted) return; //au cas ou le user est parti de la page entre la validation de la search et l'affichage du warning
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));  //affichage du warning
  }

  String _coords(LatLng p) =>
    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';

  //appelée quand on appuie longtemps a un endroit sur la map.
  void _selectPoint(LatLng point) {
    final coords = _coords(point); //Coordonées à afficher en attendant si une adresse existe
    _goTo(point, zoom: _mapController.mapController.camera.zoom, addr: coords);
    _pointToAddr(point);
  }

  //appelée quand on choisi un lieu
  void _goTo(LatLng point, {double zoom = 12, String? addr, Map<String, String> details = const {}}) {
    setState(() {
      _selected = point;
      _addr = addr;
      _details = details;
    });
    _mapController.animateTo(dest: point, zoom: zoom);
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

  String _detailsToString(){
      if(_addr == null) return "Pas d'informations";
      String res = "";
      final num = _details['house_number'];
      if (num != null) res += num + " ";
      final rue = _details['road'];
      if (rue != null) res += rue + "\n";
      if (res == "") res = "Pas de rue à cet endroit. \n";
      final ville = _details['city'] ?? _details['town'] ?? _details['village'] ?? _details['hamlet'];
      final cp = _details['postcode'];
      if (cp != null) res += cp + " ";
      if (ville != null) res += ville;
      return res;

  }

  void _popupPlusInfos() {
    final point = _selected;
    if (point == null) return;  //ça crashait si on cliquait 2 fois au démarrage
    showDialog(context: context,
    builder: (dialogContext) {
      final size = MediaQuery.of(dialogContext).size;

      return Dialog(
        child: SizedBox(
          width: size.width*0.80,
          height: size.height*0.80,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(10,30,10,10),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Column(
                    children: [
                      Text("Informations sur le lieu choisi :",
                        textAlign: TextAlign.center, 
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        Text(_detailsToString(),
                        textAlign: TextAlign.center, 
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                        ),
                        const SizedBox(height: 8),
                        Expanded(child: _mode==1 ? TempsView(service: _temp, point: point)
                          : _mode==2 ? EnsoleillementView(service: _enso, point: point)
                          : _mode==3 ? RentabiliteView(ensoService: _enso, creService: _cre, point: point)
                          : _mode==4 ? FeuxView(service: _firms, point: point)
                          : const Center(child: Text('Aucun mode choisi'),)),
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

    //méthodes pour gérer les favoris------------------

  Future<void> _chargerFavoris() async {
    try {
      final f = await _favorisService.charger();
      if (mounted) setState(() => _favoris = f);
    } catch (_) {} // pas de favoris lisibles : on repart d'une liste vide
  }

  void _toggleFavori() {
    final point = _selected;
    if (point == null) return;
    setState(() {
      if (_estFavori) {
        _favoris.removeWhere((p) => p.point == point);
      } else {
        _favoris.add(Place(name: _addr ?? _coords(point), point: point, details: _details));
      }
    });
    _favorisService.sauver(_favoris);
  }

  void _supprimerFavori(Place p) {
    setState(() => _favoris.remove(p));
    _favorisService.sauver(_favoris);
  }

// -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: FavorisDrawer(
        favoris: _favoris,
        onLocate: () => _locateDevice(manual: true),
        onSelect: (p) => _goTo(p.point, addr: p.name, details: p.details),
        onDelete: _supprimerFavori,
      ),
      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround, // pour répartir de manière propre les éléments
          children: [
            Builder(builder: (builder) => IconButton(icon: const Icon(Icons.menu), tooltip: "Favoris", onPressed: () => Scaffold.of(builder).openDrawer(),)), // Nécéssaire maintenant qu'on a plus une AppBar classique
            IconButton(color: _mode==1 ? Colors.red : Colors.grey, icon: const Icon(Icons.thermostat_outlined), tooltip: "Mode réchauffement",
              onPressed: () => setState(() => {_mode == 1 ? _popupPlusInfos() : _mode = 1}),),
            IconButton(color: _mode==2 ? Colors.orange : Colors.grey,icon: const Icon(Icons.lightbulb), tooltip: "Mode ensoleillement",
              onPressed: () => setState(() => {_mode == 2 ? _popupPlusInfos() : _mode = 2}),),
            IconButton(color: _mode==3 ? Colors.green : Colors.grey,icon: const Icon(Icons.euro), tooltip: "Mode rendement toiture",
              onPressed: () => setState(() => {_mode == 3 ? _popupPlusInfos() : _mode = 3}),),
            IconButton(color: _mode==4 ? Colors.red : Colors.grey,icon: const Icon(Icons.local_fire_department_rounded), tooltip: "Mode feux de forets",
              onPressed: () => setState(() => {_mode == 4 ? _popupPlusInfos() : _mode = 4}),),
          ],
        ),
      ),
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
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TextButton(onPressed: _popupPlusInfos, child: const Text("Plus d'infos")),
                                          IconButton(
                                            tooltip: 'Favori',
                                            icon: Icon(_estFavori ? Icons.star : Icons.star_border),
                                            onPressed: _toggleFavori,
                                          ),
                                        ],
                                      ),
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