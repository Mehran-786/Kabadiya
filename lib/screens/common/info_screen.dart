import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kb_ui.dart';

// Change this to your own support address.
const String supportEmail = 'support@kabadiya.example';

// About / How it works / Contact (from the extra reference project "kabadiya").
class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  Widget _step(int number, String title, String text) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.green700,
          child: Text('$number', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kabadiya'),
          bottom: const KbTabBar(tabs: [Tab(text: 'About'), Tab(text: 'How it works'), Tab(text: 'Contact')]),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(child: Image.asset('assets/images/logo-mark.png', height: 90)),
                const SizedBox(height: 12),
                const Text('Kabadiya',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                const Text(
                  'Households and businesses list their scrap, verified collectors send sealed bids, '
                  'the seller picks the best one, the collector weighs at the door and the wallet pays the seller.',
                  style: TextStyle(fontSize: 16, height: 1.4),
                ),
                const SizedBox(height: 16),
                const Text('Why use it?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 6),
                const Text('- Fair prices: collectors compete with sealed bids.\n'
                    '- Safe: your exact address is shared only with the collector you choose.\n'
                    '- Clear: every step and every payment is recorded.\n'
                    '- Fewer disputes: an admin can resolve any problem.',
                    style: TextStyle(height: 1.5)),
              ],
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _step(1, 'List your scrap', 'Choose materials, estimate the weight, add photos and drop a map pin.'),
                _step(2, 'Receive sealed bids', 'Approved collectors send one rate per material. Only you see all bids.'),
                _step(3, 'Accept a bid', 'Pick the best offer. Chat opens and the collector gets your exact address.'),
                _step(4, 'Pickup', 'The collector is on the way, arrives and weighs your scrap.'),
                _step(5, 'Approve payment', 'Check the weights and approve. Money moves from the collector wallet to yours.'),
                _step(6, 'Rate the collector', 'Give 1 to 5 stars so other sellers know who is reliable.'),
              ],
            ),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: Icon(Icons.email_outlined, color: AppColors.green700),
                    title: Text('Email'),
                    subtitle: Text(supportEmail),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.support_agent, color: AppColors.green700),
                    title: Text('Problem with a pickup?'),
                    subtitle: Text('Open the listing and tap "Raise a dispute". An admin will review it.'),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: Icon(Icons.school_outlined, color: AppColors.green700),
                    title: Text('Made for'),
                    subtitle: Text('Mobile Application Development course project (Flutter + Supabase).'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
