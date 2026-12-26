import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/notification_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import '../admin/wallet_requests_screen.dart';
import 'listing_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<AppNotification>> _future;

  @override
  void initState() {
    super.initState();
    _future = NotificationService.mine();
  }

  void _reload() => setState(() => _future = NotificationService.mine());

  IconData _iconFor(String kind) {
    switch (kind) {
      case 'bid_received':
      case 'bid_accepted':
        return Icons.gavel;
      case 'payment':
      case 'topup':
      case 'topup_request':
        return Icons.account_balance_wallet_outlined;
      case 'dispute':
        return Icons.report_problem_outlined;
      case 'verification':
        return Icons.verified_user_outlined;
      case 'chat':
        return Icons.chat_bubble_outline;
    }
    return Icons.notifications_outlined;
  }

  // A new top-up request opens the admin's request list; other notifications open their listing.
  void _open(AppNotification n) {
    if (n.kind == 'topup_request') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletRequestsScreen()));
    } else if (n.listingId != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: n.listingId!)));
    }
  }

  Future<void> _markAll() async {
    try {
      await NotificationService.markAllRead();
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [IconButton(tooltip: 'Mark all as read', icon: const Icon(Icons.done_all), onPressed: _markAll)],
      ),
      body: FutureView<List<AppNotification>>(
        future: _future,
        onRetry: _reload,
        builder: (context, list) {
          if (list.isEmpty) return const EmptyView(icon: Icons.notifications_none, text: 'No notifications yet.');
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final n = list[i];
                return Dismissible(
                  key: ValueKey(n.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: AppColors.red,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) async {
                    list.removeAt(i);
                    try {
                      await NotificationService.delete(n.id);
                    } catch (e) {
                      if (context.mounted) showSnack(context, errorText(e), error: true);
                    }
                  },
                  child: Card(
                    color: n.isRead ? AppColors.surface : AppColors.green50,
                    child: ListTile(
                      leading: Icon(_iconFor(n.kind), color: AppColors.green700),
                      title: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w800)),
                      subtitle: Text('${n.body}${n.body.isEmpty ? '' : '\n'}${formatDate(n.createdAt)}'),
                      isThreeLine: n.body.isNotEmpty,
                      onTap: () => _open(n),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
