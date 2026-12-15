import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/constants/app_constants.dart';

/// Inventaire de la structure d'un dossier.
///
/// Les empreintes SHA-256 ne sont plus calculées pour tous les fichiers
/// pendant le scan (trop lent) : elles sont calculées à la demande par
/// [hashOf], seulement pour les fichiers dont une signature exige une
/// empreinte.
class FolderScanReport {
  FolderScanReport({
    required this.fileCount,
    required this.directoryCount,
    required this.relativePaths,
    required this.errors,
    required this.filePaths,
    this.truncated = false,
    this.rootPath = '',
  });

  final int fileCount;
  final int directoryCount;

  /// Chemins relatifs préfixés par `D:` (dossier) ou `F:` (fichier).
  final List<String> relativePaths;
  final List<String> errors;

  /// Chemin relatif (casse d'origine) -> chemin absolu, pour les fichiers.
  final Map<String, String> filePaths;

  /// Vrai si la limite [AppConstants.maxFilesPerScan] a été atteinte.
  final bool truncated;

  /// Chemin du dossier scanné (sert à lire le nom du dossier).
  final String rootPath;

  final Map<String, String> _hashCache = {};

  late final Map<String, String> _lowerIndex = {
    for (final key in filePaths.keys) key.toLowerCase(): key,
  };

  /// SHA-256 d'un fichier (chemin relatif, insensible à la casse), ou null.
  Future<String?> hashOf(String relativePath) async {
    final original = _lowerIndex[relativePath.toLowerCase()];
    if (original == null) return null;

    final cached = _hashCache[original];
    if (cached != null) return cached;

    try {
      final digest = await sha256
          .bind(File(filePaths[original]!).openRead())
          .first;
      return _hashCache[original] = digest.toString().toLowerCase();
    } catch (_) {
      return null;
    }
  }
}

class FolderScannerService {
  Future<FolderScanReport> scan(String rootPath) async {
    final root = Directory(rootPath);

    if (!await root.exists()) {
      throw FileSystemException(
        'Le dossier sélectionné n’existe pas.',
        rootPath,
      );
    }

    int files = 0;
    int directories = 0;
    bool truncated = false;

    final paths = <String>[];
    final errors = <String>[];
    final filePaths = <String, String>{};

    // Exploration manuelle pour continuer malgré les accès refusés.
    final pendingDirectories = <Directory>[root];

    while (pendingDirectories.isNotEmpty && !truncated) {
      final currentDirectory = pendingDirectories.removeLast();

      try {
        await for (final entity in currentDirectory.list(followLinks: false)) {
          if (paths.length >= AppConstants.maxFilesPerScan) {
            errors.add(
              'Limite de ${AppConstants.maxFilesPerScan} éléments atteinte : '
              'le scan est partiel.',
            );
            truncated = true;
            break;
          }

          try {
            final relative = p
                .relative(entity.path, from: rootPath)
                .replaceAll('\\', '/');

            if (entity is Directory) {
              directories++;
              paths.add('D:$relative');
              pendingDirectories.add(entity);
            } else if (entity is File) {
              files++;
              paths.add('F:$relative');
              filePaths[relative] = entity.path;
            }
          } catch (error) {
            errors.add('Erreur sur ${entity.path} : $error');
          }
        }
      } catch (error) {
        errors.add(
          'Accès refusé ou dossier inaccessible : ${currentDirectory.path}',
        );
      }
    }

    return FolderScanReport(
      fileCount: files,
      directoryCount: directories,
      relativePaths: paths,
      errors: errors,
      filePaths: filePaths,
      truncated: truncated,
      rootPath: rootPath,
    );
  }
}
