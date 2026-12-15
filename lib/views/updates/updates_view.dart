import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/date_formatter.dart';
import '../../viewmodels/updates_viewmodel.dart';
import '../../widgets/app_header.dart';

class UpdatesView extends StatelessWidget {
  const UpdatesView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UpdatesViewModel>();
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        const AppHeader(
            title: 'Mise à jour',
            subtitle:
                'Actualisation des signatures et accès aux mises à jour officielles'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Card(
              child: Padding(
            padding: const EdgeInsets.all(22),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Mise à jour des signatures',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                  'Les signatures stockées dans Supabase sont copiées dans la base SQLite locale. '
                  'Les analyses utilisent uniquement cette copie locale et fonctionnent donc hors ligne.'),
              const SizedBox(height: 14),
              Text('Signatures locales : ${vm.localSignatureCount}'),
              Text('Version du catalogue : '
                  '${vm.localCatalogVersion?.toString() ?? 'inconnue'}'),
              Text('Dernière synchronisation : '
                  '${vm.lastSync == null ? 'jamais' : formatDate(vm.lastSync!)}'),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: vm.isBusy ? null : () => vm.synchronize(),
                icon: vm.isBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync),
                label: const Text('Synchroniser les signatures'),
              ),
              const SizedBox(height: 14),
              Text(
                vm.message,
                style: TextStyle(
                  color: vm.lastSyncFailed ? Colors.red : Colors.green.shade800,
                ),
              ),
            ]),
          )),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(28, 20, 28, 8),
          child: Text('Mise à jour des logiciels',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 28),
          child: Text(
              'Lorsqu’une vulnérabilité confirmée est reliée à une URL HTTPS officielle, l’application pourra ouvrir cette page dans le navigateur. Le téléchargement et l’installation restent sous le contrôle de l’utilisateur.'),
        ),
      ]),
    );
  }
}
