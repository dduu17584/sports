import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../state/app_providers.dart';
import '../widgets/bet_slip_sheet.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  int get _index {
    if (location.startsWith('/orders')) return 1;
    if (location.startsWith('/records')) return 2;
    if (location.startsWith('/mall')) return 3;
    if (location.startsWith('/profile')) return 4;
    return 0;
  }

  void _navigate(BuildContext context, int index) {
    final path = switch (index) {
      1 => '/orders',
      2 => '/records',
      3 => '/mall',
      4 => '/profile',
      _ => '/sport',
    };
    context.go(path);
  }

  void _openSlip(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          const FractionallySizedBox(heightFactor: 0.92, child: BetSlipSheet()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final slip = ref.watch(betSlipControllerProvider);
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => _navigate(context, index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.sports_soccer_outlined),
            selectedIcon: const Icon(Icons.sports_soccer),
            label: strings.sports,
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: strings.orders,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: const Icon(Icons.history),
            label: strings.betRecords,
          ),
          NavigationDestination(
            icon: const Icon(Icons.card_giftcard_outlined),
            selectedIcon: const Icon(Icons.card_giftcard),
            label: strings.mall,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: strings.profile,
          ),
        ],
      ),
      floatingActionButton:
          slip.selections.isEmpty ||
              location.startsWith('/orders') ||
              location.startsWith('/records')
          ? null
          : Badge(
              isLabelVisible: slip.selections.isNotEmpty,
              label: Text('${slip.selections.length}'),
              child: FloatingActionButton.extended(
                heroTag: 'bet-slip',
                onPressed: () => _openSlip(context),
                backgroundColor: slip.hasLimitIssues
                    ? AppTheme.warning
                    : AppTheme.brand,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.receipt_long),
                label: Text(strings.betSlip),
              ),
            ),
    );
  }
}
