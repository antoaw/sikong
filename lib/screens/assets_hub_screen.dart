import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'inventory_screen.dart';
import 'seeds_screen.dart';

class AssetsHubScreen extends StatelessWidget {
  final AppState appState;
  final int initialTab;

  const AssetsHubScreen({
    super.key,
    required this.appState,
    this.initialTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Inventaris & Jenis Bibit'),
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.inventory_2_outlined),
                text: 'Inventaris Barang',
              ),
              Tab(
                icon: Icon(Icons.grass_outlined),
                text: 'Jenis Bibit',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            InventoryScreen(appState: appState),
            SeedsScreen(appState: appState),
          ],
        ),
      ),
    );
  }
}
