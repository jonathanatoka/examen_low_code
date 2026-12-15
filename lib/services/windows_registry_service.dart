import 'dart:io';

/// Lit la version déclarée par l'installateur d'un logiciel (Windows).
///
/// Interroge les clés « Uninstall » du registre et retient la ligne dont
/// `InstallLocation` est exactement le dossier demandé. Sans correspondance,
/// ou hors Windows, retourne null : le moteur utilise alors ses autres
/// indices. Ne crée jamais de résultat par lui-même.
class WindowsRegistryService {
  static const _roots = [
    r'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    r'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    r'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
  ];

  /// Entrées lues une seule fois par instance (le registre ne change pas
  /// pendant un scan).
  List<({String location, String version})>? _entries;

  Future<String?> versionForInstallPath(String installPath) async {
    if (!Platform.isWindows) return null;

    _entries ??= await _loadEntries();
    final wanted = _normalize(installPath);

    for (final entry in _entries!) {
      if (entry.location == wanted) return entry.version;
    }
    return null;
  }

  String _normalize(String path) {
    var value = path.trim().replaceAll('/', r'\').toLowerCase();
    while (value.endsWith(r'\')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  Future<List<({String location, String version})>> _loadEntries() async {
    final entries = <({String location, String version})>[];

    for (final root in _roots) {
      try {
        final result = await Process.run(
          'reg',
          ['query', root, '/s', '/v', 'InstallLocation'],
        ).timeout(const Duration(seconds: 20));
        if (result.exitCode != 0) continue;

        final versions = await Process.run(
          'reg',
          ['query', root, '/s', '/v', 'DisplayVersion'],
        ).timeout(const Duration(seconds: 20));

        final versionByKey = _parse(versions.stdout.toString(), 'DisplayVersion');
        final locationByKey =
            _parse(result.stdout.toString(), 'InstallLocation');

        locationByKey.forEach((key, location) {
          final version = versionByKey[key];
          if (version != null && location.trim().isNotEmpty) {
            entries.add((location: _normalize(location), version: version));
          }
        });
      } catch (_) {
        // Clé absente ou accès refusé : on passe à la suivante.
      }
    }

    return entries;
  }

  /// Sortie de `reg query ... /s /v Nom` : une ligne de clé (HKEY_...) puis
  /// « Nom  REG_SZ  valeur ».
  Map<String, String> _parse(String output, String name) {
    final values = <String, String>{};
    String? key;

    for (final raw in output.split(RegExp(r'\r?\n'))) {
      final line = raw.trimRight();
      if (line.startsWith('HKEY_') || line.startsWith('HKLM') ||
          line.startsWith('HKCU')) {
        key = line.trim();
        continue;
      }

      final match =
          RegExp('^\\s+$name\\s+REG_\\w+\\s+(.*)\$').firstMatch(line);
      if (key != null && match != null) values[key] = match.group(1)!.trim();
    }
    return values;
  }
}
