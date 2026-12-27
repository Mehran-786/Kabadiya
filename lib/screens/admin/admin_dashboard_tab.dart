import 'package:flutter/material.dart';
import '../../services/admin_service.dart';
import '../../services/listing_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import 'wallet_requests_screen.dart';

// Admin hub: the main numbers and shortcuts to the other tabs.
class AdminDashboardTab extends StatefulWidget {
  final void Function(int tab) goToTab;
  const AdminDashboardTab({super.key, required this.goToTab});

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    await ListingService.expireOld();
    final stats = await AdminService.stats();
    stats['pending_wallet'] = await AdminService.pendingWalletRequests();
    return stats;
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureView<Map<String, dynamic>>(
      future: _future,
      onRetry: _reload,
      builder: (context, s) {
        final roles = Map<String, dynamic>.from(s['users_by_role'] as Map);
        final statuses = Map<String, dynamic>.from(s['listings_by_status'] as Map);
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: kbPagePadding(context),
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: HeroCard(
                        title: 'Approve users',
                        tag: '${s['pending_verifications']} waiting',
                        icon: Icons.verified_user_outlined,
                        style: 'dark',
                        onTap: () => widget.goToTab(1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: HeroCard(
                        title: 'Open disputes',
                        tag: '${s['open_disputes']} open',
                        icon: Icons.report_problem_outlined,
                        onTap: () => widget.goToTab(3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              ActionTile(
                title: 'Top-ups and withdrawals',
                tags: ['${s['pending_wallet']} pending', 'Wallet'],
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletRequestsScreen()));
                  _reload();
                },
              ),
              const SectionHeader('Platform today'),
              StatGrid(
                children: [
                  StatCard(label: 'Completed sales', value: '${s['completed_count']}', icon: Icons.check_circle_outline, dark: true),
                  StatCard(label: 'Sales value', value: money(s['completed_value'] as num), icon: Icons.payments_outlined),
                  StatCard(
                      label: 'Waiting for approval',
                      value: '${s['pending_verifications']}',
                      icon: Icons.verified_user_outlined,
                      color: AppColors.accent600),
                  StatCard(label: 'Open disputes', value: '${s['open_disputes']}', icon: Icons.report_problem_outlined, color: AppColors.red),
                  StatCard(
                      label: 'Wallet requests',
                      value: '${s['pending_wallet']}',
                      icon: Icons.account_balance_wallet_outlined,
                      color: AppColors.accent600),
                ],
              ),
              const SectionTitle('Users'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      for (final role in ['household', 'business', 'collector', 'admin'])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [Text(roleNames[role]!), Text('${roles[role] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w800))],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SectionTitle('Listings by status'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: statuses.isEmpty
                      ? const Text('No listings yet.')
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in statuses.entries)
                              PillTag('${statusName(e.key)}: ${e.value}'),
                          ],
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
