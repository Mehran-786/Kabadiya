import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/material_service.dart';
import '../../services/photo_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/validators.dart';
import '../../widgets/kb_widgets.dart';
import '../../services/supabase_service.dart';

// Admin: add a new kind of scrap (for example "TV") with a picture and its rate per kg.
// After saving it shows up in the seller's material list, the rates screen and the collector filter.
class AddMaterialScreen extends StatefulWidget {
  const AddMaterialScreen({super.key});

  @override
  State<AddMaterialScreen> createState() => _AddMaterialScreenState();
}

class _AddMaterialScreenState extends State<AddMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _rate = TextEditingController();
  XFile? _picture;
  Uint8List? _preview;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final x = await PhotoService.pickPicture();
    if (x == null) return;
    final bytes = await x.readAsBytes();
    setState(() {
      _picture = x;
      _preview = bytes;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await MaterialService.add(name: _name.text, ratePerKg: double.parse(_rate.text.trim()), picture: _picture);
      if (!mounted) return;
      showSnack(context, '${_name.text.trim()} added');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New material')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // picture: tap to choose from the gallery
            Center(
              child: InkWell(
                onTap: _saving ? null : _pick,
                borderRadius: BorderRadius.circular(28),
                child: Container(
                  width: 140,
                  height: 140,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.border, width: 1.4),
                  ),
                  child: _preview != null
                      ? Image.memory(_preview!, fit: BoxFit.cover)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined, size: 36, color: AppColors.green700),
                            const SizedBox(height: 6),
                            Text(
                              'Add picture',
                              style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            if (_preview != null)
              Center(
                child: TextButton(onPressed: _saving ? null : _pick, child: const Text('Change picture')),
              ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Material name (for example TV)', counterText: ''),
              validator: (v) {
                if (MaterialService.keyFromName(v ?? '').length < 2) return 'Enter a name with letters or numbers';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Rate (Rs per kg)'),
              validator: Validators.rate,
            ),
            const SizedBox(height: 8),
            Text(
              'The picture is optional. You can change the rate later in the Rates tab.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            BusyButton(busy: _saving, text: 'Add material', icon: Icons.add, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
