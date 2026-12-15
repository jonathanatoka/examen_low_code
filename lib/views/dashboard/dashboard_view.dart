import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_card.dart';

class DashboardView extends StatelessWidget {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        const AppHeader(
            title: 'Tableau de bord',
            subtitle: 'Vue générale de la sécurité de vos dossiers analysés'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Wrap(spacing: 14, runSpacing: 14, children: [
            SizedBox(
                width: 220,
                child: StatusCard(
                    title: 'Dossiers enregistrés',
                    value: '${vm.folderCount}',
                    icon: Icons.folder_outlined)),
            SizedBox(
                width: 220,
                child: StatusCard(
                    title: 'Analyses réalisées',
                    value: '${vm.scanCount}',
                    icon: Icons.search)),
            SizedBox(
                width: 220,
                child: StatusCard(
                    title: 'Vulnérabilités détectées',
                    value: '${vm.vulnerableCount}',
                    icon: Icons.warning_amber_outlined)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(28),
          child: Card(
              child: Padding(
            padding: const EdgeInsets.all(24),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Commencer une analyse',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                  'Enregistrez d’abord un dossier dans l’écran Analyse. Vous pourrez ensuite lancer son scan.'),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => DefaultTabController.maybeOf(context),
                icon: const Icon(Icons.folder_open),
                label: const Text(
                    'Pour choisir un dossier, ouvrir Analyse dans le menu'),
              ),
              const SizedBox(height: 8),
              const Text(
                  'Les dossiers non reconnus ne sont pas considérés comme sûrs.',
                  style: TextStyle(color: Colors.black54)),
            ]),
          )),
        ),
      ]),
    );
  }
}
