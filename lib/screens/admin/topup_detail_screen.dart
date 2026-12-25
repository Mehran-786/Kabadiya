import 'package:flutter/material.dart';
import '../../models/wallet.dart';
import '../../services/admin_service.dart';
import '../../services/supabase_service.dart';
import '../../utils/format.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/proof_viewer.dart';

// Admin: every detail of one top-up request, the screenshot, and Approve / Reject.
class TopupDetailScreen extends StatefulWidget {
  final TopupRequest request;
  const TopupDetailScreen({super.key, required this.request});

  @override
  State<TopupDetailScreen> createState() => _TopupDetailScreenState();
}

class _TopupDetailScreenState extends State<TopupDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String doneText) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showSnack(context, doneText);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e), error: true);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _approve() async {
    final r = widget.request;
    final ok = await confirmDialog(
      context,
      'Approve top-up',
      'Add ${money(r.amount)} to ${r.collector.name}\'s wallet? Check the screenshot and transaction ID first.',
      yes: 'Approve',
    );
    if (ok) await _run(() => AdminService.approveTopup(r.id), 'Approved. ${money(r.amount)} added to the wallet.');
  }

  Future<void> _reject() async {
    final reason = await askText(
      context,
      title: 'Reject top-up',
      label: 'Reason (the collector will see it)',
      yes: 'Reject',
      minLength: 3,
      tooShortMessage: 'Write a short reason',
    );
    if (reason != null) await _run(() => AdminService.rejectTopup(widget.request.id, reason), 'Request rejected.');
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    return Scaffold(
      appBar: AppBar(title: const Text('Top-up request')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: Text(money(r.amount), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900))),
              StatusChip(r.status),
            ],
          ),
          const SectionTitle('Collector'),
          InfoRow('Name', r.collector.name),
          InfoRow('Email', r.collector.email),
          InfoRow('Phone', r.collector.phone.isEmpty ? '-' : r.collector.phone),
          InfoRow('Account ID', r.collectorId),
          const SectionTitle('Payment'),
          InfoRow('Sender name', r.senderName),
          InfoRow('Transaction ID', r.transactionId),
          InfoRow('Submitted', formatDate(r.createdAt)),
          if (r.status != 'pending') InfoRow('Reviewed', formatDate(r.reviewedAt)),
          if (r.status == 'rejected') InfoRow('Reason', r.rejectReason),
          const SectionTitle('Payment screenshot'),
          ProofImage(r.screenshotPath),
          const SizedBox(height: 4),
          const Text('Tap the picture to open it full screen.', style: TextStyle(fontSize: 12)),
          if (r.status == 'pending') ...[
            const SizedBox(height: 20),
            BusyButton(text: 'Approve and add money', busy: _busy, icon: Icons.check, onPressed: _approve),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _busy ? null : _reject, icon: const Icon(Icons.close), label: const Text('Reject')),
          ],
        ],
      ),
    );
  }
}
