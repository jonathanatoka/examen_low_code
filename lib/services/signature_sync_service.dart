import 'dart:convert';

import '../data/datasources/supabase_datasource.dart';
import '../data/repositories/signature_repository.dart';

/// Résultat d'une synchronisation, utilisable directement par le ViewModel.
class SyncResult {
  const SyncResult({
    required this.success,
    required this.message,
    this.upToDate = false,
  });

  final bool success;
  final bool upToDate;
  final String message;
}

/// Copie le catalogue de signatures de Supabase vers SQLite.
///
/// 1. lecture de la version du catalogue distant (table `catalog_meta`) ;
/// 2. si elle est identique à la version locale, rien n'est téléchargé ;
/// 3. sinon, le catalogue complet est téléchargé puis remplacé localement
///    dans une seule transaction (tout ou rien).
///
/// Sans table `catalog_meta`, le service fait une synchronisation complète
/// à chaque appel.
class SignatureSyncService {
  SignatureSyncService(this._remote, this._local);

  final SupabaseDataSource _remote;
  final SignatureRepository _local;

  static const _pageSize = 1000;

  Future<SyncResult> synchronize() async {
    final client = _remote.client;

    if (client == null) {
      return const SyncResult(
        success: false,
        message: 'Supabase non configuré.',
      );
    }

    if (client.auth.currentSession == null) {
      return const SyncResult(
        success: false,
        message: 'Veuillez vous connecter.',
      );
    }

    try {
      final remoteVersion = await _fetchRemoteVersion();
      final localVersion = await _local.getCatalogVersion();
      final localCount = await _local.countSignatures();

      if (remoteVersion != null &&
          remoteVersion == localVersion &&
          localCount > 0) {
        return SyncResult(
          success: true,
          upToDate: true,
          message:
              'Les signatures sont déjà à jour '
              '(version $remoteVersion, $localCount signatures).',
        );
      }

      final remoteSignatures = await _fetchAll('software_signatures');

      if (remoteSignatures.isEmpty) {
        return const SyncResult(
          success: false,
          message:
              'Le catalogue Supabase est vide. '
              'Aucune signature à synchroniser.',
        );
      }

      final remoteItems = await _fetchAll('signature_items');
      final remoteLinks = await _fetchAll('signature_vulnerabilities');
      final remoteVulnerabilities = await _fetchAll('vulnerabilities');

      final signatures = <Map<String, Object?>>[];
      for (final row in remoteSignatures) {
        // Anciennes colonnes (is_active, latest_version, slug) acceptées.
        final enabled = _bool(row['enabled'] ?? row['is_active'], true);
        if (!enabled) continue;

        signatures.add({
          'id': row['id'].toString(),
          'software_name': row['software_name'],
          'vendor': row['vendor'],
          'platform': (row['platform'] ?? 'windows')
              .toString()
              .trim()
              .toLowerCase(),
          'version': (row['version'] ?? row['latest_version'] ?? '').toString(),
          'package_id': row['package_id'] ?? row['slug'],
          'enabled': 1,
          'cpe': row['cpe'],
        });
      }

      final activeIds = {for (final s in signatures) s['id'] as String};

      final items = <Map<String, Object?>>[];
      for (final row in remoteItems) {
        final signatureId = row['signature_id'].toString();
        if (!activeIds.contains(signatureId)) continue;

        items.add({
          'id': row['id'].toString(),
          'signature_id': signatureId,
          'relative_path': row['relative_path'],
          'item_type': row['item_type'],
          'required': _bool(row['required'] ?? row['is_required'], true)
              ? 1
              : 0,
          'sha256': row['sha256'],
        });
      }

      final links = <Map<String, Object?>>[];
      final usedVulnerabilityIds = <String>{};
      for (final row in remoteLinks) {
        final signatureId = row['signature_id'].toString();
        if (!activeIds.contains(signatureId)) continue;

        final vulnerabilityId = row['vulnerability_id'].toString();
        usedVulnerabilityIds.add(vulnerabilityId);

        links.add({
          'signature_id': signatureId,
          'vulnerability_id': vulnerabilityId,
        });
      }

      final vulnerabilities = <Map<String, Object?>>[];
      for (final row in remoteVulnerabilities) {
        final id = row['id'].toString();
        // Une faille est gardée si elle est liée à une signature OU si elle
        // vise un produit (affected_cpe).
        final hasCpe =
            (row['affected_cpe'] ?? '').toString().trim().isNotEmpty;
        if (!usedVulnerabilityIds.contains(id) && !hasCpe) continue;

        final rules = row['affected_versions'] ?? row['affected_version_rules'];

        vulnerabilities.add({
          'id': id,
          'cve_id': row['cve_id'],
          'title': row['title'],
          'description': row['description'],
          'severity': (row['severity'] ?? 'unknown').toString().toLowerCase(),
          'affected_versions': rules is String ? rules : jsonEncode(rules),
          'fixed_version': row['fixed_version'],
          'official_url': row['official_url'],
          'affected_cpe': row['affected_cpe'],
        });
      }

      await _local.replaceCatalog(
        signatures: signatures,
        items: items,
        links: links,
        vulnerabilities: vulnerabilities,
        catalogVersion: remoteVersion,
      );

      return SyncResult(
        success: true,
        message:
            'Synchronisation réussie : '
            '${signatures.length} signatures, '
            '${items.length} éléments, '
            '${vulnerabilities.length} vulnérabilités'
            '${remoteVersion != null ? ' (version $remoteVersion)' : ''}.',
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Erreur de synchronisation : $e',
      );
    }
  }

  /// Version du catalogue distant, ou null si la table n'existe pas.
  Future<int?> _fetchRemoteVersion() async {
    try {
      final row = await _remote.client!
          .from('catalog_meta')
          .select('version')
          .eq('id', 1)
          .maybeSingle();

      final value = row?['version'];
      if (value is int) return value;
      return int.tryParse(value?.toString() ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Lit une table entière par pages de 1000 lignes (limite de l'API).
  Future<List<Map<String, dynamic>>> _fetchAll(String table) async {
    final rows = <Map<String, dynamic>>[];
    var from = 0;

    while (true) {
      final page = await _remote.client!
          .from(table)
          .select()
          .range(from, from + _pageSize - 1);

      rows.addAll(page);

      if (page.length < _pageSize) break;
      from += _pageSize;
    }

    return rows;
  }

  bool _bool(Object? value, bool fallback) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().toLowerCase();
    if (text == 'true' || text == 't' || text == '1') return true;
    if (text == 'false' || text == 'f' || text == '0') return false;
    return fallback;
  }
}
