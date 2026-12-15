import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../data/repositories/folder_repository.dart';
import '../data/repositories/scan_repository.dart';
import '../models/scan_folder.dart';
import '../models/scan_result.dart';
import '../services/folder_scanner_service.dart';
import '../services/signature_matcher_service.dart';

class ScanViewModel extends ChangeNotifier {
  ScanViewModel(
    this._folders,
    this._scans,
    this._scanner,
    this._matcher, {
    this.onFoldersChanged,
    this.onResultsChanged,
  }) {
    loadFolders();
  }

  final FolderRepository _folders;
  final ScanRepository _scans;
  final FolderScannerService _scanner;
  final SignatureMatcherService _matcher;

  final Future<void> Function()? onFoldersChanged;
  final Future<void> Function()? onResultsChanged;

  List<ScanFolder> folders = [];

  bool isBusy = false;
  String? message;

  int? lastScanId;
  int lastFilesScanned = 0;

  Future<void> loadFolders() async {
    folders = await _folders.getFolders();
    notifyListeners();
  }

  Future<void> registerFolder(String path) async {
    try {
      await _folders.saveFolder(
        ScanFolder(
          path: path,
          name: p.basename(p.normalize(path)),
          createdAt: DateTime.now(),
        ),
      );

      message = 'Dossier enregistré avec succès.';

      await loadFolders();
      await onFoldersChanged?.call();
    } catch (e) {
      message = 'Erreur : $e';
      notifyListeners();
    }
  }

  Future<void> removeFolder(int id) async {
    await _folders.deleteFolder(id);

    message = 'Dossier supprimé.';

    await loadFolders();
    await onFoldersChanged?.call();
  }

  Future<void> scanFolder(ScanFolder folder) async {
    if (folder.id == null || isBusy) return;

    isBusy = true;
    message = 'Analyse des fichiers en cours...';
    lastFilesScanned = 0;

    notifyListeners();

    int? scanId;

    try {
      scanId = await _scans.startScan(folder.id!);
      lastScanId = scanId;

      final report = await _scanner.scan(folder.path);

      lastFilesScanned = report.fileCount;

      message = 'Comparaison avec les signatures...';
      notifyListeners();

      final assessment = await _matcher.assess(report);

      // Enregistrement des vulnérabilités détectées.
      for (final finding in assessment.findings) {
        await _scans.saveResult(
          ScanResult(
            scanId: scanId,
            targetPath: finding.targetPath.isEmpty
                ? folder.path
                : p.join(folder.path, finding.targetPath),
            status: finding.status,
            summary: finding.summary,
            createdAt: DateTime.now(),
            softwareName: finding.softwareName,
            detectedVersion: finding.detectedVersion,
            vulnerabilityTitle: finding.vulnerabilityTitle,
            severity: finding.severity,
            officialUrl: finding.officialUrl,
          ),
        );
      }

      await _scans.finishScan(
        scanId,
        report.fileCount,
      );

      await _folders.markScanned(
        folder.id!,
        DateTime.now(),
      );

      message = '${assessment.message} '
          'Erreurs d’accès : ${report.errors.length}.';
    } catch (e) {
      if (scanId != null) {
        await _scans.finishScan(
          scanId,
          lastFilesScanned,
          status: 'failed',
        );
      }

      message = 'Erreur pendant le scan : $e';
    } finally {
      isBusy = false;

      await loadFolders();
      await onFoldersChanged?.call();
      await onResultsChanged?.call();

      notifyListeners();
    }
  }
}
