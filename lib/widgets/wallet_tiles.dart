import 'package:flutter/material.dart';
import '../models/wallet.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'kb_widgets.dart';

// One row of the transaction history (amount, reference, date).
class LedgerTile extends StatelessWidget {
  final LedgerEntry entry;
  const LedgerTile(this.entry, {super.key});

  @override
  Widget build(BuildContext context) {
    final plus = entry.amount >= 0;
    final lines = [
      if (entry.note.isNotEmpty) entry.note,
      if (entry.reference.isNotEmpty) 'Ref ${entry.reference}',
      formatDate(entry.createdAt),
    ];
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: plus ? AppColors.green100 : AppColors.red100,
          child: Icon(plus ? Icons.arrow_downward : Icons.arrow_upward, color: plus ? AppColors.green700 : AppColors.red),
        ),
        title: Text(entry.kindText, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(lines.join('\n')),
        isThreeLine: lines.length > 2,
        trailing: Text(
          '${plus ? '+' : ''}${money(entry.amount)}',
          style: TextStyle(fontWeight: FontWeight.w800, color: plus ? AppColors.green700 : AppColors.red),
        ),
      ),
    );
  }
}

// One top-up request: amount, status, who sent it. The admin version also shows the collector.
class TopupTile extends StatelessWidget {
  final TopupRequest request;
  final bool showCollector;
  final VoidCallback? onTap;
  const TopupTile(this.request, {super.key, this.showCollector = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Row(
          children: [
            Expanded(child: Text(money(r.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            StatusChip(r.status),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text([
            if (showCollector) 'Collector: ${r.collector.name}',
            'Sender: ${r.senderName}',
            'Txn ID: ${r.transactionId}',
            formatDate(r.createdAt),
            if (r.status == 'rejected' && r.rejectReason.isNotEmpty) 'Reason: ${r.rejectReason}',
          ].join('\n')),
        ),
        isThreeLine: true,
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      ),
    );
  }
}

// One withdrawal with its payout account. The admin gets buttons through [actions].
class WithdrawalTile extends StatelessWidget {
  final Withdrawal withdrawal;
  final bool showUser;
  final List<Widget> actions;
  const WithdrawalTile(this.withdrawal, {super.key, this.showUser = false, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final w = withdrawal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(money(w.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
                StatusChip(w.status),
              ],
            ),
            const SizedBox(height: 6),
            if (showUser) Text('${w.user.name}  |  ${w.user.email}', style: TextStyle(color: AppColors.muted)),
            Text('${w.methodName}: ${w.accountLine}'),
            Text('Account holder: ${w.accountTitle}'),
            Text(formatDate(w.createdAt), style: TextStyle(color: AppColors.muted, fontSize: 12)),
            if (w.status == 'paid' && w.adminReference.isNotEmpty) Text('Transfer ref: ${w.adminReference}'),
            if (w.status == 'rejected' && w.rejectReason.isNotEmpty)
              Text('Rejected: ${w.rejectReason} (money returned to wallet)', style: TextStyle(color: AppColors.red)),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
