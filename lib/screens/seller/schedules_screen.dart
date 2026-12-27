import 'package:flutter/material.dart';
import '../../models/listing.dart';
import '../../models/misc_models.dart';
import '../../services/schedule_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/listing_form_parts.dart';
import '../../widgets/state_views.dart';

// Business sellers: weekly repeat pickups. A listing is created automatically
// on that weekday when the seller opens the app (see create_recurring_listings()).
class SchedulesScreen extends StatefulWidget {
  const SchedulesScreen({super.key});

  @override
  State<SchedulesScreen> createState() => _SchedulesScreenState();
}

class _SchedulesScreenState extends State<SchedulesScreen> {
  late Future<List<Schedule>> _future;

  @override
  void initState() {
    super.initState();
    _future = ScheduleService.mine();
  }

  void _reload() => setState(() => _future = ScheduleService.mine());

  Future<void> _add() async {
    final created = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NewScheduleScreen()));
    if (created == true) _reload();
  }

  Future<void> _toggle(Schedule s, bool value) async {
    try {
      await ScheduleService.setActive(s.id, value);
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _delete(Schedule s) async {
    final ok = await confirmDialog(context, 'Delete schedule', 'Delete this weekly schedule?', yes: 'Delete');
    if (!ok) return;
    try {
      await ScheduleService.delete(s.id);
      if (mounted) showSnack(context, 'Schedule deleted');
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly pickups')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.green700,
        foregroundColor: Colors.white,
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('New schedule'),
      ),
      body: FutureView<List<Schedule>>(
        future: _future,
        onRetry: _reload,
        builder: (context, list) {
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.event_repeat,
              text: 'No weekly schedules.\nAdd one and a listing is created for you every week.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final s = list[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.green100,
                    child: Text(weekdayNames[s.weekday].substring(0, 3), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                  title: Text('Every ${weekdayNames[s.weekday]}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${s.items.map((ListingItem e) => itemTitle(e.material, e.label)).join(', ')}\n${s.address}'),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(value: s.active, onChanged: (v) => _toggle(s, v)),
                      IconButton(icon: Icon(Icons.delete_outline, color: AppColors.red), onPressed: () => _delete(s)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class NewScheduleScreen extends StatefulWidget {
  const NewScheduleScreen({super.key});

  @override
  State<NewScheduleScreen> createState() => _NewScheduleScreenState();
}

class _NewScheduleScreenState extends State<NewScheduleScreen> {
  final _formKey = GlobalKey<FormState>();
  final List<ItemDraft> _items = [ItemDraft('cardboard')];
  final LocationDraft _location = LocationDraft();
  int _weekday = 1;
  bool _busy = false;

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_location.lat == null) {
      showSnack(context, 'Please pick the pin on the map', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ScheduleService.create(
        weekday: _weekday,
        items: _items.map((i) => i.toMap()).toList(),
        place: _location.toMap(),
      );
      if (!mounted) return;
      showSnack(context, 'Weekly schedule saved');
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
      appBar: AppBar(title: const Text('New weekly schedule')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _weekday,
                decoration: const InputDecoration(labelText: 'Repeat every'),
                items: [for (int d = 0; d < 7; d++) DropdownMenuItem(value: d, child: Text(weekdayNames[d]))],
                onChanged: (v) => setState(() => _weekday = v ?? 1),
              ),
              const SectionTitle('Materials'),
              ItemsEditor(drafts: _items),
              const SectionTitle('Pickup location'),
              LocationEditor(draft: _location),
              const SizedBox(height: 16),
              BusyButton(text: 'Save schedule', busy: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
