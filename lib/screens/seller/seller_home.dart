import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/kb_nav_bar.dart';
import '../../widgets/kb_ui.dart';
import '../common/wallet_screen.dart';
import 'history_tab.dart';
import 'my_listings_tab.dart';
import 'new_listing_screen.dart';
import 'schedules_screen.dart';
import 'seller_dashboard_tab.dart';

// Home of a household / business seller: floating bottom bar (4 tabs + "Sell" button) + Drawer.
class SellerHome extends StatefulWidget {
  final AppUser user;
  final VoidCallback onProfileChanged;
  const SellerHome({super.key, required this.user, required this.onProfileChanged});

  @override
  State<SellerHome> createState() => _SellerHomeState();
}

class _SellerHomeState extends State<SellerHome> {
  // Page numbers: 0 home, 1 my listings, 2 new listing ("Sell" button), 3 wallet, 4 history.
  int _index = 0;
  // Changing this key rebuilds the "My listings" tab so it loads fresh data.
  int _listingsVersion = 0;

  static const List<String> _titles = ['Home', 'My listings', 'New listing', 'Wallet', 'Sales history'];
  static const List<int> _tabPages = [0, 1, 3, 4]; // which page each bar tab opens

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final pages = <Widget>[
      SellerDashboardTab(user: user, goToTab: _goTo, onCheckApproval: widget.onProfileChanged),
      MyListingsTab(key: ValueKey('listings$_listingsVersion')),
      NewListingScreen(
        approved: user.isApproved,
        onCreated: () => setState(() {
          _listingsVersion++;
          _index = 1;
        }),
      ),
      const WalletScreen(isSeller: true),
      const HistoryTab(),
    ];
    return Scaffold(
      extendBody: true, // the page scrolls behind the see-through bottom bar
      appBar: kbHomeBar(title: _titles[_index], greetName: _index == 0 ? user.fullName.split(' ').first : null),
      drawer: AppDrawer(
        user: user,
        extra: [
          if (user.role == 'business') DrawerEntry(Icons.event_repeat, 'Weekly pickups', () => const SchedulesScreen()),
        ],
      ),
      // The New listing form stays alive (Offstage) so typed text is not lost;
      // the other tabs are rebuilt each time you open them, so they show fresh data.
      body: Stack(
        children: [
          Offstage(offstage: _index != 2, child: pages[2]),
          if (_index != 2) pages[_index],
        ],
      ),
      bottomNavigationBar: KbNavBar(
        index: _tabPages.indexOf(_index),
        onTap: (i) => _goTo(_tabPages[i]),
        actionLabel: 'Sell',
        actionSelected: _index == 2,
        onAction: () => _goTo(2),
        items: const [
          KbNavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
          KbNavItem(Icons.view_agenda_outlined, Icons.view_agenda_rounded, 'My Ads'),
          KbNavItem(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Wallet'),
          KbNavItem(Icons.history_rounded, Icons.manage_history_rounded, 'History'),
        ],
      ),
    );
  }
}
