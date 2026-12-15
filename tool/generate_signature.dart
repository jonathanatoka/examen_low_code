// Générateur de signatures VulnScan (version ligne de commande).
//
// La même fonction existe dans l'application : onglet « Générateur ».
// Les deux utilisent lib/services/signature_generator_service.dart.
//
// Parcourt le dossier d'installation d'un logiciel de référence et produit
// le script SQL à exécuter dans Supabase (SQL Editor) : une signature
// (`software_signatures`), ses fichiers/dossiers (`signature_items`) et,
// si vous le demandez, la faille associée (`vulnerabilities`).
//
// Utilisation dans PowerShell (depuis la racine du projet ; le caractère `
// en fin de ligne continue la commande), signature seule :
//
//   dart run tool/generate_signature.dart `
//     --path "C:\mes_tests\MonLogiciel_1.0" `
//     --name "Mon Logiciel" --version 1.0 --vendor "Moi" `
//     --package-id mon-logiciel --out mon_logiciel.sql
//
// Avec une faille qui touche cette version (ajoutez ces options) :
//
//     --cve TEST-2026-0100 --vuln-title "Ma faille de test" `
//     --severity critical --affected "<2.0" --fixed 2.0 `
//     --url https://exemple.org/mise-a-jour
//
// Options :
//   --path        dossier d'installation de référence (obligatoire)
//   --name        nom du logiciel (obligatoire)
//   --version     version installée dans ce dossier (obligatoire)
//   --vendor      éditeur
//   --package-id  identifiant commun à toutes les versions d'un logiciel
//                 (défaut : déduit du nom)
//   --platform    windows | linux | all (défaut : système actuel)
//   --hash        ajoute le SHA-256 des fichiers
//   --max-items   nombre maximal d'éléments (défaut 60)
//   --out         fichier SQL de sortie (défaut : affichage à l'écran)
//   Faille (facultatif, --cve et --vuln-title vont ensemble) :
//   --cve         identifiant de la faille (ex. CVE-2024-1234)
//   --vuln-title  titre de la faille
//   --severity    critical | high | medium | low | unknown (défaut high)
//   --from / --to          plage VULNÉRABLE (ex. --from 1.1.1 --to 2.59).
//                          « to » est inclusif à sa précision : 2.59 = 2.59.x.
//                          Défaut : de 0 jusqu'à --version.
//   --safe-from / --safe-to  plage NON vulnérable (ex. --safe-from 3 --safe-to 4)
//   --affected             règle libre : "<2.0"  ">=1.0 <1.5"  "*"
//   --fixed                première version corrigée (défaut : --safe-from)
//   --url         page officielle (https) pour la mise à jour

import 'dart:io';

import 'package:vulnscan_desktop/services/signature_generator_service.dart';

Future<void> main(List<String> arguments) async {
  final options = _parseArguments(arguments);

  if (options == null) {
    stderr.writeln('Arguments invalides. Voir l’en-tête du fichier '
        'tool/generate_signature.dart pour l’aide.');
    exitCode = 64;
    return;
  }

  final draft = SignatureDraft(
    name: options['name']!,
    version: options['version']!,
    vendor: options['vendor'],
    packageId: options['package-id'],
    platform: options['platform'] ?? (Platform.isWindows ? 'windows' : 'linux'),
    withHash: options.containsKey('hash'),
    maxItems: int.tryParse(options['max-items'] ?? '') ?? 60,
    cve: options['cve'],
    vulnTitle: options['vuln-title'],
    severity: (options['severity'] ?? 'high').toLowerCase(),
    affected: options['affected'],
    affectedFrom: options['from'],
    affectedTo: options['to'],
    safeFrom: options['safe-from'],
    safeTo: options['safe-to'],
    fixed: options['fixed'],
    url: options['url'],
  );

  try {
    final result = await SignatureGeneratorService().generate(
      options['path']!,
      draft,
    );

    if (result.truncated) {
      stderr.writeln('${result.totalFound} éléments trouvés : seuls les '
          '${result.itemCount} plus proches de la racine sont conservés '
          '(--max-items).');
    }

    final out = options['out'];
    if (out == null) {
      stdout.write(result.sql);
    } else {
      await File(out).writeAsString(result.sql);
      stdout.writeln('${result.itemCount} éléments écrits dans $out');
    }
  } on StateError catch (error) {
    stderr.writeln(error.message);
    exitCode = 65;
  }
}

/// Lecture minimale de `--cle valeur` et `--drapeau`.
Map<String, String>? _parseArguments(List<String> arguments) {
  const flags = {'hash'};
  const valued = {
    'path', 'name', 'version', 'vendor', 'package-id', 'platform',
    'max-items', 'out', 'cve', 'vuln-title', 'severity', 'affected',
    'from', 'to', 'safe-from', 'safe-to', 'fixed', 'url',
  };

  final result = <String, String>{};

  for (int i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (!argument.startsWith('--')) return null;

    final key = argument.substring(2);

    if (flags.contains(key)) {
      result[key] = 'true';
    } else if (valued.contains(key) && i + 1 < arguments.length) {
      result[key] = arguments[++i];
    } else {
      return null;
    }
  }

  const required = ['path', 'name', 'version'];
  if (required.any((key) => !result.containsKey(key))) return null;

  return result;
}
