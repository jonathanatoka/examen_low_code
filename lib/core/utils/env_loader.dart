import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Charge `.env` depuis le disque, s'il existe. Il n'est PAS embarqué dans
/// l'application : sans lui, l'application démarre quand même (catalogue
/// intégré, sans Supabase).
///
/// Emplacements essayés : dossier courant (`flutter run`), puis dossier de
/// l'exécutable (application compilée).
Future<void> loadEnvironment() async {
  final candidates = <String>[
    '.env',
    '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}.env',
  ];

  for (final path in candidates) {
    final file = File(path);
    try {
      if (await file.exists()) {
        dotenv.loadFromString(envString: await file.readAsString());
        return;
      }
    } catch (_) {
      // Fichier illisible : on essaie le suivant.
    }
  }

  dotenv.loadFromString(envString: '');
}
