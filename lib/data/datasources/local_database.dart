import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter/foundation.dart';

import 'dart:io';

import '../../core/constants/app_constants.dart';

class LocalDatabase {
  Database? _database;

  Future<void> initialize() async {
    if (_database != null) return;
    final dbPath = p.join(Directory.current.path, AppConstants.databaseName);

    debugPrint('EMPLACEMENT SQLITE : $dbPath');
    _database = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createSyncMeta(db);
          }
          if (oldVersion < 4) {
            // cpe : identifiant normalisé du produit (signature) ;
            // affected_cpe : produit concerné par une faille.
            await db.execute(
              'ALTER TABLE software_signatures ADD COLUMN cpe TEXT',
            );
            await db.execute(
              'ALTER TABLE vulnerabilities ADD COLUMN affected_cpe TEXT',
            );
          }
          if (oldVersion < 3) {
            // origin : 'remote' = catalogue Supabase / intégré,
            //          'local'  = signature créée par l'utilisateur.
            await db.execute(
              "ALTER TABLE software_signatures "
              "ADD COLUMN origin TEXT NOT NULL DEFAULT 'remote'",
            );
            await db.execute(
              "ALTER TABLE vulnerabilities "
              "ADD COLUMN origin TEXT NOT NULL DEFAULT 'remote'",
            );
          }
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE scan_folders (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              path TEXT NOT NULL UNIQUE,
              name TEXT NOT NULL,
              created_at TEXT NOT NULL,
              last_scanned_at TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE scan_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              folder_id INTEGER NOT NULL,
              started_at TEXT NOT NULL,
              completed_at TEXT,
              status TEXT NOT NULL,
              files_scanned INTEGER NOT NULL DEFAULT 0,
              FOREIGN KEY(folder_id) REFERENCES scan_folders(id)
            )
          ''');
          await db.execute('''
            CREATE TABLE scan_results (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              scan_id INTEGER NOT NULL,
              target_path TEXT NOT NULL,
              status TEXT NOT NULL,
              summary TEXT NOT NULL,
              created_at TEXT NOT NULL,
              software_name TEXT,
              detected_version TEXT,
              vulnerability_title TEXT,
              severity TEXT,
              official_url TEXT,
              FOREIGN KEY(scan_id) REFERENCES scan_history(id)
            )
          ''');
          await db.execute('''
            CREATE TABLE software_signatures (
              id TEXT PRIMARY KEY,
              software_name TEXT NOT NULL,
              vendor TEXT,
              platform TEXT NOT NULL DEFAULT 'windows',
              version TEXT NOT NULL,
              package_id TEXT,
              enabled INTEGER NOT NULL DEFAULT 1,
              origin TEXT NOT NULL DEFAULT 'remote',
              cpe TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE signature_items (
              id TEXT PRIMARY KEY,
              signature_id TEXT NOT NULL,
              relative_path TEXT NOT NULL,
              item_type TEXT NOT NULL,
              required INTEGER NOT NULL DEFAULT 1,
              sha256 TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE signature_vulnerabilities (
              signature_id TEXT NOT NULL,
              vulnerability_id TEXT NOT NULL,
              PRIMARY KEY(signature_id, vulnerability_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE vulnerabilities (
              id TEXT PRIMARY KEY,
              cve_id TEXT,
              title TEXT NOT NULL,
              description TEXT,
              severity TEXT NOT NULL,
              affected_versions TEXT NOT NULL,
              fixed_version TEXT,
              official_url TEXT,
              origin TEXT NOT NULL DEFAULT 'remote',
              affected_cpe TEXT
            )
          ''');
          await _createSyncMeta(db);
        },
      ),
    );
  }

  // Métadonnées de synchronisation : version du catalogue et date de
  // la dernière mise à jour des signatures.
  Future<void> _createSyncMeta(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Database get db {
    final value = _database;
    if (value == null)
      throw StateError('La base locale n’est pas initialisée.');
    return value;
  }
}
