import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project1/constants/solaire.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/sources.dart';
import '../logic/ensoleillement.dart';
import '../logic/rentabilite.dart';
import '../models/tarif_elec.dart';
import '../services/cre_services.dart';
import '../services/nasapower_ensoleillement_services.dart';

class RentabiliteView extends StatefulWidget {
  final NasaPowerEnsoleillementServices ensoService;
  final CreServices creService;
  final LatLng point;

  const RentabiliteView({super.key, required this.ensoService, required this.creService, required this.point});

  @override
  State<RentabiliteView> createState() => _RentabiliteViewState();
}

class _RentabiliteViewState extends State<RentabiliteView> {
  late final Future<(double?, double, TarifElec)> _req = _charger();
  final _cout = TextEditingController();
  double _autoconso = 0.5;

  @override
  void dispose() {
    _cout.dispose();
    super.dispose();
  }

  double? _lire(String? t) {
    final v = double.tryParse((t ?? '').replaceAll(',', '.'));
    return (v != null && v > 0) ? v : null;
  }

  // Retourne (kWc saisis dans le mode ensoleillement, production annuelle, tarif CRE)
  Future<(double?, double, TarifElec)> _charger() async {
    final prefs = SharedPreferencesAsync();
    final surface = _lire(await prefs.getString('surface'));
    final puissance = _lire(await prefs.getString('puissance'));
    final kwcCalc = puissance ?? (surface != null ? kwc(surface) : null);

    final enso = await widget.ensoService.ensoleillement(widget.point);
    final tarif = await widget.creService.tarifBase(puissanceSouscriteDefaut);
    final prod = kwcCalc == null ? 0.0 : prodAnnuelle(prodMensuelle(enso.valMensuelle, kwcCalc));
    return (kwcCalc, prod, tarif);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(double?, double, TarifElec)>(
      future: _req,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Center(child: Text('Rentabilité indisponible : ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _contenu(snapshot.data!.$1, snapshot.data!.$2, snapshot.data!.$3);
      },
    );
  }

  Widget _contenu(double? kwcCalc, double prod, TarifElec tarif) {
    if (kwcCalc == null)
      return const Center(child: Text("Renseignez d'abord la surface ou la puissance dans le mode ensoleillement."));

    final estimation = prixInstallation(kwcCalc);
    final cout = _lire(_cout.text) ?? estimation;
    final r = calculerRentabilite(
      prod,
      Hypotheses(cout: cout, autoconso: _autoconso, prixKwh: tarif.prixKwhTtc),
    );
    final retour = r.retourAns;

    return Column(children: [
      TextField(
        controller: _cout,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Coût du devis',
          suffixText: '€',
          helperText: 'Vide = estimation : ${estimation.round()} € pour ${kwcCalc.toStringAsFixed(1)} kWc',
          errorText: _cout.text.trim().isNotEmpty && _lire(_cout.text) == null ? 'Valeur invalide' : null,
        ),
      ),
      const SizedBox(height: 10),
      Text('Part autoconsommée : ${(_autoconso * 100).round()} %'),
      Slider(
        value: _autoconso,
        divisions: 20,
        onChanged: (v) => setState(() => _autoconso = v),
      ),
      const SizedBox(height: 10),
      Text(
        retour == null ? 'Non amorti en $horizonAnnees ans' : 'Amorti en ${retour.toStringAsFixed(1)} ans',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      Text('Gain annuel : ${r.gainAnnee1.round()} € (production ${prod.round()} kWh/an)'),
      Text(
        'Électricité : ${tarif.prixKwhTtc} €/kWh TTC (tarif Base ${tarif.puissanceKva} kVA)\n'
        'Surplus racheté : $tarifRachatSurplus €/kWh',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12),
      ),
      const Spacer(),
      const SourceLabel([nasaPower, cre, photovoltaiqueInfo]),
    ]);
  }
}