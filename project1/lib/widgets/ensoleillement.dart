import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project1/constants/sources.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ensoleillement.dart';
import '../services/nasapower_ensoleillement_services.dart';
import '../logic/ensoleillement.dart';

class EnsoleillementView extends StatefulWidget {
  final NasaPowerEnsoleillementServices service;
  final LatLng point;

  const EnsoleillementView({super.key, required this.service, required this.point});

  @override
  State<EnsoleillementView> createState() => _EnsoleillementViewState();
}

class _EnsoleillementViewState extends State<EnsoleillementView> {
  late final Future<Ensoleillement> _req = widget.service.ensoleillement(widget.point);
  final _surface = TextEditingController();
  final _puissance = TextEditingController();
  final _prefs = SharedPreferencesAsync();

  static const _mois = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];

  @override
  void initState() {
    super.initState();
    _restaurer();
  }

  Future<void> _restaurer() async {
    final surface = await _prefs.getString('surface');
    final puissance = await _prefs.getString('puissance');
    if (!mounted) return;
    setState(() {
      _surface.text = surface ?? "";
      _puissance.text = puissance ?? "";
    });
  }


  @override
  void dispose() {
    _surface.dispose();
    _puissance.dispose();
    super.dispose();
  }

  double? _lire(TextEditingController t) {
    final v = double.tryParse(t.text.replaceAll(',', '.'));
    return (v!=null && v>0) ? v : null;
  }

  String? _err(TextEditingController t) => t.text.trim().isNotEmpty && _lire(t)==null ? 'Valeur invalide' : null;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Ensoleillement>(
      future: _req, 
      builder:(context, snapshot) {
        if (snapshot.hasError)
          return Center(child: Text('Ensoleillement indiponible : ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _contenu(snapshot.data!);
      }
      );
  }
  Widget _contenu(Ensoleillement e) {
    final surface = _lire(_surface);
    final puissance = _lire(_puissance);

    final kwcalc = puissance ?? (surface!=null ? kwc(surface) : null);
    final prod = kwcalc==null ? null : prodMensuelle(e.valMensuelle, kwcalc);

    final rendement = (surface!=null && puissance!=null) ? puissance/surface : null;

    return Column(children: [
      Row(children: [
        Expanded(child: TextField(
          controller: _surface,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (val) {
            if(val.trim().isNotEmpty && double.tryParse(val)!=null)
              _prefs.setString('surface', val);
            setState(() {});
          },
          decoration: InputDecoration(
            labelText: 'Surface',
            suffixText: 'm²',
            errorText: _err(_surface),
          ),
        )),
        const SizedBox(width: 12),
        Expanded(child:TextField(
          controller: _puissance,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (val) {
            if(val.trim().isNotEmpty && double.tryParse(val)!=null)
              _prefs.setString('puissance', val);
            setState(() {});
          },
          decoration: InputDecoration(
            labelText: 'Puissance crête',
            suffixText: 'kWc',
            errorText: _err(_puissance),
          ),
        ))
        ],
      ),
      const SizedBox(height: 10),
      if (prod==null)
        const Text('Renseignez la surface et/ou la puissance.')
      else ...[
        Text('${prodAnnuelle(prod).round()} kWh/an',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('${kwcalc?.toStringAsFixed(1)} kwc${puissance==null ? " (déduits de la surface, rendement 20 %)" : ""}', textAlign: TextAlign.center),
        if (rendement!=null)
          Text(rendement>0.25 || rendement<0.17 ? 'Rendement de ${(rendement*100).toStringAsFixed(2)} %, vérifiez vos valeurs.'
          : 'Rendement des panneaux : ${(rendement*100).toStringAsFixed(2)} %.',
          style: TextStyle(color: rendement>0.25 || rendement<0.17 ? Colors.red : null)),
        const SizedBox(height: 10),
        Expanded(child: ListView(
          children: [
            for (var i=0; i<12; i++)
              Text('${_mois[i]} : ${prod[i].toStringAsFixed(2)} kWh (${e.valMensuelle[i].toStringAsFixed(2)} kWh/m²/j)')
          ],
        )),
        const SourceLabel([nasaPower]),
      ]
    ],
    );
  }




}