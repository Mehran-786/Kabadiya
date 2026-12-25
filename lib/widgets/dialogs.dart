import 'package:flutter/material.dart';
import '../models/listing.dart';
import '../services/wallet_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/validators.dart';

// Small AlertDialogs that ask for one thing and return it (or null if cancelled).

// Collector enters the real weight of every material.
Future<Map<String, double>?> askWeights(BuildContext context, List<ListingItem> items) async {
  // The pickup is paid from the collector's wallet, so show the balance (the dialog still works if this fails).
  double? balance;
  try {
    balance = await WalletService.balance();
  } catch (_) {}
  if (!context.mounted) return null;
  final controllers = {for (final i in items) i.material: TextEditingController()};
  final formKey = GlobalKey<FormState>();
  return showDialog<Map<String, double>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Enter real weights'),
      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (balance != null)
                Text('Your wallet balance: ${money(balance)}\nThe total is paid from it when the seller approves.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextFormField(
                    controller: controllers[i.material],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: '${itemTitle(i.material, i.label)} (kg)',
                      helperText: 'Seller estimate: ${kg(i.estMinKg)} - ${kg(i.estMaxKg)}',
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n < 0) return 'Enter a valid weight';
                      if (n > 100000) return 'Weight is too large';
                      return null;
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(ctx, {for (final e in controllers.entries) e.key: double.parse(e.value.text.trim())});
          },
          child: const Text('Submit'),
        ),
      ],
    ),
  );
}

// Stars (1 to 5) and an optional comment.
Future<Map<String, dynamic>?> askRating(BuildContext context) {
  int stars = 5;
  final commentController = TextEditingController();
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateDialog) => AlertDialog(
        title: const Text('Rate the collector'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                return IconButton(
                  onPressed: () => setStateDialog(() => stars = i + 1),
                  icon: Icon(i < stars ? Icons.star : Icons.star_border, color: AppColors.accent, size: 34),
                );
              }),
            ),
            TextField(
              controller: commentController,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Comment (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, {'stars': stars, 'comment': commentController.text.trim()}),
            child: const Text('Send'),
          ),
        ],
      ),
    ),
  );
}

// Asks for a piece of text (a reason, a transfer reference ...). Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String yes = 'OK',
  int minLength = 1,
  String? tooShortMessage,
  int maxLines = 3,
  int maxLength = 500,
}) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(labelText: label),
          validator: (v) => Validators.minLength(v, minLength, tooShortMessage ?? 'This is required'),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(ctx, controller.text.trim());
          },
          child: Text(yes),
        ),
      ],
    ),
  );
}

// Text of a dispute (at least 10 characters).
Future<String?> askDisputeReason(BuildContext context) => askText(
      context,
      title: 'Raise a dispute',
      label: 'What went wrong?',
      yes: 'Send to admin',
      minLength: 10,
      tooShortMessage: 'Describe the problem in at least 10 characters',
      maxLines: 4,
      maxLength: 1000,
    );

// A number (for withdraw, top-up, rate ...). min/max are checked.
Future<double?> askAmount(BuildContext context, {required String title, required String label, double min = 1, double max = 10000000}) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            final n = double.tryParse((v ?? '').trim());
            if (n == null) return 'Enter a number';
            if (n < min) return 'Must be at least $min';
            if (n > max) return 'Too large';
            return null;
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (formKey.currentState!.validate()) Navigator.pop(ctx, double.parse(controller.text.trim()));
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
