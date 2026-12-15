import 'package:flutter/material.dart';
import '../models/scan_folder.dart';

class FolderCard extends StatelessWidget {
  const FolderCard(
      {super.key,
      required this.folder,
      required this.onScan,
      required this.onDelete,
      this.busy = false});
  final ScanFolder folder;
  final VoidCallback onScan;
  final VoidCallback onDelete;
  final bool busy;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.folder_outlined,
              color: Color(0xFF2563EB), size: 30),
          title:
              Text(folder.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle:
              Text(folder.path, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Wrap(spacing: 4, children: [
            IconButton(
                tooltip: 'Scanner',
                onPressed: busy ? null : onScan,
                icon: const Icon(Icons.play_circle_outline)),
            IconButton(
                tooltip: 'Retirer de la liste',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline)),
          ]),
        ),
      );
}
