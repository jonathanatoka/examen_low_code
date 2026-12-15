import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/constants/app_constants.dart';
import '../core/utils/cpe.dart';
import '../core/utils/version_rules.dart';
import '../data/repositories/signature_repository.dart';
import '../data/repositories/vulnerability_repository.dart';
import '../models/software_signature.dart';
import 'folder_scanner_service.dart';

class ScanFinding {
  const ScanFinding({
    required this.status,
    required this.targetPath,
    required this.summary,
    this.softwareName,
    this.detectedVersion,
    this.vulnerabilityTitle,
    this.severity,
    this.officialUrl,
  });

  final String status;

  /// Dossier d'installation reconnu, relatif au dossier scanné
  /// (chaîne vide = le dossier scanné lui-même).
  final String targetPath;
  final String summary;

  final String? softwareName;
  final String? detectedVersion;
  final String? vulnerabilityTitle;
  final String? severity;
  final String? officialUrl;
}

class StructuralAssessment {
  const StructuralAssessment({
    required this.status,
    required this.message,
    required this.findings,
  });

  final String status;
  final String message;
  final List<ScanFinding> findings;
}

/// Élément d'une signature, normalisé pour la comparaison.
class _SignatureItem {
  const _SignatureItem({
    required this.path,
    required this.isDirectory,
    required this.required,
    this.sha256,
  });

  /// Chemin relatif en minuscules, séparateur `/`.
  final String path;
  final bool isDirectory;
  final bool required;
  final String? sha256;

  factory _SignatureItem.fromRow(Map<String, Object?> row) {
    var path = row['relative_path'].toString().replaceAll('\\', '/').trim();
    while (path.startsWith('./') || path.startsWith('/')) {
      path = path.startsWith('./') ? path.substring(2) : path.substring(1);
    }
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    final type = row['item_type'].toString().toLowerCase();
    final hash = row['sha256']?.toString().trim().toLowerCase();

    return _SignatureItem(
      path: path.toLowerCase(),
      isDirectory: type == 'directory' || type == 'dir',
      required: row['required'] == 1 || row['required'] == true,
      sha256: (hash == null || hash.isEmpty) ? null : hash,
    );
  }
}

/// Un logiciel reconnu à un emplacement précis.
class _Match {
  const _Match({
    required this.signature,
    required this.rootLower,
    required this.rootOriginal,
    required this.matchedCount,
    required this.hashesVerified,
  });

  final SoftwareSignature signature;
  final String rootLower;
  final String rootOriginal;
  final int matchedCount;
  final int hashesVerified;
}

/// Structure reconnue, mais un fichier dont l'empreinte diffère.
class _Modified {
  const _Modified({
    required this.signature,
    required this.rootOriginal,
    required this.file,
  });

  final SoftwareSignature signature;
  final String rootOriginal;
  final String file;
}

class SignatureMatcherService {
  SignatureMatcherService(
    this._signatures,
    this._vulnerabilities, {
    Future<String?> Function(String installPath)? installedVersion,
  }) : _installedVersion = installedVersion;

  final SignatureRepository _signatures;
  final VulnerabilityRepository _vulnerabilities;

  /// Version déclarée par l'installateur pour un dossier (programmes
  /// installés sous Windows). Facultatif : null = indice non utilisé.
  final Future<String?> Function(String installPath)? _installedVersion;

  static const _severityRank = {
    'critical': 0,
    'high': 1,
    'medium': 2,
    'low': 3,
    'unknown': 4,
  };

  Future<StructuralAssessment> assess(FolderScanReport report) async {
    final signatures = (await _signatures.getEnabledSignatures())
        .where(_isForThisPlatform)
        .toList();

    if (signatures.isEmpty) {
      return const StructuralAssessment(
        status: 'unknown',
        message:
            'Aucune signature locale disponible. '
            'Synchronisez les signatures dans l’écran Mise à jour.',
        findings: [
          ScanFinding(
            status: 'unknown',
            targetPath: '',
            summary: 'Le catalogue de signatures est vide.',
          ),
        ],
      );
    }

    final paths = {for (final path in report.relativePaths) path.toLowerCase()};
    final roots = _candidateRoots(report);

    // 1. Comparer chaque signature à chaque racine possible.
    final candidates = <_Match>[];
    final modified = <_Modified>[];

    for (final signature in signatures) {
      final rows = await _signatures.getItems(signature.id);
      final items = rows.map(_SignatureItem.fromRow).toList();

      if (items.isEmpty) continue;

      for (final root in roots.entries) {
        final matchedItems = _structureMatches(items, root.key, paths);
        if (matchedItems == null) continue;

        final check = await _verifyHashes(matchedItems, root.key, report);

        // Règle « empreintes » : une différence n'est pas une vulnérabilité,
        // c'est un fichier modifié ou une autre version : à examiner.
        if (check.mismatch != null) {
          modified.add(
            _Modified(
              signature: signature,
              rootOriginal: root.value,
              file: check.mismatch!,
            ),
          );
          continue;
        }
        final hashesVerified = check.verified;

        candidates.add(
          _Match(
            signature: signature,
            rootLower: root.key,
            rootOriginal: root.value,
            matchedCount: matchedItems.length,
            hashesVerified: hashesVerified,
          ),
        );
      }
    }

    // 2. Plusieurs signatures d'un même logiciel au même endroit : on les
    //    regroupe. La plus précise sert de référence.
    final groups = _groupBySoftware(candidates);

    // 3. Pour chaque logiciel reconnu : on lit SA version (celle du
    //    logiciel scanné), puis on la compare aux règles des failles.
    final baseNote = await _baseNote();
    final findings = <ScanFinding>[];
    final cache = <String, List<Map<String, Object?>>>{};
    final productCache = <String, List<Map<String, Object?>>>{};
    final fileIndex = {
      for (final key in report.filePaths.keys) key.toLowerCase(): key,
    };
    int confirmed = 0;
    int probable = 0;

    for (final group in groups) {
      final match = group.first;
      final signature = match.signature;

      // 1) Empreinte SHA-256 : si la signature retenue contient des
      //    empreintes et qu'elles correspondent, sa version est PROUVÉE.
      // 2) Sinon : fichier de version, nom du dossier, programmes installés.
      final detected = match.hashesVerified > 0
          ? (
              version: signature.version,
              origin: 'prouvée par ${match.hashesVerified} empreinte(s) '
                  'SHA-256 correspondante(s)',
            )
          : await _detectVersion(report, fileIndex, match);
      final versionKnown = detected != null;
      final version = detected?.version ?? signature.version;
      final origin = detected?.origin ??
          'non trouvée dans le dossier : version de la signature utilisée';

      // Failles liées à n'importe quelle signature du groupe (sans doublon).
      final seen = <String>{};
      final linked = <Map<String, Object?>>[];
      for (final candidate in group) {
        final rows = cache[candidate.signature.id] ??= await _vulnerabilities
            .forSignature(candidate.signature.id);
        for (final row in rows) {
          if (seen.add(row['id'].toString())) linked.add(row);
        }

        // Failles qui visent le même produit (CPE), même sans lien direct.
        final key = Cpe.productKey(candidate.signature.cpe);
        if (key != null) {
          final byProduct = productCache[key] ??=
              await _vulnerabilities.forProduct(key);
          for (final row in byProduct) {
            if (seen.add(row['id'].toString())) linked.add(row);
          }
        }
      }

      final states = {
        for (final row in linked)
          row: VersionRules.classify(version, row['affected_versions']?.toString()),
      };
      final applicable = [
        for (final e in states.entries)
          if (e.value == VersionState.vulnerable ||
              e.value == VersionState.vulnerableBeforeSafe)
            e.key,
      ];

      // Preuves communes à tous les constats de ce logiciel.
      final proof =
          '${match.matchedCount} élément(s) de la signature retrouvé(s)'
          '${match.hashesVerified > 0 ? ', ${match.hashesVerified} empreinte(s) SHA-256 vérifiée(s)' : ''}.';

      if (applicable.isEmpty) {
        // Version dans une plage « non vulnérable » ?
        final safeRow = states.entries
            .where((e) => e.value == VersionState.safe)
            .map((e) => e.key)
            .firstOrNull;

        final detail = StringBuffer();
        if (safeRow != null) {
          detail
            ..writeln(
              'Version $version dans la plage non vulnérable '
              '(${VersionRules.rangeLabel(VersionRules.safeRanges(safeRow['affected_versions']?.toString()).first)}).',
            )
            ..writeln(VersionRules.updateAdvice(safeRow['affected_versions']?.toString()));
        } else if (linked.isNotEmpty) {
          detail.writeln(
            'Failles connues pour ce logiciel : '
            '${linked.map((r) => '${r['cve_id'] ?? r['title']} (versions '
                'concernées ${VersionRules.readableRule(r['affected_versions']?.toString())})').join(' ; ')}'
            ' — la version $version n’est pas concernée.',
          );
        }

        findings.add(
          ScanFinding(
            status: 'identified',
            targetPath: match.rootOriginal,
            summary:
                'Aucune vulnérabilité détectée pour ${signature.softwareName} '
                '$version.\n'
                '$detail'
                'Version : $origin.\n'
                'Preuve : $proof\n'
                '$baseNote Ce résultat n’est pas une garantie de sécurité.',
            softwareName: signature.softwareName,
            detectedVersion: version,
          ),
        );
        continue;
      }

      for (final row in applicable) {
        // Version lue sur le logiciel = confirmé ; version de la signature
        // seulement = probable (donnée importante non vérifiée).
        if (versionKnown) {
          confirmed++;
        } else {
          probable++;
        }

        final cve = row['cve_id']?.toString();
        final title = row['title']?.toString() ?? 'Vulnérabilité';
        final fixed = row['fixed_version']?.toString() ?? '';
        final beforeSafe =
            states[row] == VersionState.vulnerableBeforeSafe;
        final rules = VersionRules.readableRule(row['affected_versions']?.toString());
        final nearest = VersionRules.nearestSafe(version, row['affected_versions']?.toString());
        final action = nearest != null
            ? 'Action recommandée : mettre à jour vers la version $nearest '
                '(la plus proche dans la plage non vulnérable).'
            : fixed.isNotEmpty
                ? 'Action recommandée : mettre à jour vers la version $fixed '
                    'ou plus récente.'
                : 'Action recommandée : consulter la page de l’éditeur.';

        findings.add(
          ScanFinding(
            status: versionKnown ? 'vulnerable' : 'probable',
            targetPath: match.rootOriginal,
            summary:
                '${signature.softwareName} $version '
                '${versionKnown ? 'est vulnérable' : 'est probablement vulnérable'}'
                '.\n'
                'Règle : ${beforeSafe ? 'version antérieure à la plage non vulnérable (plage vulnérable : $rules)' : 'version concernée $rules'} ; '
                'version trouvée $version ($origin).\n'
                'Preuve : $proof\n'
                '$action\n'
                '$baseNote',
            softwareName: signature.softwareName,
            detectedVersion: version,
            vulnerabilityTitle: (cve != null && cve.isNotEmpty)
                ? '$cve — $title'
                : title,
            severity: row['severity']?.toString(),
            officialUrl: row['official_url']?.toString(),
          ),
        );
      }
    }

    // Règle « empreintes » : fichiers modifiés = à examiner (ni sûr, ni
    // vulnérable) ; on n'y met pas ceux déjà reconnus au même endroit.
    final recognized = {for (final g in groups) g.first.rootOriginal};
    for (final item in modified) {
      if (recognized.contains(item.rootOriginal)) continue;

      findings.add(
        ScanFinding(
          status: 'unidentified',
          targetPath: item.rootOriginal,
          summary:
              'À examiner : la structure de ${item.signature.softwareName} '
              '${item.signature.version} est présente, mais le fichier '
              '« ${item.file} » a une empreinte différente (modifié ou autre '
              'version).\n'
              'Cette différence n’est pas, à elle seule, une vulnérabilité '
              'ni un logiciel malveillant.\n$baseNote',
          softwareName: item.signature.softwareName,
        ),
      );
    }

    int rank(ScanFinding f) => f.status == 'vulnerable'
        ? (_severityRank[f.severity] ?? 4)
        : f.status == 'probable'
            ? 5 + (_severityRank[f.severity] ?? 4)
            : 20;
    findings.sort((a, b) => rank(a).compareTo(rank(b)));

    if (findings.isEmpty) {
      findings.add(
        ScanFinding(
          status: 'unidentified',
          targetPath: '',
          summary:
              'Indéterminé : aucun logiciel connu n’a été reconnu dans ce '
              'dossier.\nCela ne signifie pas qu’il est sûr : il n’existe '
              'simplement pas de signature correspondante.\n$baseNote',
        ),
      );
    }

    final incomplete = report.truncated || report.errors.isNotEmpty
        ? ' Analyse incomplète : '
            '${report.truncated ? 'limite de fichiers atteinte' : ''}'
            '${report.truncated && report.errors.isNotEmpty ? ', ' : ''}'
            '${report.errors.isNotEmpty ? '${report.errors.length} élément(s) inaccessible(s)' : ''}.'
        : '';

    return StructuralAssessment(
      status: confirmed > 0
          ? 'vulnerable'
          : probable > 0
              ? 'probable'
              : groups.isNotEmpty
                  ? 'identified'
                  : 'unidentified',
      message:
          'Analyse terminée : ${report.fileCount} fichiers examinés, '
          '${groups.length} logiciel(s) identifié(s), '
          '$confirmed vulnérabilité(s) confirmée(s), '
          '$probable probable(s). '
          'Contrôles exécutés : structure, version, empreintes SHA-256, '
          'failles connues, correctifs. $baseNote$incomplete',
      findings: findings,
    );
  }

  /// État de la base de signatures (date et fraîcheur).
  Future<String> _baseNote() async {
    final last = await _signatures.getLastSync();
    final version = await _signatures.getCatalogVersion();

    if (last == null) {
      return 'Base : catalogue intégré à l’application (pas encore '
          'synchronisé).';
    }

    final days = DateTime.now().difference(last).inDays;
    final date =
        '${last.day.toString().padLeft(2, '0')}/'
        '${last.month.toString().padLeft(2, '0')}/${last.year}';
    final stale = days > 30
        ? ' Base ancienne : synchronisez dans l’écran Mise à jour.'
        : '';
    return 'Base synchronisée le $date'
        '${version != null ? ' (version $version)' : ''}.$stale';
  }

  bool _isForThisPlatform(SoftwareSignature signature) {
    final platform = signature.platform.toLowerCase();
    return platform == 'all' ||
        platform == 'any' ||
        platform == '*' ||
        platform == Platform.operatingSystem;
  }

  /// Dossiers pouvant être la racine d'installation d'un logiciel : le
  /// dossier scanné et ses sous-dossiers jusqu'à
  /// [AppConstants.maxSignatureRootDepth]. Clé = minuscules, valeur = casse
  /// d'origine. La racine du scan est la chaîne vide.
  Map<String, String> _candidateRoots(FolderScanReport report) {
    final roots = <String, String>{'': ''};

    for (final entry in report.relativePaths) {
      if (!entry.startsWith('D:')) continue;

      final directory = entry.substring(2);
      final depth = '/'.allMatches(directory).length + 1;

      if (depth <= AppConstants.maxSignatureRootDepth) {
        roots[directory.toLowerCase()] = directory;
      }
    }

    return roots;
  }

  /// Retourne les éléments retrouvés, ou null si un élément obligatoire
  /// manque ou si rien ne correspond.
  List<_SignatureItem>? _structureMatches(
    List<_SignatureItem> items,
    String rootLower,
    Set<String> paths,
  ) {
    final prefix = rootLower.isEmpty ? '' : '$rootLower/';
    final matched = <_SignatureItem>[];

    for (final item in items) {
      final key = '${item.isDirectory ? 'd:' : 'f:'}$prefix${item.path}';

      if (paths.contains(key)) {
        matched.add(item);
      } else if (item.required) {
        return null;
      }
    }

    return matched.isEmpty ? null : matched;
  }

  /// Vérifie les SHA-256 exigés. Retourne le nombre d'empreintes vérifiées
  /// et, le cas échéant, le premier fichier dont l'empreinte diffère.
  Future<({int verified, String? mismatch})> _verifyHashes(
    List<_SignatureItem> matched,
    String rootLower,
    FolderScanReport report,
  ) async {
    final prefix = rootLower.isEmpty ? '' : '$rootLower/';
    int verified = 0;

    for (final item in matched) {
      if (item.isDirectory || item.sha256 == null) continue;

      final actual = await report.hashOf('$prefix${item.path}');

      if (actual == item.sha256) {
        verified++;
      } else if (item.required) {
        return (verified: verified, mismatch: item.path);
      }
    }

    return (verified: verified, mismatch: null);
  }

  /// Regroupe les correspondances d'un même logiciel au même endroit. Dans
  /// chaque groupe, la première est la plus précise (plus d'empreintes
  /// vérifiées, puis plus d'éléments, puis version la plus récente).
  List<List<_Match>> _groupBySoftware(List<_Match> candidates) {
    final groups = <String, List<_Match>>{};

    for (final match in candidates) {
      // Même produit = même CPE (éditeur:produit) si connu, sinon même
      // identifiant de logiciel.
      final software = Cpe.productKey(match.signature.cpe) ??
          (match.signature.packageId?.isNotEmpty == true
                  ? match.signature.packageId!
                  : match.signature.softwareName)
              .toLowerCase();

      groups.putIfAbsent('${match.rootLower}|$software', () => []).add(match);
    }

    int compare(_Match a, _Match b) {
      final byHash = b.hashesVerified.compareTo(a.hashesVerified);
      if (byHash != 0) return byHash;
      final byCount = b.matchedCount.compareTo(a.matchedCount);
      if (byCount != 0) return byCount;
      return VersionRules.compare(b.signature.version, a.signature.version);
    }

    return [
      for (final group in groups.values) group..sort(compare),
    ];
  }

  // -------------------------------------------------------------------
  // Version réelle du logiciel scanné
  // -------------------------------------------------------------------

  static const _versionFiles = [
    'version',
    'version.txt',
    '.version',
    'release',
    'release.txt',
    'version.json',
    'package.json',
    'product.json',
  ];

  static final _versionPattern = RegExp(r'\d+(?:\.\d+){1,3}');

  /// Cherche la version du logiciel installé à cet endroit :
  /// 1. dans un fichier de version (version, version.txt, package.json…) ;
  /// 2. sinon dans le nom du dossier (ex. « PixelView_4.1.0 »).
  /// Retourne null si rien n'est trouvé.
  Future<({String version, String origin})?> _detectVersion(
    FolderScanReport report,
    Map<String, String> fileIndex,
    _Match match,
  ) async {
    final prefix = match.rootLower.isEmpty ? '' : '${match.rootLower}/';

    for (final name in _versionFiles) {
      final original = fileIndex['$prefix$name'];
      if (original == null) continue;

      final found = await _readVersion(
        report.filePaths[original]!,
        isJson: name.endsWith('.json'),
      );
      if (found != null) {
        return (version: found, origin: 'lue dans le fichier « $name »');
      }
    }

    final folderName = match.rootOriginal.isEmpty
        ? p.basename(report.rootPath)
        : p.basename(match.rootOriginal);
    final fromName = _versionPattern.firstMatch(folderName)?.group(0);
    if (fromName != null) {
      return (
        version: fromName,
        origin: 'déduite du nom du dossier « $folderName »',
      );
    }

    // Programmes installés (Windows) : version déclarée par l'installateur
    // pour CE dossier précis. Simple indice : aucune ligne de résultat
    // supplémentaire n'est créée.
    final lookup = _installedVersion;
    if (lookup != null) {
      final absolute = match.rootOriginal.isEmpty
          ? report.rootPath
          : p.join(report.rootPath, match.rootOriginal);
      final declared = await lookup(absolute);
      if (declared != null) {
        return (
          version: declared,
          origin: 'déclarée par l’installateur (programmes installés)',
        );
      }
    }

    return null;
  }

  Future<String?> _readVersion(String path, {required bool isJson}) async {
    try {
      final file = File(path);
      final length = await file.length();
      // Un petit fichier texte = fichier de version. Un gros fichier risque
      // de contenir des nombres sans rapport.
      if (length == 0 || length > (isJson ? 65536 : 4096)) return null;

      final text = await file.readAsString(encoding: const Utf8Codec(allowMalformed: true));

      if (isJson) {
        final key = RegExp(r'"version"\s*:\s*"([^"]+)"').firstMatch(text);
        final value = key?.group(1);
        return value == null ? null : _versionPattern.firstMatch(value)?.group(0);
      }

      return _versionPattern.firstMatch(text)?.group(0);
    } catch (_) {
      return null;
    }
  }
}
