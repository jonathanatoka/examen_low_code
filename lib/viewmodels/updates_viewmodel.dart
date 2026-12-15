import 'package:flutter/foundation.dart';

import '../data/repositories/signature_repository.dart';
import '../services/signature_sync_service.dart';

class UpdatesViewModel extends ChangeNotifier {
  UpdatesViewModel(this._sync, this._signatures) {
    loadStatus();
  }

  final SignatureSyncService _sync;
  final SignatureRepository _signatures;

  bool isBusy = false;
  bool lastSyncFailed = false;

  int localSignatureCount = 0;
  int? localCatalogVersion;
  DateTime? lastSync;

  String message =
      'Les signatures locales sont utilisées pour les analyses hors ligne.';

  /// État de la copie locale (affiché dans l'écran Mise à jour).
  Future<void> loadStatus() async {
    localSignatureCount = await _signatures.countSignatures();
    localCatalogVersion = await _signatures.getCatalogVersion();
    lastSync = await _signatures.getLastSync();
    notifyListeners();
  }

  Future<void> synchronize() async {
    isBusy = true;
    notifyListeners();

    try {
      final result = await _sync.synchronize();
      message = result.message;
      lastSyncFailed = !result.success;
    } catch (error) {
      message = 'Erreur de synchronisation : $error';
      lastSyncFailed = true;
    } finally {
      isBusy = false;
      await loadStatus();
    }
  }
}
