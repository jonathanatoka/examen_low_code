import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/env_loader.dart';
import 'data/datasources/local_database.dart';
import 'data/datasources/supabase_datasource.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/folder_repository.dart';
import 'data/repositories/scan_repository.dart';
import 'data/repositories/signature_repository.dart';
import 'data/repositories/vulnerability_repository.dart';

import 'services/folder_scanner_service.dart';
import 'services/signature_matcher_service.dart';
import 'services/seed_catalog_service.dart';
import 'services/signature_generator_service.dart';
import 'services/signature_publisher_service.dart';
import 'services/signature_sync_service.dart';
import 'services/software_update_service.dart';
import 'services/windows_registry_service.dart';

import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/dashboard_viewmodel.dart';
import 'viewmodels/generator_viewmodel.dart';
import 'viewmodels/scan_viewmodel.dart';
import 'viewmodels/results_viewmodel.dart';
import 'viewmodels/updates_viewmodel.dart';

import 'views/auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await loadEnvironment();

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final database = LocalDatabase();
  await database.initialize();

  final supabase = SupabaseDataSource();
  await supabase.initializeIfConfigured();

  final folderRepository = FolderRepository(database);
  final scanRepository = ScanRepository(database);
  final signatureRepository = SignatureRepository(database);
  final vulnerabilityRepository = VulnerabilityRepository(database);

  // Catalogue de départ intégré : disponible dès le premier lancement.
  await SeedCatalogService(signatureRepository).seedIfEmpty();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => DashboardViewModel(
            folderRepository,
            scanRepository,
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => ResultsViewModel(
            scanRepository,
            SoftwareUpdateService(),
            onChanged: () => context.read<DashboardViewModel>().refresh(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => ScanViewModel(
            folderRepository,
            scanRepository,
            FolderScannerService(),
            SignatureMatcherService(
              signatureRepository,
              vulnerabilityRepository,
              installedVersion: WindowsRegistryService().versionForInstallPath,
            ),
            onFoldersChanged: () {
              return context.read<DashboardViewModel>().refresh();
            },
            onResultsChanged: () {
              return context.read<ResultsViewModel>().load();
            },
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => UpdatesViewModel(
            SignatureSyncService(
              supabase,
              signatureRepository,
            ),
            signatureRepository,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => GeneratorViewModel(
            SignatureGeneratorService(),
            signatureRepository,
            SignaturePublisherService(supabase),
            SignatureSyncService(supabase, signatureRepository),
          ),
        ),
        if (supabase.client != null)
          ChangeNotifierProvider(
            create: (_) => AuthViewModel(
              AuthRepository(supabase.client!),
            ),
          ),
      ],
      child: VulnScanApp(
        supabaseConfigured: supabase.client != null,
      ),
    ),
  );
}

class VulnScanApp extends StatelessWidget {
  const VulnScanApp({
    super.key,
    required this.supabaseConfigured,
  });

  final bool supabaseConfigured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VulnScan Desktop',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: supabaseConfigured
          ? const AuthGate()
          : const SupabaseConfigurationView(),
    );
  }
}

class SupabaseConfigurationView extends StatelessWidget {
  const SupabaseConfigurationView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: Text(
            'Supabase n’est pas configuré.\n\n'
            'Copiez le fichier .env.example en .env (à la racine du projet),\n'
            'renseignez SUPABASE_URL et SUPABASE_ANON_KEY,\n'
            'puis relancez l’application.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18),
          ),
        ),
      ),
    );
  }
}
