import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';

/// Bottom navigation bar persisten untuk empat halaman utama PIUTANG:
/// Dashboard (0), Pelanggan (1), Utang (2), dan Profil (3).
class PiutangBottomNav extends StatelessWidget {
  const PiutangBottomNav({
    super.key,
    required this.currentIndex,
    this.onCurrentTabTap,
    this.onNavigateToRoute,
  });

  final int currentIndex;
  final VoidCallback? onCurrentTabTap;
  final void Function(String route)? onNavigateToRoute;

  static const List<String> _routes = <String>[
    Routes.home,
    Routes.customers,
    Routes.debts,
    Routes.profile,
  ];

  void _onDestinationSelected(BuildContext context, int index) {
    if (index == currentIndex) {
      onCurrentTabTap?.call();
      return;
    }

    final targetRoute = _routes[index];
    if (onNavigateToRoute != null) {
      onNavigateToRoute!(targetRoute);
      return;
    }

    if (index == 0) {
      if (Navigator.of(context).canPop()) {
        Get.back();
      } else {
        Get.offAllNamed(Routes.home);
      }
      return;
    }

    if (currentIndex == 0) {
      Get.toNamed(targetRoute);
    } else {
      Get.offNamed(targetRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: (index) => _onDestinationSelected(context, index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Dashboard',
        ),
        NavigationDestination(
          icon: Icon(Icons.people_outline),
          selectedIcon: Icon(Icons.people),
          label: 'Pelanggan',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'Utang',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Profil',
        ),
      ],
    );
  }
}
