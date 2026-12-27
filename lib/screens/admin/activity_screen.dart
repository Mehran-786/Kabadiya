import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/admin_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/state_views.dart';

// Admin: the latest actions written to the activity_log table by the database functions.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late Future<List<ActivityEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = AdminService.activity();
  }

  void _reload() => setState(() => _future = AdminService.activity());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Activity log')),
      body: FutureView<List<ActivityEntry>>(
        future: _future,
        onRetry: _reload,
        builder: (context, list) {
          if (list.isEmpty) return const EmptyView(icon: Icons.monitor_heart_outlined, text: 'No activity recorded yet.');
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final e = list[i];
                return Card(
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.bolt, color: AppColors.accent),
                    title: Text(e.action, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${roleNames[e.role] ?? e.role}  |  ${formatDate(e.createdAt)}'),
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
