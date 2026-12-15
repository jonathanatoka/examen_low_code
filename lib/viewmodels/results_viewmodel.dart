import 'package:flutter/foundation.dart';

import '../data/repositories/scan_repository.dart';
import '../models/scan_result.dart';
import '../services/software_update_service.dart';

/// Les résultats d'une même analyse (un scan d'un dossier).
bool _isVuln(ScanResult r) => r.status == 'vulnerable' || r.status == 'probable';

class ScanGroup {
  ScanGroup({
    required this.scanId,
    required this.folderName,
    required this.folderPath,
    required this.startedAt,
    required this.filesScanned,
    required this.results,
  });

  final int scanId;
  final String folderName;
  final String folderPath;
  final DateTime? startedAt;
  final int filesScanned;
  final List<ScanResult> results;

  int get vulnerableCount =>
      results.where(_isVuln).length;
}

class ResultsViewModel extends ChangeNotifier {
  ResultsViewModel(this._repository, this._softwareUpdates, {this.onChanged}) {
    load();
  }

  final ScanRepository _repository;
  final SoftwareUpdateService _softwareUpdates;

  /// Ouvre la page officielle de l'éditeur (https uniquement).
  Future<bool> openOfficialPage(String? url) =>
      _softwareUpdates.openOfficialPage(url);

  /// Appelé après une suppression (pour rafraîchir le tableau de bord).
  final Future<void> Function()? onChanged;

  List<ScanResult> results = [];
  Map<int, Map<String, Object?>> _scanInfos = {};
  bool isLoading = false;

  /// true : seulement le dernier scan de chaque dossier ; false : tout.
  bool latestOnly = true;

  /// null = tous, sinon vulnerable / identified / unidentified.
  String? statusFilter;

  int get totalResults => results.length;

  int get vulnerableCount =>
      results.where(_isVuln).length;

  int get identifiedCount =>
      results.where((r) => r.status == 'identified').length;

  int get unidentifiedCount => results
      .where((r) => !_isVuln(r) && r.status != 'identified')
      .length;

  bool _matchesFilter(ScanResult r) {
    switch (statusFilter) {
      case 'vulnerable':
        return _isVuln(r);
      case 'identified':
        return r.status == 'identified';
      case 'unidentified':
        return !_isVuln(r) && r.status != 'identified';
      default:
        return true;
    }
  }

  /// Résultats filtrés, regroupés par analyse (la plus récente d'abord).
  List<ScanGroup> get groups {
    final byScan = <int, List<ScanResult>>{};

    for (final result in results.where(_matchesFilter)) {
      byScan.putIfAbsent(result.scanId, () => []).add(result);
    }

    final list = byScan.entries.map((entry) {
      final info = _scanInfos[entry.key];

      return ScanGroup(
        scanId: entry.key,
        folderName: (info?['folder_name'] as String?) ?? 'Dossier supprimé',
        folderPath: (info?['folder_path'] as String?) ?? '',
        startedAt: DateTime.tryParse((info?['started_at'] as String?) ?? ''),
        filesScanned: (info?['files_scanned'] as int?) ?? 0,
        results: entry.value,
      );
    }).toList();

    list.sort((a, b) => b.scanId.compareTo(a.scanId));
    return list;
  }

  void setStatusFilter(String? value) {
    statusFilter = value;
    notifyListeners();
  }

  Future<void> setLatestOnly(bool value) async {
    latestOnly = value;
    await load();
  }

  Future<void> deleteScan(int scanId) async {
    await _repository.deleteScan(scanId);
    await load();
    await onChanged?.call();
  }

  Future<void> deleteAll() async {
    await _repository.deleteAllScans();
    await load();
    await onChanged?.call();
  }

  Future<void> load() async {
    isLoading = true;
    notifyListeners();

    try {
      results = latestOnly
          ? await _repository.getLatestResults()
          : await _repository.getResults();
      _scanInfos = await _repository.getScanInfos();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
