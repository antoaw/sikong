import 'package:flutter/material.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/help_action_button.dart';
import 'business_screen.dart';
import 'finance_screen.dart';
import 'inventory_screen.dart';
import 'panen_screen.dart';
import 'seeds_screen.dart';

/// Hub menu Uang (Fase 9): tab atas berisi Transaksi, Panen, Inventaris, Bibit,
/// serta Simulasi Olahan dan Harga.
class UangHubScreen extends StatefulWidget {
  final AppState appState;
  final int initialTabIndex;

  const UangHubScreen({
    super.key,
    required this.appState,
    this.initialTabIndex = 0,
  });

  @override
  State<UangHubScreen> createState() => _UangHubScreenState();
}

class _UangHubScreenState extends State<UangHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const _helpKeys = [
    'transaksi',
    'panen',
    'inventaris',
    'bibit',
    'simulasi',
  ];
  static const _excelTypes = [
    ImportDataType.transaksi,
    ImportDataType.panen,
    ImportDataType.inventaris,
    ImportDataType.bibit,
    ImportDataType.simulasiOlahan,
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 4),
    );
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant UangHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      _tabCtrl.animateTo(widget.initialTabIndex.clamp(0, 4));
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Uang & Aset Kebun'),
        actions: [
          ExcelQuickActionButton(
            appState: widget.appState,
            type: _excelTypes[_tabCtrl.index],
          ),
          HelpActionButton(screenKey: _helpKeys[_tabCtrl.index]),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(
              icon: Icon(Icons.account_balance_wallet_outlined),
              text: 'Transaksi',
            ),
            Tab(icon: Icon(Icons.agriculture_outlined), text: 'Panen'),
            Tab(icon: Icon(Icons.handyman_outlined), text: 'Inventaris'),
            Tab(icon: Icon(Icons.grass_outlined), text: 'Bibit'),
            Tab(
              icon: Icon(Icons.analytics_outlined),
              text: 'Simulasi & Harga',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          FinanceScreen(appState: widget.appState, embedded: true),
          PanenScreen(appState: widget.appState, embedded: true),
          InventoryScreen(appState: widget.appState),
          SeedsScreen(appState: widget.appState),
          BusinessScreen(appState: widget.appState, embedded: true),
        ],
      ),
    );
  }
}
