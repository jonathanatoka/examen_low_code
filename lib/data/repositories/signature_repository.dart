import 'dart:math';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../models/software_signature.dart';
import '../datasources/local_database.dart';

class SignatureRepository {
  SignatureRepository(this._local);

  final LocalDatabase _local;

  Future<List<SoftwareSignature>> getEnabledSignatures() async {
    final rows = await _local.db.query(
      'software_signatures',
      where: 'enabled = ?',
      whereArgs: [1],
    );

    return rows.map(SoftwareSignature.fromMap).toList();
  }

  Future<int> countSignatures() async {
    final result = await _local.db.rawQuery(
      'SELECT COUNT(*) AS total FROM software_signatures',
    );

    return (result.first['total'] as int?) ?? 0;
  }

  Future<void> replaceCatalog({
    required List<Map<String, Object?>> signatures,
    required List<Map<String, Object?>> items,
    required List<Map<String, Object?>> links,
    required List<Map<String, Object?>> vulnerabilities,
    int? catalogVersion,
  }) async {
    await _local.db.transaction((txn) async {
      // Seul le catalogue « remote » est remplacé : les signatures créées
      // par l'utilisateur (origin = 'local') sont conservées.
      const remoteSignatures =
          "SELECT id FROM software_signatures WHERE origin = 'remote'";
      await txn.execute(
        'DELETE FROM signature_vulnerabilities '
        'WHERE signature_id IN ($remoteSignatures)',
      );
      await txn.execute(
        'DELETE FROM signature_items WHERE signature_id IN ($remoteSignatures)',
      );
      await txn.delete('software_signatures', where: "origin = 'remote'");
      await txn.delete('vulnerabilities', where: "origin = 'remote'");

      for (final row in vulnerabilities) {
        await txn.insert('vulnerabilities', row);
      }

      for (final row in signatures) {
        await txn.insert('software_signatures', row);
      }

      for (final row in items) {
        await txn.insert('signature_items', row);
      }

      for (final row in links) {
        await txn.insert('signature_vulnerabilities', row);
      }

      // Tout est écrit dans la même transaction : si une insertion échoue,
      // l'ancien catalogue local reste intact.
      await _setMeta(txn, 'last_sync', DateTime.now().toIso8601String());
      if (catalogVersion != null) {
        await _setMeta(txn, 'catalog_version', catalogVersion.toString());
      } else {
        await txn.delete(
          'sync_meta',
          where: 'key = ?',
          whereArgs: ['catalog_version'],
        );
      }
    });
  }

  /// Ajoute une signature créée par l'utilisateur (origin = 'local').
  /// Elle est reconnue immédiatement par les scans et survit aux
  /// synchronisations. Retourne un message d'erreur, ou null si tout va bien.
  ///
  /// [items] : lignes {path, type ('file'|'directory'), sha256}.
  /// [vulnerability] (facultatif) : {cve_id, title, severity,
  /// affected_versions, fixed_version, official_url}.
  Future<String?> addLocalSignature({
    required String softwareName,
    required String? vendor,
    required String platform,
    required String version,
    required String packageId,
    required List<Map<String, Object?>> items,
    Map<String, Object?>? vulnerability,
    String? cpe,
  }) {
    return _local.db.transaction<String?>((txn) async {
      final existing = await txn.query(
        'software_signatures',
        where: 'package_id = ? AND version = ?',
        whereArgs: [packageId, version],
      );

      // Même logiciel et même version déjà dans le catalogue synchronisé.
      if (existing.any((row) => row['origin'] != 'local')) {
        return 'Cette version de ce logiciel existe déjà dans le catalogue '
            'synchronisé : inutile de la recréer.';
      }

      // Une ancienne version locale du même logiciel est remplacée.
      for (final row in existing) {
        final oldId = row['id'] as String;
        await txn.delete(
          'signature_items',
          where: 'signature_id = ?',
          whereArgs: [oldId],
        );
        await txn.delete(
          'signature_vulnerabilities',
          where: 'signature_id = ?',
          whereArgs: [oldId],
        );
        await txn.delete('software_signatures', where: 'id = ?', whereArgs: [oldId]);
      }

      final signatureId = _newId();

      await txn.insert('software_signatures', {
        'id': signatureId,
        'software_name': softwareName,
        'vendor': vendor,
        'platform': platform,
        'version': version,
        'package_id': packageId,
        'enabled': 1,
        'origin': 'local',
        'cpe': cpe,
      });

      for (final item in items) {
        await txn.insert('signature_items', {
          'id': _newId(),
          'signature_id': signatureId,
          'relative_path': item['path'],
          'item_type': item['type'],
          'required': 1,
          'sha256': item['sha256'],
        });
      }

      if (vulnerability != null) {
        final cve = vulnerability['cve_id'] as String?;
        String? vulnerabilityId;

        // La faille existe peut-être déjà (même identifiant CVE).
        if (cve != null && cve.isNotEmpty) {
          final found = await txn.query(
            'vulnerabilities',
            columns: ['id'],
            where: 'cve_id = ?',
            whereArgs: [cve],
            limit: 1,
          );
          if (found.isNotEmpty) vulnerabilityId = found.first['id'] as String;
        }

        if (vulnerabilityId == null) {
          vulnerabilityId = _newId();
          await txn.insert('vulnerabilities', {
            'id': vulnerabilityId,
            'cve_id': cve,
            'title': vulnerability['title'],
            'description': vulnerability['title'],
            'severity': vulnerability['severity'],
            'affected_versions': vulnerability['affected_versions'],
            'fixed_version': vulnerability['fixed_version'],
            'official_url': vulnerability['official_url'],
            'origin': 'local',
            'affected_cpe': cpe,
          });
        }

        await txn.insert('signature_vulnerabilities', {
          'signature_id': signatureId,
          'vulnerability_id': vulnerabilityId,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      return null;
    });
  }

  /// Identifiant aléatoire de 128 bits (format UUID v4).
  String _newId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> _setMeta(DatabaseExecutor db, String key, String value) {
    return db.insert('sync_meta', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> _getMeta(String key) async {
    final rows = await _local.db.query(
      'sync_meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<int?> getCatalogVersion() async {
    final value = await _getMeta('catalog_version');
    return value == null ? null : int.tryParse(value);
  }

  Future<DateTime?> getLastSync() async {
    final value = await _getMeta('last_sync');
    return value == null ? null : DateTime.tryParse(value);
  }

  Future<List<Map<String, Object?>>> getItems(String signatureId) {
    return _local.db.query(
      'signature_items',
      where: 'signature_id = ?',
      whereArgs: [signatureId],
    );
  }

  Future<List<Map<String, Object?>>> getVulnerabilities(String signatureId) {
    return _local.db.rawQuery(
      '''
      SELECT v.*
      FROM vulnerabilities v
      INNER JOIN signature_vulnerabilities sv
      ON sv.vulnerability_id = v.id
      WHERE sv.signature_id = ?
    ''',
      [signatureId],
    );
  }
}
