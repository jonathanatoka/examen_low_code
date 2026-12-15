import '../../models/scan_folder.dart';
import '../datasources/local_database.dart';

class FolderRepository {
  FolderRepository(this._local);
  final LocalDatabase _local;

  Future<int> saveFolder(ScanFolder folder) async {
    final existing = await _local.db.query(
      'scan_folders',
      where: 'path = ?',
      whereArgs: [folder.path],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await _local.db.update(
        'scan_folders',
        folder.toMap()..remove('id'),
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    }
    return _local.db.insert('scan_folders', folder.toMap());
  }

  Future<List<ScanFolder>> getFolders() async {
    final rows =
        await _local.db.query('scan_folders', orderBy: 'created_at DESC');
    return rows.map(ScanFolder.fromMap).toList();
  }

  Future<void> markScanned(int folderId, DateTime date) async {
    await _local.db.update(
      'scan_folders',
      {'last_scanned_at': date.toIso8601String()},
      where: 'id = ?',
      whereArgs: [folderId],
    );
  }

  Future<void> deleteFolder(int id) async {
    await _local.db.delete('scan_folders', where: 'id = ?', whereArgs: [id]);
  }
}
