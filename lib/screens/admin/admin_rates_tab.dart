import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/rate_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';
import 'add_material_screen.dart';

// Admin: set the market rate of each material. The newest row of a material is
// today's rate; "Undo" deletes it and brings the previous rate back.
class AdminRatesTab extends StatefulWidget {
  const AdminRatesTab({super.key});

  @override
  State<AdminRatesTab> createState() => _AdminRatesTabState();
}

class _AdminRatesTabState extends State<AdminRatesTab> {
  late Future<List<Rate>> _future;

  @override
  void initState() {
    super.initState();
    _future = RateService.history();
  }

  void _reload() => setState(() => _future = RateService.history());

  Future<void> _set(String material) async {
    final value = await askAmount(
      context,
      title: 'New rate: ${materialName(material)}',
      label: 'Rs per kg',
      min: 0.01,
      max: 1000000,
    );
    if (value == null) return;
    try {
      await RateService.add(material, value);
      if (mounted) showSnack(context, 'Rate updated');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _addMaterial() async {
    final added = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddMaterialScreen()));
    if (added == true) _reload();
  }

  Future<void> _undo(Rate latest) async {
    final ok = await confirmDialog(context, 'Undo rate', 'Delete the latest rate of ${materialName(latest.material)} and use the previous one?');
    if (!ok) return;
    try {
      await RateService.delete(latest.id);
      if (mounted) showSnack(context, 'Latest rate removed');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<List<Rate>>(
      future: _future,
      onRetry: _reload,
      builder: (context, history) {
        // history is newest first, so the first row of each material is the current rate
        final latest = <String, Rate>{};
        for (final r in history) {
          latest.putIfAbsent(r.material, () => r);
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: kbPagePadding(context, 12),
            children: [
              // new kind of scrap, for example a TV
              FilledButton.icon(
                onPressed: _addMaterial,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add new material'),
              ),
              const SizedBox(height: 8),
              for (final m in materialKeys.where((k) => k != 'other')) // 'Other' has no fixed rate
                Card(
                  child: ListTile(
                    leading: MaterialAvatar(m),
                    title: Text(materialName(m), style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(latest[m] == null ? 'No rate set' : '${money(latest[m]!.ratePerKg)}/kg  -  ${formatDate(latest[m]!.createdAt)}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (latest[m] != null)
                          IconButton(
                            tooltip: 'Undo latest',
                            icon: Icon(Icons.undo, color: AppColors.red),
                            onPressed: () => _undo(latest[m]!),
                          ),
                        IconButton(
                          tooltip: 'Set new rate',
                          icon: Icon(Icons.edit, color: AppColors.green700),
                          onPressed: () => _set(m),
                        ),
                      ],
                    ),
                  ),
                ),
              const SectionTitle('Rate history'),
              for (final r in history.take(30))
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.history, size: 18),
                  title: Text('${materialName(r.material)}: ${money(r.ratePerKg)}/kg'),
                  trailing: Text(formatDate(r.createdAt), style: TextStyle(fontSize: 11, color: AppColors.muted)),
                ),
            ],
          ),
        );
      },
    );
  }
}
