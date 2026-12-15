import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/scan_viewmodel.dart';
import '../../widgets/app_header.dart';
import '../../widgets/folder_card.dart';

class ScanView extends StatelessWidget {
  const ScanView({super.key});

  Future<void> _pickFolder(BuildContext context) async {
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Sélectionner le dossier à enregistrer',
    );
    if (path != null && context.mounted) {
      await context.read<ScanViewModel>().registerFolder(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScanViewModel>();
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        const AppHeader(
            title: 'Analyse des dossiers',
            subtitle: 'Enregistrez un dossier avant de lancer son analyse'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Card(
              child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('1. Sélectionner et enregistrer un dossier',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              const Text(
                  'Le chemin est conservé localement dans SQLite. Les fichiers restent sur votre ordinateur.'),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: vm.isBusy ? null : () => _pickFolder(context),
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Choisir et enregistrer un dossier'),
              ),
            ]),
          )),
        ),
        if (vm.message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
            child: Text(vm.message!,
                style: const TextStyle(color: Colors.blueGrey)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 22, 28, 10),
          child: Row(children: [
            const Expanded(
                child: Text('2. Dossiers enregistrés',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            Text('${vm.folders.length} dossier(s)'),
          ]),
        ),
        if (vm.folders.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Text('Aucun dossier enregistré pour le moment.'),
          )
        else
          ...vm.folders.map((folder) => Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 5),
                child: FolderCard(
                  folder: folder,
                  busy: vm.isBusy,
                  onScan: () => vm.scanFolder(folder),
                  onDelete: () {
                    if (folder.id != null) {
                      context.read<ScanViewModel>().removeFolder(folder.id!);
                    }
                  },
                ),
              )),
        const Padding(
          padding: EdgeInsets.fromLTRB(28, 18, 28, 28),
          child: Text(
              'Le scan inventorie les chemins et types de fichiers. La détection de vulnérabilité nécessite ensuite des signatures fiables comprenant versions et empreintes.',
              style: TextStyle(color: Colors.black54)),
        ),
      ]),
    );
  }
}
