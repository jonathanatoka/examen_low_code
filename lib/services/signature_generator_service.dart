import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../core/utils/cpe.dart';
import '../core/utils/version_rules.dart';

// Service PUR Dart (aucun import Flutter) : utilisé par l'écran « Générateur »
// de l'application ET par le programme en ligne de commande
// `tool/generate_signature.dart`.

/// Ce que l'utilisateur saisit pour décrire le logiciel de référence.
class SignatureDraft {
  const SignatureDraft({
    required this.name,
    required this.version,
    this.vendor,
    this.packageId,
    this.cpe,
    this.platform = 'windows',
    this.withHash = false,
    this.maxItems = 60,
    this.cve,
    this.vulnTitle,
    this.severity = 'high',
    this.affected,
    this.affectedFrom,
    this.affectedTo,
    this.safeFrom,
    this.safeTo,
    this.fixed,
    this.url,
  });

  final String name;
  final String version;
  final String? vendor;

  /// Identifiant commun à toutes les versions d'un logiciel.
  final String? packageId;

  /// Identifiant normalisé du produit (CPE 2.3) ; fabriqué si vide.
  final String? cpe;
  final String platform;
  final bool withHash;
  final int maxItems;

  // Faille associée (facultatif : `cve` et `vulnTitle` vont ensemble).
  final String? cve;
  final String? vulnTitle;
  final String severity;
  final String? affected;

  /// Plage de versions dangereuses, bornes incluses : de [affectedFrom]
  /// à [affectedTo]. Vide = « depuis toujours » / « la version du modèle ».
  final String? affectedFrom;
  final String? affectedTo;

  /// Plage de versions NON vulnérables (facultative), de [safeFrom] à
  /// [safeTo] (vide = sans limite haute).
  final String? safeFrom;
  final String? safeTo;
  final String? fixed;
  final String? url;

  bool get hasVulnerability =>
      (cve ?? '').trim().isNotEmpty && (vulnTitle ?? '').trim().isNotEmpty;

  /// Règles enregistrées pour la faille :
  /// - plage vulnérable `A..B` (A vide = « 0 », B vide = version du modèle) ;
  ///   « B » est inclusive à sa précision : `2.59` contient 2.59.x ;
  /// - plage non vulnérable facultative `safe:A..B`.
  /// Une règle libre (`affected`, ex. `<2.0`) remplace la plage vulnérable.
  List<String> get affectedRules {
    final free = (affected ?? '').trim();
    final from = (affectedFrom ?? '').trim();
    final to = (affectedTo ?? '').trim().isEmpty
        ? version.trim()
        : affectedTo!.trim();

    final rules = <String>[
      free.isNotEmpty ? free : '${from.isEmpty ? '0' : from}..$to',
    ];

    final sFrom = (safeFrom ?? '').trim();
    if (sFrom.isNotEmpty) {
      rules.add('safe:$sFrom..${(safeTo ?? '').trim()}');
    }
    return rules;
  }

  /// Première règle (plage vulnérable).
  String get affectedRule => affectedRules.first;

  /// Version corrigée : saisie, sinon début de la plage non vulnérable.
  String get fixedVersion {
    final given = (fixed ?? '').trim();
    return given.isNotEmpty ? given : (safeFrom ?? '').trim();
  }

  /// CPE enregistré : celui saisi, sinon `cpe:2.3:a:éditeur:produit`.
  String get resolvedCpe {
    final given = (cpe ?? '').trim();
    if (given.isNotEmpty) return given;
    return Cpe.build(vendor: vendor, product: resolvedPackageId);
  }

  String get resolvedPackageId {
    final given = packageId?.trim() ?? '';
    if (given.isNotEmpty) return given;
    return name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }
}

/// Un fichier ou dossier de la signature.
class GeneratedItem {
  const GeneratedItem(this.path, this.isDirectory, this.sha256);

  final String path;
  final bool isDirectory;
  final String? sha256;
}

class GeneratedSignature {
  const GeneratedSignature({
    required this.sql,
    required this.items,
    required this.totalFound,
    this.partial = false,
  });

  final String sql;
  final List<GeneratedItem> items;

  /// Éléments inclus dans la signature.
  int get itemCount => items.length;

  /// Éléments trouvés dans le dossier (avant la limite `maxItems`).
  final int totalFound;

  /// Vrai si le parcours s'est arrêté avant la fin du dossier (très gros
  /// dossier) : seuls les éléments proches de la racine sont connus.
  final bool partial;

  bool get truncated => partial || totalFound > itemCount;
}

class _Item {
  _Item(this.path, this.isDirectory, this.absolutePath);

  final String path;
  final bool isDirectory;
  final String absolutePath;
  String? sha256;

  int get depth => '/'.allMatches(path).length;
}

class SignatureGeneratorService {
  static const severities = ['critical', 'high', 'medium', 'low', 'unknown'];
  static const platforms = ['windows', 'linux', 'all'];

  // Dossiers et fichiers de données variables, sans rapport avec la
  // structure d'installation.
  static const _ignoredDirectories = {'logs', 'log', 'cache', 'temp', 'tmp', '.git'};
  static const _ignoredExtensions = {'.log', '.tmp', '.bak'};

  /// Message d'erreur en français, ou null si la saisie est correcte.
  String? validate(SignatureDraft draft) {
    if (draft.name.trim().isEmpty) return 'Le nom du logiciel est obligatoire.';
    if (draft.version.trim().isEmpty) return 'La version est obligatoire.';
    if (draft.resolvedPackageId.isEmpty) {
      return 'Identifiant du logiciel invalide.';
    }
    if (!platforms.contains(draft.platform)) {
      return 'Plateforme : ${platforms.join(', ')}.';
    }
    if (!severities.contains(draft.severity)) {
      return 'Gravité : ${severities.join(', ')}.';
    }

    final hasCve = (draft.cve ?? '').trim().isNotEmpty;
    final hasTitle = (draft.vulnTitle ?? '').trim().isNotEmpty;
    if (hasCve != hasTitle) {
      return 'Pour ajouter une faille, renseignez à la fois '
          'l’identifiant (CVE) et le titre.';
    }

    final versionFormat = RegExp(r'^\d+(\.\d+)*$');
    for (final entry in {
      'vulnérable : de': draft.affectedFrom,
      'vulnérable : jusqu’à': draft.affectedTo,
      'non vulnérable : de': draft.safeFrom,
      'non vulnérable : jusqu’à': draft.safeTo,
    }.entries) {
      final value = (entry.value ?? '').trim();
      if (value.isNotEmpty && !versionFormat.hasMatch(value)) {
        return 'Version « $value » invalide (${entry.key}). '
            'Exemples : 1.1.1 ou 2.59.';
      }
    }

    if ((draft.affected ?? '').trim().isEmpty) {
      final from = (draft.affectedFrom ?? '').trim();
      final to = (draft.affectedTo ?? '').trim().isEmpty
          ? draft.version.trim()
          : draft.affectedTo!.trim();
      if (from.isNotEmpty && VersionRules.compare(from, to) > 0) {
        return 'Plage vulnérable : le départ ($from) doit être inférieur à '
            'l’arrivée ($to).';
      }

      final sFrom = (draft.safeFrom ?? '').trim();
      final sTo = (draft.safeTo ?? '').trim();
      if (sFrom.isNotEmpty) {
        if (VersionRules.atMostPrefix(sFrom, to)) {
          return 'La plage non vulnérable ($sFrom…) doit commencer après la '
              'plage vulnérable (jusqu’à $to).';
        }
        if (sTo.isNotEmpty && VersionRules.compare(sFrom, sTo) > 0) {
          return 'Plage non vulnérable : le départ ($sFrom) doit être '
              'inférieur à l’arrivée ($sTo).';
        }
      } else if (sTo.isNotEmpty) {
        return 'Indiquez aussi le début de la plage non vulnérable.';
      }
    }

    final cpeText = (draft.cpe ?? '').trim();
    if (cpeText.isNotEmpty && Cpe.productKey(cpeText) == null) {
      return 'CPE invalide. Exemple : cpe:2.3:a:acme:editor';
    }

    final url = (draft.url ?? '').trim();
    if (url.isNotEmpty && !url.startsWith('https://')) {
      return 'L’adresse de la page officielle doit commencer par https://';
    }

    if (draft.maxItems < 1) return 'Le nombre maximal d’éléments doit être ≥ 1.';
    return null;
  }

  /// Parcourt [folderPath] et construit le script SQL de la signature.
  /// Lance une [StateError] si la saisie est invalide ou le dossier vide.
  Future<GeneratedSignature> generate(
    String folderPath,
    SignatureDraft draft,
  ) async {
    final error = validate(draft);
    if (error != null) throw StateError(error);

    final root = Directory(folderPath);
    if (!await root.exists()) {
      throw StateError('Le dossier "$folderPath" n’existe pas.');
    }

    final items = <_Item>[];

    // Parcours en largeur, niveau par niveau : les éléments proches de la
    // racine sont ceux qu'on garde, donc on s'arrête dès qu'on en a assez.
    // Un sous-dossier inaccessible (accès refusé) est simplement ignoré.
    var level = <Directory>[root];
    var partial = false;

    while (level.isNotEmpty) {
      final next = <Directory>[];

      for (final directory in level) {
        try {
          await for (final entity in directory.list(followLinks: false)) {
            final relative =
                p.relative(entity.path, from: folderPath).replaceAll('\\', '/');
            final parts = relative.split('/');

            if (parts.any(
              (part) => _ignoredDirectories.contains(part.toLowerCase()),
            )) {
              continue;
            }

            if (entity is Directory) {
              items.add(_Item(relative, true, entity.path));
              next.add(entity);
            } else if (entity is File) {
              if (_ignoredExtensions.contains(
                p.extension(relative).toLowerCase(),
              )) {
                continue;
              }
              items.add(_Item(relative, false, entity.path));
            }
          }
        } on FileSystemException {
          // Accès refusé ou dossier disparu : on passe au suivant.
          continue;
        }
      }

      level = next;

      if (items.length >= draft.maxItems && next.isNotEmpty) {
        partial = true;
        break;
      }
    }

    if (items.isEmpty) {
      throw StateError('Le dossier est vide : aucune signature à générer.');
    }

    // Éléments proches de la racine d'abord, puis ordre alphabétique.
    items.sort((a, b) {
      final byDepth = a.depth.compareTo(b.depth);
      return byDepth != 0 ? byDepth : a.path.compareTo(b.path);
    });

    final totalFound = items.length;
    if (items.length > draft.maxItems) {
      items.removeRange(draft.maxItems, items.length);
    }

    // Empreintes calculées seulement pour les éléments conservés.
    if (draft.withHash) {
      for (final item in items.where((i) => !i.isDirectory)) {
        item.sha256 =
            (await sha256.bind(File(item.absolutePath).openRead()).first)
                .toString();
      }
    }

    return GeneratedSignature(
      sql: _buildSql(draft, items),
      items: [
        for (final item in items)
          GeneratedItem(item.path, item.isDirectory, item.sha256),
      ],
      totalFound: totalFound,
      partial: partial,
    );
  }

  String _buildSql(SignatureDraft d, List<_Item> items) {
    final packageId = d.resolvedPackageId;
    final version = d.version.trim();
    final slug = '$packageId-$version';
    final vendor = (d.vendor ?? '').trim();

    final b = StringBuffer()
      ..writeln('-- Signature générée par VulnScan (générateur de signatures)')
      ..writeln('-- Logiciel : ${d.name.trim()} $version (${items.length} éléments)')
      ..writeln('ALTER TABLE public.software_signatures')
      ..writeln("  ADD COLUMN IF NOT EXISTS platform TEXT NOT NULL DEFAULT 'windows',")
      ..writeln('  ADD COLUMN IF NOT EXISTS version TEXT,')
      ..writeln('  ADD COLUMN IF NOT EXISTS package_id TEXT,')
      ..writeln('  ADD COLUMN IF NOT EXISTS cpe TEXT;')
      ..writeln('ALTER TABLE public.vulnerabilities')
      ..writeln('  ADD COLUMN IF NOT EXISTS affected_cpe TEXT;')
      ..writeln()
      ..writeln(r'DO $$')
      ..writeln('DECLARE')
      ..writeln('  sid UUID;')
      ..writeln('  vid UUID;')
      ..writeln('BEGIN')
      ..writeln('  SELECT id INTO sid FROM public.software_signatures')
      ..writeln('  WHERE slug = ${_q(slug)};')
      ..writeln()
      ..writeln('  IF sid IS NULL THEN')
      ..writeln('    INSERT INTO public.software_signatures')
      ..writeln('      (slug, software_name, vendor, latest_version, version,')
      ..writeln('       package_id, platform, cpe)')
      ..writeln('    VALUES')
      ..writeln('      (${_q(slug)}, ${_q(d.name.trim())}, '
          '${_q(vendor.isEmpty ? null : vendor)}, ${_q(version)},')
      ..writeln('       ${_q(version)}, ${_q(packageId)}, ${_q(d.platform)}, '
          '${_q(d.resolvedCpe)})')
      ..writeln('    RETURNING id INTO sid;')
      ..writeln()
      ..writeln('    INSERT INTO public.signature_items')
      ..writeln('      (signature_id, relative_path, item_type, is_required, sha256)')
      ..writeln('    VALUES');

    final rows = items.map((item) {
      final type = item.isDirectory ? 'directory' : 'file';
      return "      (sid, ${_q(item.path)}, '$type', TRUE, ${_q(item.sha256)})";
    });

    b
      ..writeln('${rows.join(',\n')};')
      ..writeln('  END IF;');

    final cve = (d.cve ?? '').trim();
    final title = (d.vulnTitle ?? '').trim();

    if (cve.isNotEmpty && title.isNotEmpty) {
      final rule = jsonEncode(d.affectedRules);
      final fixed = d.fixedVersion;
      final url = (d.url ?? '').trim();

      b
        ..writeln()
        ..writeln('  -- Faille associée')
        ..writeln('  SELECT id INTO vid FROM public.vulnerabilities')
        ..writeln('  WHERE cve_id = ${_q(cve)};')
        ..writeln()
        ..writeln('  IF vid IS NULL THEN')
        ..writeln('    INSERT INTO public.vulnerabilities')
        ..writeln('      (cve_id, title, description, severity,')
        ..writeln('       affected_version_rules, fixed_version, official_url, source,')
        ..writeln('       affected_cpe)')
        ..writeln('    VALUES')
        ..writeln('      (${_q(cve)}, ${_q(title)}, ${_q(title)},')
        ..writeln('       ${_q(d.severity)}, ${_q(rule)}::jsonb, '
            '${_q(fixed.isEmpty ? null : fixed)},')
        ..writeln("       ${_q(url.isEmpty ? null : url)}, 'generateur',")
        ..writeln('       ${_q(d.resolvedCpe)})')
        ..writeln('    RETURNING id INTO vid;')
        ..writeln('  END IF;')
        ..writeln()
        ..writeln('  INSERT INTO public.signature_vulnerabilities')
        ..writeln('    (signature_id, vulnerability_id)')
        ..writeln('  SELECT sid, vid')
        ..writeln('  WHERE NOT EXISTS (')
        ..writeln('    SELECT 1 FROM public.signature_vulnerabilities l')
        ..writeln('    WHERE l.signature_id = sid AND l.vulnerability_id = vid')
        ..writeln('  );');
    }

    b.writeln(r'END $$;');
    return b.toString();
  }

  /// Littéral SQL : apostrophes doublées, null -> NULL.
  String _q(String? value) {
    if (value == null) return 'NULL';
    return "'${value.replaceAll("'", "''")}'";
  }
}
