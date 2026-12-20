import 'package:flutter/material.dart';
import '../services/excel_template_service.dart';
import '../state/app_state.dart';
import '../widgets/excel_quick_action_button.dart';
import '../widgets/help_action_button.dart';
import 'beds_screen.dart';
import 'calculator_screen.dart';
import 'plots_screen.dart';
import 'schedule_screen.dart';

/// Hub menu Kebun (Fase 9): tab atas berisi Jadwal, Bedengan, Petak, dan Hitung Kebutuhan.
class KebunHubScreen extends StatefulWidget {
  final AppState appState;
  final int initialTabIndex;

  const KebunHubScreen({
    super.key,
    required this.appState,
    this.initialTabIndex = 0,
  });

  @override
  State<KebunHubScreen> createState() => _KebunHubScreenState();
}

class _KebunHubScreenState extends State<KebunHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const _helpKeys = ['jadwal', 'bedengan', 'petak', 'kalkulator'];
  static const _excelTypes = [
    ImportDataType.jadwal,
    ImportDataType.bedengan,
    ImportDataType.petak,
    ImportDataType.kalkulator,
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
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
        title: const Text('Kebun Saya'),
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
            Tab(icon: Icon(Icons.event_note_outlined), text: 'Jadwal'),
            Tab(icon: Icon(Icons.grid_view_outlined), text: 'Bedengan'),
            Tab(icon: Icon(Icons.landscape_outlined), text: 'Petak'),
            Tab(icon: Icon(Icons.calculate_outlined), text: 'Hitung Kebutuhan'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          ScheduleScreen(appState: widget.appState, embedded: true),
          BedsScreen(appState: widget.appState, embedded: true),
          PlotsScreen(appState: widget.appState, embedded: true),
          CalculatorScreen(appState: widget.appState, embedded: true),
        ],
      ),
    );
  }
}
