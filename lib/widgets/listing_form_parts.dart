import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../screens/common/map_picker_screen.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

// Reusable form pieces for "New listing" and "New weekly schedule".

// One row of the items list while the user is typing.
class ItemDraft {
  String material;
  final TextEditingController label = TextEditingController();
  final TextEditingController minKg = TextEditingController();
  final TextEditingController maxKg = TextEditingController();
  ItemDraft(this.material);

  void dispose() {
    label.dispose();
    minKg.dispose();
    maxKg.dispose();
  }

  Map<String, dynamic> toMap() => {
        'material': material,
        'label': label.text.trim(),
        'est_min_kg': double.parse(minKg.text.trim()),
        'est_max_kg': double.parse(maxKg.text.trim()),
      };
}

// List of materials with add / remove. The parent keeps the list of drafts.
class ItemsEditor extends StatefulWidget {
  final List<ItemDraft> drafts;
  const ItemsEditor({super.key, required this.drafts});

  @override
  State<ItemsEditor> createState() => _ItemsEditorState();
}

class _ItemsEditorState extends State<ItemsEditor> {
  void _add() {
    final used = widget.drafts.map((d) => d.material).toSet();
    final free = materialKeys.where((m) => !used.contains(m)).toList();
    if (free.isEmpty) return;
    setState(() => widget.drafts.add(ItemDraft(free.first)));
  }

  @override
  Widget build(BuildContext context) {
    final drafts = widget.drafts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int index = 0; index < drafts.length; index++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: drafts[index].material,
                          decoration: const InputDecoration(labelText: 'Material'),
                          items: [
                            for (final m in materialKeys)
                              DropdownMenuItem(
                                value: m,
                                // a material already used in another row cannot be picked again
                                enabled: m == drafts[index].material || !drafts.any((d) => d.material == m),
                                child: Text(materialName(m)),
                              ),
                          ],
                          onChanged: (v) => setState(() => drafts[index].material = v ?? drafts[index].material),
                        ),
                      ),
                      if (drafts.length > 1)
                        IconButton(
                          tooltip: 'Remove',
                          icon: Icon(Icons.delete_outline, color: AppColors.red),
                          onPressed: () => setState(() {
                            drafts[index].dispose();
                            drafts.removeAt(index);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: drafts[index].label,
                    maxLength: 60,
                    // for 'Other' the seller must say what it is (for example a TV or a fan)
                    decoration: InputDecoration(
                      labelText: drafts[index].material == 'other' ? 'What is it? (for example TV, fan)' : 'Description (optional)',
                      counterText: '',
                    ),
                    validator: (v) => drafts[index].material == 'other' && (v ?? '').trim().length < 2 ? 'Write what it is' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: drafts[index].minKg,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Min kg'),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            if (n == null || n < 0) return 'Invalid';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: drafts[index].maxKg,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Max kg'),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            final min = double.tryParse(drafts[index].minKg.text.trim()) ?? 0;
                            if (n == null) return 'Invalid';
                            if (n < 0.5) return 'At least 0.5';
                            if (n < min) return 'Less than min';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (drafts.length < materialKeys.length && drafts.length < 8)
          OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add another material')),
      ],
    );
  }
}

// Address fields plus the map pin.
class LocationDraft {
  final TextEditingController address = TextEditingController();
  final TextEditingController area = TextEditingController();
  final TextEditingController city = TextEditingController();
  final TextEditingController landmark = TextEditingController();
  final TextEditingController gateNote = TextEditingController();
  double? lat;
  double? lng;

  void dispose() {
    address.dispose();
    area.dispose();
    city.dispose();
    landmark.dispose();
    gateNote.dispose();
  }

  Map<String, dynamic> toMap() => {
        'lat': lat,
        'lng': lng,
        'address': address.text.trim(),
        'area': area.text.trim(),
        'city': city.text.trim(),
        'landmark': landmark.text.trim(),
        'gate_note': gateNote.text.trim(),
      };
}

class LocationEditor extends StatefulWidget {
  final LocationDraft draft;
  const LocationEditor({super.key, required this.draft});

  @override
  State<LocationEditor> createState() => _LocationEditorState();
}

class _LocationEditorState extends State<LocationEditor> {
  Future<void> _pick() async {
    final d = widget.draft;
    final start = d.lat == null ? null : LatLng(d.lat!, d.lng!);
    final place = await Navigator.push<PickedPlace>(context, MaterialPageRoute(builder: (_) => MapPickerScreen(start: start)));
    if (place == null) return;
    setState(() {
      d.lat = place.lat;
      d.lng = place.lng;
      // fill the fields only when they are still empty
      if (d.address.text.isEmpty) d.address.text = place.address;
      if (d.area.text.isEmpty) d.area.text = place.area;
      if (d.city.text.isEmpty) d.city.text = place.city;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _pick,
          icon: Icon(d.lat == null ? Icons.add_location_alt_outlined : Icons.edit_location_alt_outlined),
          label: Text(d.lat == null ? 'Pick pin on map' : 'Pin set (${d.lat!.toStringAsFixed(4)}, ${d.lng!.toStringAsFixed(4)}) - change'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: d.address,
          decoration: const InputDecoration(labelText: 'Full address'),
          validator: (v) => (v ?? '').trim().length < 5 ? 'Enter the full address' : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: TextFormField(controller: d.area, decoration: const InputDecoration(labelText: 'Area'))),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(controller: d.city, decoration: const InputDecoration(labelText: 'City'))),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(controller: d.landmark, decoration: const InputDecoration(labelText: 'Landmark (optional)')),
        const SizedBox(height: 12),
        TextFormField(controller: d.gateNote, decoration: const InputDecoration(labelText: 'Gate note (optional)')),
      ],
    );
  }
}
