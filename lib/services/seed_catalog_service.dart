import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../data/repositories/signature_repository.dart';

/// Catalogue de départ livré avec l'application (`assets/seed_catalog.json`).
///
/// Au premier lancement (base locale vide), il est copié dans SQLite : chaque
/// utilisateur dispose donc de signatures et de vulnérabilités sans rien
/// configurer, même hors ligne. Supabase reste la source officielle : la
/// synchronisation remplace ensuite ce catalogue par celui de Supabase
/// (s'il contient des signatures).
class SeedCatalogService {
  SeedCatalogService(this._local);

  static const assetPath = 'assets/seed_catalog.json';

  final SignatureRepository _local;

  /// Retourne true si le catalogue de départ a été chargé.
  Future<bool> seedIfEmpty() async {
    if (await _local.countSignatures() > 0) return false;

    try {
      final raw = await rootBundle.loadString(assetPath);
      return await importFromJson(raw);
    } catch (_) {
      // Pas de catalogue intégré : l'application reste utilisable, il
      // suffira de synchroniser avec Supabase.
      return false;
    }
  }

  /// Séparé de [seedIfEmpty] pour pouvoir être testé sans Flutter.
  Future<bool> importFromJson(String raw) async {
    final data = jsonDecode(raw) as Map<String, dynamic>;

    List<Map<String, Object?>> rows(String key) => [
      for (final row in (data[key] as List? ?? const []))
        Map<String, Object?>.from(row as Map),
    ];

    final signatures = rows('signatures');
    if (signatures.isEmpty) return false;

    await _local.replaceCatalog(
      signatures: signatures,
      items: rows('items'),
      links: rows('links'),
      vulnerabilities: rows('vulnerabilities'),
    );

    return true;
  }
}
