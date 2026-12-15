import 'package:flutter/foundation.dart';

import '../data/repositories/folder_repository.dart';
import '../data/repositories/scan_repository.dart';

class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel(this._folders, this._scans) {
    refresh();
  }
  final FolderRepository _folders;
  final ScanRepository _scans;

  int folderCount = 0;
  int scanCount = 0;
  int vulnerableCount = 0;

  Future<void> refresh() async {
    folderCount = (await _folders.getFolders()).length;
    scanCount = await _scans.getScanCount();
    vulnerableCount = await _scans.getLatestVulnerableCount();
    notifyListeners();
  }
}
