import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/auth_viewmodel.dart';

class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    const items = [
      (Icons.dashboard_outlined, 'Accueil'),
      (Icons.folder_open_outlined, 'Analyse'),
      (Icons.fact_check_outlined, 'Résultats'),
      (Icons.cloud_sync_outlined, 'Mise à jour'),
      (Icons.auto_fix_high_outlined, 'Créer signature'),
    ];

    return Container(
      width: 220,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(
        vertical: 24,
        horizontal: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  color: Color(0xFF2563EB),
                  size: 30,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'VulnScan',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 19,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                selected: selectedIndex == i,
                selectedTileColor: const Color(0xFFEAF1FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                leading: Icon(items[i].$1),
                title: Text(items[i].$2),
                onTap: () => onSelected(i),
              ),
            ),
          const Spacer(),
          const Divider(),
          ListTile(
            leading: const Icon(
              Icons.account_circle,
              color: Color(0xFF2563EB),
            ),
            title: const Text(
              'Mon compte',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              auth.currentUser?.email ?? '',
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.logout,
              color: Colors.red,
            ),
            title: const Text('Se déconnecter'),
            onTap: auth.isLoading
                ? null
                : () async {
                    await auth.signOut();

                    if (!context.mounted) return;

                    if (auth.errorMessage != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(auth.errorMessage!),
                        ),
                      );
                    }
                  },
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Analyse locale • Signatures centralisées',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
