import 'dart:io';
import 'package:flutter/material.dart';
import '../../services/listing_service.dart';
import '../../services/photo_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_ui.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/listing_form_parts.dart';
import '../common/listing_detail_screen.dart';

// A picked photo that is not uploaded yet.
class _PhotoDraft {
  final File file;
  String angle;
  _PhotoDraft(this.file, this.angle);
}

// Form to create a listing: materials, photos, address and a map pin.
class NewListingScreen extends StatefulWidget {
  final bool approved;
  final VoidCallback? onCreated; // used when the form is a tab
  const NewListingScreen({super.key, required this.approved, this.onCreated});

  @override
  State<NewListingScreen> createState() => _NewListingScreenState();
}

class _NewListingScreenState extends State<NewListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final List<ItemDraft> _items = [ItemDraft('paper')];
  final LocationDraft _location = LocationDraft();
  final List<_PhotoDraft> _photos = [];
  bool _busy = false;

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    _location.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    if (_photos.length >= 8) return _tooMany();
    try {
      final f = await PhotoService.pickFromCamera();
      if (f != null) setState(() => _photos.add(_PhotoDraft(f, 'other')));
    } catch (e) {
      if (mounted) showSnack(context, 'Camera error: ${errorText(e)}', error: true);
    }
  }

  Future<void> _pickPhotos() async {
    try {
      final files = await PhotoService.pickFromGallery();
      for (final f in files) {
        if (_photos.length >= 8) {
          _tooMany();
          break;
        }
        setState(() => _photos.add(_PhotoDraft(f, 'other')));
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Gallery error: ${errorText(e)}', error: true);
    }
  }

  void _tooMany() => showSnack(context, 'A listing can have at most 8 photos', error: true);

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_location.lat == null) {
      showSnack(context, 'Please pick the pin on the map', error: true);
      return;
    }
    setState(() => _busy = true);
    String? id;
    try {
      final payload = _location.toMap();
      payload['items'] = _items.map((i) => i.toMap()).toList();
      id = await ListingService.create(payload);
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e), error: true);
        setState(() => _busy = false);
      }
      return;
    }
    // The listing exists now. Upload the photos one by one.
    int failed = 0;
    for (final p in _photos) {
      try {
        await PhotoService.upload(id, p.file, p.angle);
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    showSnack(context, failed == 0 ? 'Listing created' : 'Listing created, but $failed photo(s) failed to upload. Add them again from the listing.',
        error: failed > 0);
    setState(() {
      _busy = false;
      _photos.clear();
      _location.address.clear();
      _location.area.clear();
      _location.city.clear();
      _location.landmark.clear();
      _location.gateNote.clear();
      _location.lat = null;
      _location.lng = null;
      for (final i in _items) {
        i.dispose();
      }
      _items
        ..clear()
        ..add(ItemDraft('paper'));
    });
    widget.onCreated?.call();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetailScreen(listingId: id!)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.approved) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Your account is waiting for admin approval. You can list scrap after it is approved.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 16)),
        ),
      );
    }
    return SingleChildScrollView(
      padding: kbPagePadding(context),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('1. What are you selling?'),
            ItemsEditor(drafts: _items),
            const SectionTitle('2. Photos (up to 8)'),
            if (_photos.isEmpty)
              Text('Photos help collectors give better bids.', style: TextStyle(color: AppColors.muted)),
            if (_photos.isNotEmpty)
              SizedBox(
                height: 150,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  itemBuilder: (context, i) {
                    final p = _photos[i];
                    return Container(
                      width: 110,
                      margin: const EdgeInsets.only(right: 8),
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(p.file, width: 110, height: 90, fit: BoxFit.cover),
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: InkWell(
                                  onTap: () => setState(() => _photos.removeAt(i)),
                                  child: Container(
                                    decoration: BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
                                    padding: const EdgeInsets.all(3),
                                    child: const Icon(Icons.close, size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          DropdownButton<String>(
                            value: p.angle,
                            isExpanded: true,
                            isDense: true,
                            items: [for (final a in photoAngles) DropdownMenuItem(value: a, child: Text(a))],
                            onChanged: (v) => setState(() => p.angle = v ?? 'other'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            Row(
              children: [
                TextButton.icon(onPressed: _takePhoto, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Camera')),
                TextButton.icon(onPressed: _pickPhotos, icon: const Icon(Icons.photo_library_outlined), label: const Text('Gallery')),
              ],
            ),
            const SectionTitle('3. Where is it?'),
            LocationEditor(draft: _location),
            const SizedBox(height: 8),
            Text(
              'Collectors only see an approximate area. Your exact address is shared with the collector you choose.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            BusyButton(text: 'Publish listing', busy: _busy, icon: Icons.check, onPressed: _submit),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
