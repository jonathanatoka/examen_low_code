import '../../models/scan_history.dart';
import '../../models/scan_result.dart';
import '../datasources/local_database.dart';

class ScanRepository {
  ScanRepository(this._local);
  final LocalDatabase _local;

  Future<int> startScan(int folderId) => _local.db.insert(
    'scan_history',
    ScanHistory(
      folderId: folderId,
      startedAt: DateTime.now(),
      status: 'running',
    ).toMap()..remove('id'),
  );

  Future<void> finishScan(
    int scanId,
    int count, {
    String status = 'completed',
  }) async {
    await _local.db.update(
      'scan_history',
      {
        'completed_at': DateTime.now().toIso8601String(),
        'files_scanned': count,
        'status': status,
      },
      where: 'id = ?',
      whereArgs: [scanId],
    );
  }

  Future<void> saveResult(ScanResult result) async {
    await _local.db.insert('scan_results', result.toMap()..remove('id'));
  }

  Future<List<ScanResult>> getResults() async {
    final rows = await _local.db.query(
      'scan_results',
      orderBy: 'created_at DESC',
    );
    return rows.map(ScanResult.fromMap).toList();
  }

  /// Résultats du dernier scan terminé de chaque dossier.
  Future<List<ScanResult>> getLatestResults() async {
    final rows = await _local.db.rawQuery('''
      SELECT r.*
      FROM scan_results r
      WHERE r.scan_id IN (
        SELECT MAX(id) FROM scan_history
        WHERE status = 'completed'
        GROUP BY folder_id
      )
      ORDER BY r.created_at DESC
    ''');
    return rows.map(ScanResult.fromMap).toList();
  }

  Future<int> getLatestVulnerableCount() async {
    final rows = await _local.db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM scan_results
      WHERE status IN ('vulnerable', 'probable')
        AND scan_id IN (
          SELECT MAX(id) FROM scan_history
          WHERE status = 'completed'
          GROUP BY folder_id
        )
    ''');
    return (rows.first['total'] as int?) ?? 0;
  }

  /// Informations de chaque scan (dossier, date), pour regrouper les
  /// résultats par analyse.
  Future<Map<int, Map<String, Object?>>> getScanInfos() async {
    final rows = await _local.db.rawQuery('''
      SELECT h.id, h.started_at, h.files_scanned,
             f.name AS folder_name, f.path AS folder_path
      FROM scan_history h
      LEFT JOIN scan_folders f ON f.id = h.folder_id
    ''');
    return {for (final row in rows) row['id'] as int: row};
  }

  /// Supprime une analyse et tous ses résultats.
  Future<void> deleteScan(int scanId) async {
    await _local.db.transaction((txn) async {
      await txn.delete(
        'scan_results',
        where: 'scan_id = ?',
        whereArgs: [scanId],
      );
      await txn.delete('scan_history', where: 'id = ?', whereArgs: [scanId]);
    });
  }

  /// Supprime tout l'historique des analyses (les dossiers enregistrés et
  /// le catalogue de signatures sont conservés).
  Future<void> deleteAllScans() async {
    await _local.db.transaction((txn) async {
      await txn.delete('scan_results');
      await txn.delete('scan_history');
    });
  }

  Future<int> getScanCount() async {
    final rows = await _local.db.rawQuery(
      'SELECT COUNT(*) AS total FROM scan_history',
    );
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<int> getResultCount() async {
    final rows = await _local.db.rawQuery(
      "SELECT COUNT(*) AS total FROM scan_results WHERE status IN ('vulnerable', 'probable')",
    );
    return (rows.first['total'] as int?) ?? 0;
  }
}
