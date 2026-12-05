import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// The expected units of each ayah, as Quran Lab's model expects them.
///
/// `assets/tasmee/units/<surah>.json` holds, for every ayah of the surah, the
/// unit ids of the ayah from its start to its stop with the word bar (id 1)
/// between words. The table is generated from Ghiras's own ayah text with
/// quran-g2p (`tokenlayer_tj3`), the engine the model's 38-token vocabulary
/// comes from, so unit i of an ayah is the same unit Quran Lab's reference
/// gives for it. Splitting an ayah's list on the bar gives its words.
class TasmeeUnitsSource {
  TasmeeUnitsSource._();

  static final Map<int, Map<String, List<int>>> _cache = {};

  /// One surah's table, loaded once and kept.
  static Future<Map<String, List<int>>> _surah(int surah) async {
    final cached = _cache[surah];
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/tasmee/units/$surah.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final table = <String, List<int>>{
      for (final entry in decoded.entries)
        entry.key: List<int>.from(entry.value as List),
    };
    return _cache[surah] = table;
  }

  /// The unit ids of one ayah, word bars included, or null when the table has
  /// no such ayah.
  static Future<List<int>?> ayahUnits(int surah, int ayahNumber) async {
    final table = await _surah(surah);
    final ids = table['$ayahNumber'];
    return ids == null ? null : List<int>.from(ids);
  }

  /// The unit ids of one ayah split into its words.
  static Future<List<List<int>>?> ayahWords(int surah, int ayahNumber) async {
    final ids = await ayahUnits(surah, ayahNumber);
    if (ids == null) return null;
    final words = <List<int>>[];
    var current = <int>[];
    for (final id in ids) {
      if (id == 1) {
        if (current.isNotEmpty) words.add(current);
        current = <int>[];
        continue;
      }
      current.add(id);
    }
    if (current.isNotEmpty) words.add(current);
    return words;
  }

  /// Joins words back into one ayah's unit ids with a bar between them.
  static List<int> joinWords(List<List<int>> words) {
    final ids = <int>[];
    for (var i = 0; i < words.length; i++) {
      if (i > 0) ids.add(1);
      ids.addAll(words[i]);
    }
    return ids;
  }
}
