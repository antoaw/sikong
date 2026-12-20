import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'dashboard_screen.dart';
import 'help_center_screen.dart';
import 'kebun_hub_screen.dart';
import 'lainnya_screen.dart';
import 'login_screen.dart';
import 'scan_camera_screen.dart';
import 'uang_hub_screen.dart';

/// Navigasi utama UbiTrack (Fase 9):
/// Menu bawah 5 tombol: Beranda | Kebun | SCAN (tengah menonjol) | Uang | Lainnya.
class HomeShell extends StatefulWidget {
  final AppState appState;

  const HomeShell({super.key, required this.appState});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // 0: Beranda, 1: Kebun, 2: Uang, 3: Lainnya (SCAN membuka layar penuh)
  int _tabIndex = 0;
  int _kebunSubTab = 0;
  int _uangSubTab = 0;

  void _selectTab(int index, {int subTab = 0}) {
    setState(() {
      _tabIndex = index.clamp(0, 3);
      if (_tabIndex == 1) _kebunSubTab = subTab;
      if (_tabIndex == 2) _uangSubTab = subTab;
    });
  }

  /// Pemetaan kompatibel untuk tombol cepat dari Beranda:
  /// 0 -> Beranda, 1 -> Kebun (Jadwal), 2 -> Uang (Transaksi), 3 -> Uang (Panen), 4 -> Lainnya
  void _handleLegacyOrQuickTab(int code) {
    switch (code) {
      case 0:
        _selectTab(0);
        break;
      case 1:
        _selectTab(1, subTab: 0);
        break;
      case 2:
        _selectTab(2, subTab: 0);
        break;
      case 3:
        _selectTab(2, subTab: 1);
        break;
      case 4:
        _selectTab(3);
        break;
      default:
        _selectTab(0);
    }
  }

  void _openScanCamera() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ScanCameraScreen(appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        if (widget.appState.isLoading) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Memuat data kebun UbiTrack...',
                    style: TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          );
        }

        if (!widget.appState.isAuthenticated) {
          return LoginScreen(appState: widget.appState);
        }

        if (!widget.appState.hasSeenTour) {
          return OnboardingTourScreen(
            onFinish: () => widget.appState.markTourSeen(),
          );
        }

        final pages = [
          DashboardScreen(
            appState: widget.appState,
            onNavigateTab: _handleLegacyOrQuickTab,
            onOpenScan: _openScanCamera,
          ),
          KebunHubScreen(
            appState: widget.appState,
            initialTabIndex: _kebunSubTab,
          ),
          UangHubScreen(
            appState: widget.appState,
            initialTabIndex: _uangSubTab,
          ),
          LainnyaScreen(appState: widget.appState),
        ];

        return PopScope(
          canPop: _tabIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _tabIndex != 0) {
              setState(() => _tabIndex = 0);
            }
          },
          child: Scaffold(
            body: IndexedStack(
              index: _tabIndex,
              children: pages,
            ),
            bottomNavigationBar: _SiKongBottomBar(
              selectedIndex: _tabIndex,
              onSelectTab: (idx) => _selectTab(idx),
              onTapScan: _openScanCamera,
            ),
          ),
        );
      },
    );
  }
}

class _SiKongBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onTapScan;

  const _SiKongBottomBar({
    required this.selectedIndex,
    required this.onSelectTab,
    required this.onTapScan,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Colors.green.shade800;

    return Material(
      elevation: 10,
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Colors.grey.shade200),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavButton(
                  icon: selectedIndex == 0 ? Icons.home : Icons.home_outlined,
                  label: 'Beranda',
                  selected: selectedIndex == 0,
                  activeColor: primary,
                  onTap: () => onSelectTab(0),
                ),
              ),
              Expanded(
                child: _NavButton(
                  icon: selectedIndex == 1 ? Icons.grass : Icons.grass_outlined,
                  label: 'Kebun',
                  selected: selectedIndex == 1,
                  activeColor: primary,
                  onTap: () => onSelectTab(1),
                ),
              ),
              // Tombol tengah SCAN yang lebih besar dan menonjol (min 56dp)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  onTap: onTapScan,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 74,
                      minHeight: 62,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          color: Colors.white,
                          size: 28,
                        ),
                        SizedBox(height: 2),
                        Text(
                          'SCAN',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _NavButton(
                  icon: selectedIndex == 2
                      ? Icons.account_balance_wallet
                      : Icons.account_balance_wallet_outlined,
                  label: 'Uang',
                  selected: selectedIndex == 2,
                  activeColor: primary,
                  onTap: () => onSelectTab(2),
                ),
              ),
              Expanded(
                child: _NavButton(
                  icon: selectedIndex == 3
                      ? Icons.menu_open
                      : Icons.menu,
                  label: 'Lainnya',
                  selected: selectedIndex == 3,
                  activeColor: primary,
                  onTap: () => onSelectTab(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : Colors.grey.shade700;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 56),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
