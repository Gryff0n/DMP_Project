import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/place.dart';

class FavorisServices {
  static const _cle = 'favoris';
  final SharedPreferencesAsync prefs;

  FavorisServices({required this.prefs});

  Future<List<Place>> charger() async {
    final raw = await prefs.getString(_cle);
    if (raw == null) return [];
    final liste = jsonDecode(raw) as List<dynamic>;
    return liste.map((e) => Place.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> sauver(List<Place> favoris) async {
    await prefs.setString(_cle, jsonEncode(favoris.map((p) => p.toJson()).toList()));
  }
}