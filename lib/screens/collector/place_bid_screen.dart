import 'package:flutter/material.dart';
import '../../models/bid.dart';
import '../../models/listing.dart';
import '../../models/misc_models.dart';
import '../../services/bid_service.dart';
import '../../services/rate_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/validators.dart';
import '../../widgets/kb_widgets.dart';

// Collector sends a sealed bid: one rate per kg for every material.
class PlaceBidScreen extends StatefulWidget {
  final Listing listing;
  final Bid? existing;
  const PlaceBidScreen({super.key, required this.listing, this.existing});

  @override
  State<PlaceBidScreen> createState() => _PlaceBidScreenState();
}

class _PlaceBidScreenState extends State<PlaceBidScreen> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final Map<String, TextEditingController> _rateControllers = {};
  Map<String, double> _marketRates = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final item in widget.listing.items) {
      final old = widget.existing?.rateFor(item.material) ?? 0;
      _rateControllers[item.material] = TextEditingController(text: old > 0 ? old.toString() : '');
    }
    _noteController.text = widget.existing?.note ?? '';
    _loadMarketRates();
  }

  // Show today's guide rate under each field.
  Future<void> _loadMarketRates() async {
    try {
      final List<Rate> rates = await RateService.current();
      if (mounted) setState(() => _marketRates = {for (final r in rates) r.material: r.ratePerKg});
    } catch (_) {
      // the guide rate is only a hint, ignore errors
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    for (final c in _rateControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _estimatedTotal() {
    double sum = 0;
    for (final item in widget.listing.items) {
      final rate = double.tryParse(_rateControllers[item.material]!.text.trim()) ?? 0;
      sum += rate * item.middleKg;
    }
    return sum;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final rates = {
      for (final e in _rateControllers.entries) e.key: double.parse(e.value.text.trim()),
    };
    setState(() => _busy = true);
    try {
      await BidService.place(widget.listing.id, rates, _noteController.text.trim());
      if (!mounted) return;
      showSnack(context, 'Bid sent');
      Navigator.pop(context, true);
      return;
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Place a bid' : 'Change your bid')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Your bid is sealed: only the seller can see it.', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              for (final item in widget.listing.items)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        MaterialAvatar(item.material),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(itemTitle(item.material, item.label), style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${kg(item.estMinKg)} - ${kg(item.estMaxKg)}', style: TextStyle(color: AppColors.muted)),
                              if (_marketRates[item.material] != null)
                                Text('Guide rate ${money(_marketRates[item.material])}/kg',
                                    style: TextStyle(color: AppColors.blue, fontSize: 12)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            controller: _rateControllers[item.material],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Rs / kg'),
                            validator: Validators.rate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.green100, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Estimated total (middle weight)'),
                    Text(money(_estimatedTotal()), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLength: 300,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note to the seller (optional)', hintText: 'e.g. I can come this evening'),
              ),
              const SizedBox(height: 8),
              BusyButton(text: 'Send bid', busy: _busy, icon: Icons.send, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
