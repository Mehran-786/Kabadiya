import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/kb_nav_bar.dart';
import '../../widgets/kb_ui.dart';
import '../common/wallet_screen.dart';
import 'browse_tab.dart';
import 'earnings_screen.dart';
import 'jobs_tab.dart';
import 'my_bids_tab.dart';
import 'topup_screen.dart';

// Home of a collector: floating bottom bar (4 tabs + "Top up" button) + Drawer for the other pages.
class CollectorHome extends StatefulWidget {
  final AppUser user;
  final VoidCallback onProfileChanged;
  const CollectorHome({super.key, required this.user, required this.onProfileChanged});

  @override
  State<CollectorHome> createState() => _CollectorHomeState();
}

class _CollectorHomeState extends State<CollectorHome> {
  int _index = 0;

  static const List<String> _titles = ['Browse scrap', 'My bids', 'My jobs', 'Wallet'];

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final pages = <Widget>[
      BrowseTab(approved: user.isApproved),
      const MyBidsTab(),
      const JobsTab(),
      const WalletScreen(isSeller: false),
    ];
    return Scaffold(
      extendBody: true, // the page scrolls behind the see-through bottom bar
      appBar: kbHomeBar(title: _titles[_index], greetName: _index == 0 ? user.fullName.split(' ').first : null),
      drawer: AppDrawer(
        user: user,
        extra: [DrawerEntry(Icons.star_outline, 'Pickups and ratings', () => const EarningsScreen())],
      ),
      body: Column(
        children: [
          if (!user.isApproved)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NoticeBanner(
                text: user.verificationStatus == 'rejected'
                    ? 'Your collector account was rejected by the admin.'
                    : 'Your account is waiting for admin approval.',
                color: user.verificationStatus == 'rejected' ? AppColors.red : AppColors.yellow700,
                background: user.verificationStatus == 'rejected' ? AppColors.red100 : AppColors.yellow100,
                action: 'Check again',
                onAction: widget.onProfileChanged,
              ),
            ),
          // the tab is rebuilt each time you open it, so it shows fresh data
          Expanded(child: pages[_index]),
        ],
      ),
      bottomNavigationBar: KbNavBar(
        index: _index,
        onTap: (i) => setState(() => _index = i),
        actionLabel: 'Top up',
        onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopupScreen())),
        items: const [
          KbNavItem(Icons.travel_explore_outlined, Icons.travel_explore_rounded, 'Browse'),
          KbNavItem(Icons.gavel_outlined, Icons.gavel_rounded, 'My bids'),
          KbNavItem(Icons.local_shipping_outlined, Icons.local_shipping_rounded, 'Jobs'),
          KbNavItem(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Wallet'),
        ],
      ),
    );
  }
}
