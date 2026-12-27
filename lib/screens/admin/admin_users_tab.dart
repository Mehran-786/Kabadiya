import 'package:flutter/material.dart';
import '../../models/app_user.dart';
import '../../services/admin_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Admin: approve / reject users and add money to wallets. TabBar by status.
class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  late Future<List<AppUser>> _future;

  @override
  void initState() {
    super.initState();
    _future = AdminService.users();
  }

  void _reload() => setState(() => _future = AdminService.users());

  Future<void> _verify(AppUser u, String status) async {
    try {
      await AdminService.setVerification(u.id, status);
      if (mounted) showSnack(context, '${u.fullName} is now $status');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _topUp(AppUser u) async {
    final amount = await askAmount(context, title: 'Add money to wallet', label: 'Amount (Rs)');
    if (amount == null) return;
    try {
      await AdminService.topUp(u.id, amount);
      if (mounted) showSnack(context, 'Added ${money(amount)} to ${u.fullName}');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Widget _list(List<AppUser> all, String? status) {
    final list = status == null ? all : all.where((u) => u.verificationStatus == status).toList();
    if (list.isEmpty) return const EmptyView(icon: Icons.people_outline, text: 'No users here.');
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView.builder(
        padding: kbPagePadding(context, 12),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final u = list[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(u.fullName.isEmpty ? u.email : u.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                      StatusChip(u.verificationStatus),
                    ],
                  ),
                  Text('${roleNames[u.role]}  |  ${u.email}', style: TextStyle(color: AppColors.muted)),
                  if (u.phone.isNotEmpty) Text(u.phone),
                  if ((u.businessName ?? '').isNotEmpty) Text('Business: ${u.businessName} (${u.businessType ?? ''})'),
                  Text('Joined ${formatDate(u.createdAt)}', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (u.verificationStatus != 'approved')
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(minimumSize: const Size(0, 38)),
                          onPressed: () => _verify(u, 'approved'),
                          child: const Text('Approve'),
                        ),
                      if (u.verificationStatus != 'rejected' && !u.isAdmin)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38), foregroundColor: AppColors.red, side: BorderSide(color: AppColors.red)),
                          onPressed: () => _verify(u, 'rejected'),
                          child: const Text('Reject'),
                        ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                        onPressed: () => _topUp(u),
                        child: const Text('Add money'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const KbTabBar(isScrollable: true, tabs: [Tab(text: 'Pending'), Tab(text: 'Approved'), Tab(text: 'Rejected'), Tab(text: 'All')]),
          Expanded(
            child: FutureView<List<AppUser>>(
              future: _future,
              onRetry: _reload,
              builder: (context, all) => TabBarView(
                children: [_list(all, 'pending'), _list(all, 'approved'), _list(all, 'rejected'), _list(all, null)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
