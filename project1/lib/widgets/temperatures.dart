import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../models/temperature_annuelle.dart';
import '../services/nasapower_services.dart';

class TempsView extends StatefulWidget {
  final NasaPowerServices service;
  final LatLng point;

  const TempsView({super.key, required this.service, required this.point});

  @override
  State<TempsView> createState() => _TempsViewState();
}

class _TempsViewState extends State<TempsView> {
  List<TemperatureAnnuelle>? _annees;
  String? _err;
  bool _modeGraph = false;
  bool _fromCache = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      final res = await widget.service.temperatures(widget.point);
      if (!mounted) return;

      setState(() {
        _annees = res.annees;
        _fromCache = res.fromCache;
      });
    } catch (e) {
      if (mounted) setState(() => _err = 'Temératures indisponibles : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_err!=null) return Center(child: Text(_err!));
    if (_annees==null) return const Center(child: CircularProgressIndicator());

    return Column(children: [
      if (_fromCache)
        const Text('Données lues depuis le cache', style: TextStyle(fontSize: 12)),
      Expanded(child: _modeGraph ? _graph(_annees!) : _cartes(_annees!)),
      Row(mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Cartes'),
          Switch(value: _modeGraph, onChanged: (v) => setState(() => _modeGraph = v)),
          const Text('Graphique'),
        ],
      )
    ]);
  }

  Widget _cartes(List<TemperatureAnnuelle> annees) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 110, mainAxisExtent: 70),
      itemCount: annees.length,
      itemBuilder: (context, i) => Card(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${annees[i].annee}'),
            Text('${annees[i].temp.toStringAsFixed(1)} °C')
          ],
        ),
      ),
    );
  }

  Widget _graph(List<TemperatureAnnuelle> annees) {
    return Text('WIP');
  }

}