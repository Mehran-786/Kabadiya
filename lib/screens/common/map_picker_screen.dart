import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../theme/app_theme.dart';
import '../../widgets/kb_widgets.dart';

// What the picker gives back to the form.
class PickedPlace {
  final double lat;
  final double lng;
  final String address;
  final String area;
  final String city;
  PickedPlace({required this.lat, required this.lng, this.address = '', this.area = '', this.city = ''});
}

// Simple pin picker: tap the map or search an address, then press "Use this pin".
class MapPickerScreen extends StatefulWidget {
  final LatLng? start;
  const MapPickerScreen({super.key, this.start});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  // Islamabad is the default centre (the app is made for Pakistan).
  static const LatLng _defaultCenter = LatLng(33.6844, 73.0479);

  final _searchController = TextEditingController();
  GoogleMapController? _mapController;
  LatLng? _pin;
  String _address = '';
  String _area = '';
  String _city = '';
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _pin = widget.start;
    if (_pin != null) _readAddress(_pin!);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Reverse geocoding: coordinates -> street, area, city
  Future<void> _readAddress(LatLng point) async {
    try {
      final marks = await placemarkFromCoordinates(point.latitude, point.longitude);
      if (marks.isEmpty || !mounted) return;
      final m = marks.first;
      final street = [m.street, m.subLocality].where((s) => s != null && s.isNotEmpty).join(', ');
      setState(() {
        _address = street.isNotEmpty ? street : (m.name ?? '');
        _area = (m.subLocality != null && m.subLocality!.isNotEmpty) ? m.subLocality! : (m.locality ?? '');
        _city = m.locality ?? m.administrativeArea ?? '';
      });
    } catch (_) {
      // The address stays empty: the seller types it by hand in the form.
    }
  }

  void _setPin(LatLng point) {
    setState(() => _pin = point);
    _readAddress(point);
  }

  // Geocoding: typed address -> coordinates
  Future<void> _search() async {
    final text = _searchController.text.trim();
    if (text.isEmpty) return;
    setState(() => _searching = true);
    try {
      final results = await locationFromAddress(text);
      if (results.isEmpty) {
        if (mounted) showSnack(context, 'Place not found. Try another name.', error: true);
      } else {
        final point = LatLng(results.first.latitude, results.first.longitude);
        _setPin(point);
        _mapController?.animateCamera(CameraUpdate.newLatLngZoom(point, 16));
      }
    } catch (e) {
      if (mounted) showSnack(context, 'Search failed. Tap the map to drop a pin instead.', error: true);
    }
    if (mounted) setState(() => _searching = false);
  }

  void _confirm() {
    final pin = _pin;
    if (pin == null) {
      showSnack(context, 'Tap the map to drop a pin first', error: true);
      return;
    }
    Navigator.pop(
      context,
      PickedPlace(lat: pin.latitude, lng: pin.longitude, address: _address, area: _area, city: _city),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pick pickup location')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(hintText: 'Search area, street or city', prefixIcon: Icon(Icons.search)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _searching ? null : _search,
                  icon: _searching
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: _pin ?? _defaultCenter, zoom: _pin == null ? 11 : 16),
              onMapCreated: (c) => _mapController = c,
              onTap: _setPin,
              markers: _pin == null ? {} : {Marker(markerId: const MarkerId('pin'), position: _pin!)},
              zoomControlsEnabled: true,
              myLocationButtonEnabled: false,
            ),
          ),
          Container(
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.all(14),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _pin == null
                        ? 'Tap the map to drop a pin.'
                        : (_address.isEmpty ? 'Pin dropped.' : _address) +
                            (_city.isEmpty ? '' : ', $_city'),
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _confirm,
                      icon: const Icon(Icons.check),
                      label: const Text('Use this pin'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
