import 'package:flutter/material.dart';

import '../widgets/sidebar.dart';
import 'dashboard/dashboard_view.dart';
import 'scan/scan_view.dart';
import 'results/results_view.dart';
import 'updates/updates_view.dart';
import 'generator/generator_view.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardView(),
      const ScanView(),
      const ResultsView(),
      const UpdatesView(),
      const GeneratorView(),
    ];

    return Scaffold(
      body: Row(
        children: [
          Sidebar(
            selectedIndex: selectedIndex,
            onSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(
            child: IndexedStack(
              index: selectedIndex,
              children: pages,
            ),
          ),
        ],
      ),
    );
  }
}
