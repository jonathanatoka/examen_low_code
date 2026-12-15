class AppConstants {
  static const appName = 'VulnScan Desktop';
  static const databaseName = 'vulnscan.db';
  static const databaseVersion = 4;
  static const maxFilesPerScan = 200000;

  // Profondeur maximale (en sous-dossiers) à laquelle un dossier peut être
  // considéré comme la racine d'installation d'un logiciel.
  // 0 = seulement le dossier choisi, 3 = jusqu'à "Éditeur/Logiciel/Version".
  static const maxSignatureRootDepth = 3;
}
