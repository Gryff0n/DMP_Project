import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../constants/feux.dart';
import '../constants/sources.dart';
import '../logic/feux.dart';
import '../models/detection_feu.dart';
import '../services/firms_services.dart';

class FeuxView extends StatefulWidget {
  final FirmsServices service;
  final LatLng point;

  const FeuxView({super.key, required this.service, required this.point});

  @override
  State<FeuxView> createState() => _FeuxViewState();
}

class _FeuxViewState extends State<FeuxView> {
  static const _periodes = ['7 derniers jours', '30 derniers jours', '90 derniers jours', 'Été 2026'];
  int _periode = 1;
  late Future<List<DetectionFeu>> _req = _charger();

  Future<List<DetectionFeu>> _charger() {
    final now = DateTime.now().toUtc();
    final aujourdhui = DateTime.utc(now.year, now.month, now.day);
    final (debut, fin) = switch (_periode) {
      0 => (aujourdhui.subtract(const Duration(days: 6)), aujourdhui),
      1 => (aujourdhui.subtract(const Duration(days: 29)), aujourdhui),
      2 => (aujourdhui.subtract(const Duration(days: 89)), aujourdhui),
      _ => (DateTime.utc(2026, 6, 1), DateTime.utc(2026, 8, 31)),
    };
    return widget.service.detections(
      lat: widget.point.latitude,
      lon: widget.point.longitude,
      km: rayonFeuxKm,
      debut: debut,
      fin: fin,
      aujourdhui: aujourdhui,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      DropdownButton<int>(
        value: _periode,
        items: [for (var i = 0; i < _periodes.length; i++) DropdownMenuItem(value: i, child: Text(_periodes[i]))],
        onChanged: (v) => setState(() {
          _periode = v!;
          _req = _charger();
        }),
      ),
      Expanded(
        child: FutureBuilder<List<DetectionFeu>>(
          future: _req,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Feux indisponibles : ${snapshot.error}', textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () => setState(() { _req = _charger(); }),
                    child: const Text('Réessayer'),
                  ),
                ]),
              );
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return _contenu(snapshot.data!);
          },
        ),
      ),
      const SourceLabel([nasaFirms]),
    ]);
  }

  Widget _contenu(List<DetectionFeu> dets) {
    final s = statsFeux(dets);
    return Column(children: [
      Text('${s.total} détections dans un rayon de ${rayonFeuxKm.round()} km',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      if (s.jourActif != null) Text('Jour le plus actif : ${s.jourActif} (${s.nbJourActif} détections)'),
      if (s.frpMax != null) Text('Feu le plus intense : ${s.frpMax!.toStringAsFixed(1)} MW'),
      const Text(
        "Une détection est un pixel chaud vu par satellite, pas un incendie : un même feu en produit souvent plusieurs.",
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: FlutterMap(
          options: MapOptions(initialCenter: widget.point, initialZoom: 9),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'fr.univ_orleans.projet_Climat',
            ),
            CircleLayer(circles: [
              for (final d in dets)
                CircleMarker(point: LatLng(d.lat, d.lon), radius: 4, color: const Color(0x99FF0000)),
            ]),
            SimpleAttributionLayer(builder: (context) => const Text('OpenStreetMap contributors')),
          ],
        ),
      ),
    ]);
  }
}