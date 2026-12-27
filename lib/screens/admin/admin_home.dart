import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/kb_nav_bar.dart';
import '../../widgets/kb_ui.dart';
import 'admin_dashboard_tab.dart';
import 'admin_disputes_tab.dart';
import 'admin_listings_screen.dart';
import 'admin_rates_tab.dart';
import 'admin_users_tab.dart';
import 'analytics_tab.dart';
import 'activity_screen.dart';
import 'transactions_screen.dart';
import 'wallet_requests_screen.dart';

// Admin home: floating bottom bar (4 tabs + "Stats" button for analytics) + Drawer (listings, payments, activity log).
class AdminHome extends StatefulWidget {
  final AppUser user;
  const AdminHome({super.key, required this.user});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _index = 0;

  static const List<String> _titles = ['Admin hub', 'Users', 'Rates', 'Disputes', 'Analytics'];

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      AdminDashboardTab(goToTab: _goTo),
      const AdminUsersTab(),
      const AdminRatesTab(),
      const AdminDisputesTab(),
      const AnalyticsTab(),
    ];
    return Scaffold(
      extendBody: true, // the page scrolls behind the see-through bottom bar
      appBar: kbHomeBar(title: _titles[_index], greetName: _index == 0 ? widget.user.fullName.split(' ').first : null),
      drawer: AppDrawer(
        user: widget.user,
        extra: [
          DrawerEntry(Icons.list_alt, 'All listings', () => const AdminListingsScreen()),
          DrawerEntry(Icons.account_balance_wallet_outlined, 'Wallet requests', () => const WalletRequestsScreen()),
          DrawerEntry(Icons.receipt_long, 'Payments', () => const TransactionsScreen()),
          DrawerEntry(Icons.monitor_heart_outlined, 'Activity log', () => const ActivityScreen()),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: KbNavBar(
        index: _index == 4 ? -1 : _index,
        onTap: _goTo,
        actionLabel: 'Stats',
        actionSelected: _index == 4,
        onAction: () => _goTo(4),
        items: const [
          KbNavItem(Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Hub'),
          KbNavItem(Icons.people_outline_rounded, Icons.people_rounded, 'Users'),
          KbNavItem(Icons.price_change_outlined, Icons.price_change_rounded, 'Rates'),
          KbNavItem(Icons.report_problem_outlined, Icons.report_problem_rounded, 'Disputes'),
        ],
      ),
    );
  }
}
