import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../data/repositories/signature_repository.dart';
import '../services/signature_generator_service.dart';
import '../services/signature_publisher_service.dart';
import '../services/signature_sync_service.dart';

/// Nom et version déduits du nom d'un dossier.
class FolderSuggestion {
  const FolderSuggestion(this.name, this.version);

  final String name;
  final String version;
}

/// État de l'écran « Créer signature ».
class GeneratorViewModel extends ChangeNotifier {
  GeneratorViewModel(
    this._service,
    this._signatures,
    this._publisher,
    this._sync,
  );

  final SignatureGeneratorService _service;
  final SignatureRepository _signatures;
  final SignaturePublisherService _publisher;
  final SignatureSyncService _sync;

  bool isBusy = false;
  String? errorMessage;

  GeneratedSignature? _result;
  SignatureDraft? _draft;

  /// Résultat de « Ajouter à ma base locale » (succès ou erreur).
  String? localMessage;
  bool localSuccess = false;

  /// Éléments retenus dans la signature (pour les montrer à l'utilisateur).
  List<GeneratedItem> get items => _result?.items ?? const [];

  /// Script SQL généré (null tant que rien n'a été généré).
  String? get sql => _result?.sql;

  String? get summary {
    final result = _result;
    if (result == null) return null;

    final truncated = result.partial
        ? ' (dossier volumineux : seuls les éléments les plus proches de '
            'la racine sont conservés)'
        : result.truncated
            ? ' (sur ${result.totalFound} trouvés : seuls les plus proches '
                'de la racine sont conservés)'
            : '';

    return 'Signature générée : ${result.itemCount} élément(s)$truncated.';
  }

  /// Déduit le nom et la version du nom du dossier
  /// (ex. « PixelView_4.1.0 » donne « PixelView » et « 4.1.0 »).
  FolderSuggestion suggestFromFolder(String path) {
    final base = p.basename(path);
    final match = RegExp(r'(\d+(?:\.\d+)+)').firstMatch(base);
    final version = match?.group(1) ?? '';
    var name = match == null ? base : base.replaceFirst(match.group(0)!, '');
    name = name
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return FolderSuggestion(name, version);
  }

  /// Crée la signature à partir des champs du formulaire. L'identifiant
  /// technique de la faille est fabriqué automatiquement.
  Future<void> createFromForm({
    required String folder,
    required String name,
    required String version,
    String vendor = '',
    String packageId = '',
    String cpe = '',
    bool withHash = false,
    bool dangerous = false,
    String problem = '',
    String severity = 'high',
    String affectedFrom = '',
    String affectedTo = '',
    String safeFrom = '',
    String safeTo = '',
  }) {
    final cleanName = name.trim();
    final cleanVersion = version.trim();
    final slug = cleanName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');

    final draft = SignatureDraft(
      name: cleanName,
      version: cleanVersion,
      vendor: vendor,
      packageId: packageId,
      cpe: cpe,
      platform: Platform.isWindows ? 'windows' : 'linux',
      withHash: withHash,
      cve: dangerous ? 'LOCAL-$slug-$cleanVersion' : null,
      vulnTitle: dangerous
          ? (problem.trim().isEmpty
              ? 'Version vulnérable de $cleanName'
              : problem.trim())
          : null,
      severity: severity,
      affectedFrom: dangerous ? affectedFrom : null,
      affectedTo: dangerous ? affectedTo : null,
      safeFrom: dangerous ? safeFrom : null,
      safeTo: dangerous ? safeTo : null,
    );

    return createSignature(folder, draft);
  }

  /// Vrai si une signature vient d'être créée (pour afficher le résultat).
  bool get hasResult => _result != null;

  /// Un seul clic : génère la signature puis l'ajoute directement dans la
  /// base Supabase (puis la récupère par synchronisation). Si Supabase est
  /// injoignable, elle est ajoutée à la base locale pour rester utilisable.
  Future<void> createSignature(String folderPath, SignatureDraft draft) async {
    await generate(folderPath, draft);
    final result = _result;
    if (result == null || errorMessage != null) return;

    if (!_publisher.isAvailable) {
      await addToLocal();
      return;
    }

    isBusy = true;
    notifyListeners();

    try {
      final published = await _publisher.publish(draft, result);

      if (!published.success) {
        isBusy = false;
        await addToLocal();
        localMessage = '${published.message}\n'
            'La signature a été ajoutée à votre base locale seulement.';
        notifyListeners();
        return;
      }

      // La signature est dans Supabase : on la récupère dans la base locale.
      final sync = await _sync.synchronize();
      localSuccess = sync.success;
      localMessage = sync.success
          ? '${published.message} Elle est maintenant dans la base locale : '
              'vous pouvez scanner.'
          : '${published.message}\nMais la synchronisation a échoué : '
              '${sync.message} Cliquez sur « Synchroniser » dans Mise à jour.';
    } catch (error) {
      localSuccess = false;
      localMessage = 'Erreur pendant l’envoi : $error';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> generate(String folderPath, SignatureDraft draft) async {
    errorMessage = null;
    localMessage = null;
    _result = null;

    if (folderPath.trim().isEmpty) {
      errorMessage = 'Choisissez d’abord le dossier du logiciel de référence.';
      notifyListeners();
      return;
    }

    isBusy = true;
    notifyListeners();

    try {
      _result = await _service.generate(folderPath, draft);
      _draft = draft;
    } on StateError catch (error) {
      errorMessage = error.message;
    } catch (error) {
      errorMessage = 'Erreur pendant la génération : $error';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Enregistre la signature dans la base locale : elle est reconnue
  /// immédiatement par les scans et conservée lors des synchronisations.
  Future<void> addToLocal() async {
    final result = _result;
    final draft = _draft;
    if (result == null || draft == null) return;

    isBusy = true;
    localMessage = null;
    notifyListeners();

    try {
      final error = await _signatures.addLocalSignature(
        softwareName: draft.name.trim(),
        vendor: (draft.vendor ?? '').trim().isEmpty ? null : draft.vendor!.trim(),
        platform: draft.platform,
        version: draft.version.trim(),
        packageId: draft.resolvedPackageId,
        cpe: draft.resolvedCpe,
        items: [
          for (final item in result.items)
            {
              'path': item.path,
              'type': item.isDirectory ? 'directory' : 'file',
              'sha256': item.sha256,
            },
        ],
        vulnerability: draft.hasVulnerability
            ? {
                'cve_id': draft.cve!.trim(),
                'title': draft.vulnTitle!.trim(),
                'severity': draft.severity,
                'affected_versions': jsonEncode(draft.affectedRules),
                'fixed_version': draft.fixedVersion.isEmpty
                    ? null
                    : draft.fixedVersion,
                'official_url': (draft.url ?? '').trim().isEmpty
                    ? null
                    : draft.url!.trim(),
              }
            : null,
      );

      localSuccess = error == null;
      localMessage = error ??
          'Signature ajoutée à votre base locale. Vous pouvez scanner '
              'un dossier dès maintenant.';
    } catch (error) {
      localSuccess = false;
      localMessage = 'Impossible d’ajouter la signature : $error';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  /// Écrit le SQL dans un fichier. Retourne un message d'erreur, ou null.
  Future<String?> saveTo(String path) async {
    final content = sql;
    if (content == null) return 'Aucun script à enregistrer.';

    try {
      await File(path).writeAsString(content);
      return null;
    } catch (error) {
      return 'Impossible d’enregistrer le fichier : $error';
    }
  }
}
