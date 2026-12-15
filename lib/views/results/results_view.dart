import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_formatter.dart';
import '../../models/scan_result.dart';
import '../../viewmodels/results_viewmodel.dart';
import '../../widgets/app_header.dart';

class ResultsView extends StatelessWidget {
  const ResultsView({super.key});

  Color _severityColor(String? severity) {
    switch (severity) {
      case 'critical':
        return Colors.red.shade900;
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.amber.shade700;
      default:
        return Colors.red;
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String text) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    return answer ?? false;
  }

  Widget _resultCard(BuildContext context, ScanResult result) {
    final vulnerable =
        result.status == 'vulnerable' || result.status == 'probable';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              leading: Icon(
                vulnerable ? Icons.warning_amber : Icons.info_outline,
                color: vulnerable
                    ? _severityColor(result.severity)
                    : Colors.blue,
              ),
              title: Text(
                result.status == 'vulnerable'
                    ? 'Vulnérabilité confirmée'
                    : result.status == 'probable'
                    ? 'Vulnérabilité probable'
                    : result.status == 'identified'
                    ? 'Aucune vulnérabilité détectée'
                    : 'Indéterminé / à examiner',
              ),
              subtitle: Text(
                '${result.summary}\n'
                '${result.targetPath}\n'
                '${formatDate(result.createdAt)}',
              ),
              isThreeLine: true,
            ),
            if (result.softwareName != null)
              Text('Logiciel : ${result.softwareName}'),
            if (result.detectedVersion != null)
              Text('Version : ${result.detectedVersion}'),
            if (result.vulnerabilityTitle != null)
              Text('Vulnérabilité : ${result.vulnerabilityTitle}'),
            if (result.severity != null) Text('Gravité : ${result.severity}'),
            if (result.officialUrl != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context
                      .read<ResultsViewModel>()
                      .openOfficialPage(result.officialUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Consulter la page officielle'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _groupCard(BuildContext context, ScanGroup group) {
    final vm = context.read<ResultsViewModel>();
    final date = group.startedAt == null ? '' : formatDate(group.startedAt);

    return Card(
      child: ExpansionTile(
        // Les très longues analyses restent repliées pour ne pas noyer l'écran.
        initiallyExpanded: group.results.length <= 20,
        leading: Icon(
          group.vulnerableCount > 0
              ? Icons.warning_amber
              : Icons.folder_outlined,
          color: group.vulnerableCount > 0 ? Colors.red : Colors.blueGrey,
        ),
        title: Text(
          group.folderName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '$date · ${group.filesScanned} fichiers · '
          '${group.results.length} résultat(s)'
          '${group.vulnerableCount > 0 ? ' · ${group.vulnerableCount} vulnérable(s)' : ''}\n'
          '${group.folderPath}',
        ),
        trailing: IconButton(
          tooltip: 'Supprimer cette analyse',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final ok = await _confirm(
              context,
              'Supprimer cette analyse ?',
              'Les ${group.results.length} résultat(s) de l’analyse de '
                  '« ${group.folderName} » seront supprimés. '
                  'Le dossier reste enregistré.',
            );

            if (ok) await vm.deleteScan(group.scanId);
          },
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: group.results.map((r) => _resultCard(context, r)).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ResultsViewModel>();
    final groups = vm.groups;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const AppHeader(
            title: 'Résultats',
            subtitle:
                'Historique des analyses et constats enregistrés localement',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  label: Text('Tous (${vm.totalResults})'),
                  selected: vm.statusFilter == null,
                  onSelected: (_) => vm.setStatusFilter(null),
                ),
                ChoiceChip(
                  label: Text('Vulnérables (${vm.vulnerableCount})'),
                  selected: vm.statusFilter == 'vulnerable',
                  onSelected: (_) => vm.setStatusFilter('vulnerable'),
                ),
                ChoiceChip(
                  label: Text('Identifiés (${vm.identifiedCount})'),
                  selected: vm.statusFilter == 'identified',
                  onSelected: (_) => vm.setStatusFilter('identified'),
                ),
                ChoiceChip(
                  label: Text('Non identifiés (${vm.unidentifiedCount})'),
                  selected: vm.statusFilter == 'unidentified',
                  onSelected: (_) => vm.setStatusFilter('unidentified'),
                ),
                const SizedBox(width: 12),
                FilterChip(
                  label: const Text('Dernier scan de chaque dossier'),
                  selected: vm.latestOnly,
                  onSelected: (value) => vm.setLatestOnly(value),
                ),
                if (vm.results.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await _confirm(
                        context,
                        'Supprimer tout l’historique ?',
                        'Toutes les analyses et tous les résultats seront '
                            'supprimés. Vos dossiers enregistrés et les '
                            'signatures sont conservés.',
                      );

                      if (ok) await vm.deleteAll();
                    },
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Tout supprimer'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: groups.isEmpty
                ? const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Aucun résultat pour le moment. '
                        'Enregistrez un dossier puis lancez une analyse.',
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (final group in groups) _groupCard(context, group),
                    ],
                  ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}
