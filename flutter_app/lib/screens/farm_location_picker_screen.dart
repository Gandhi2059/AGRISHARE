import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../theme/brand.dart';
import '../utils/nepal_context.dart';

/// Consent-based foreground farm location picker (OpenStreetMap + on-demand GPS).
/// Never runs continuous or background tracking.
class FarmLocationPickerScreen extends StatefulWidget {
  final Map<String, dynamic>? initialLocation;

  const FarmLocationPickerScreen({
    super.key,
    this.initialLocation,
  });

  @override
  State<FarmLocationPickerScreen> createState() =>
      _FarmLocationPickerScreenState();
}

class _FarmLocationPickerScreenState extends State<FarmLocationPickerScreen> {
  static const LatLng _nepalDefault = LatLng(27.7172, 85.3240);

  final MapController _mapController = MapController();
  final _districtCtrl = TextEditingController();
  final _municipalityCtrl = TextEditingController();
  final _wardCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();

  String? _province;
  LatLng? _selectedPoint;
  String _source = 'manual_map';
  bool _consentGiven = false;
  bool _locating = false;
  String? _gpsMessage;

  @override
  void initState() {
    super.initState();
    final init = widget.initialLocation;
    if (init != null) {
      final p = init['province']?.toString().trim() ?? '';
      _province = NepalContext.provinces.contains(p) ? p : null;
      _districtCtrl.text = init['district']?.toString() ?? '';
      _municipalityCtrl.text = init['municipality']?.toString() ?? '';
      _wardCtrl.text = init['ward_number']?.toString() ?? '';
      _landmarkCtrl.text = init['landmark']?.toString() ?? '';
      final lat = double.tryParse(init['latitude']?.toString() ?? '');
      final lng = double.tryParse(init['longitude']?.toString() ?? '');
      if (lat != null && lng != null) {
        _selectedPoint = LatLng(lat, lng);
      }
      _source = init['location_source']?.toString() == 'gps' ? 'gps' : 'manual_map';
      _consentGiven = init['consent_given'] == true;
    }
  }

  /// Requests foreground GPS permission ONLY when user taps the button.
  Future<void> _useCurrentGpsOnce() async {
    setState(() {
      _locating = true;
      _gpsMessage = null;
    });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        setState(() => _gpsMessage = 'Location service (GPS) is turned off. You can tap the map instead.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(
          () => _gpsMessage =
              'GPS permission denied. Please tap the map manually to mark your farm location.',
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final point = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _selectedPoint = point;
        _source = 'gps';
        _gpsMessage = 'Current GPS pin captured. Adjust on the map if needed.';
      });
      _mapController.move(point, 15.0);
    } catch (_) {
      if (!mounted) return;
      setState(() => _gpsMessage = 'Could not read GPS right now. Tap the map to select manually.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _confirm() {
    if (_selectedPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please tap the map or use GPS to place your farm pin.')),
      );
      return;
    }
    final wardStr = _wardCtrl.text.trim();
    int? ward;
    if (wardStr.isNotEmpty) {
      ward = int.tryParse(wardStr);
      if (ward == null || ward < 1 || ward > 35) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ward number must be between 1 and 35.')),
        );
        return;
      }
    }
    if (!_consentGiven) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please confirm consent to share your farm location with the equipment owner.'),
        ),
      );
      return;
    }

    Navigator.pop<Map<String, dynamic>>(context, {
      'province': _province,
      'district': _districtCtrl.text.trim().isEmpty ? null : _districtCtrl.text.trim(),
      'municipality': _municipalityCtrl.text.trim().isEmpty ? null : _municipalityCtrl.text.trim(),
      'ward_number': ward,
      'landmark': _landmarkCtrl.text.trim().isEmpty ? null : _landmarkCtrl.text.trim(),
      'latitude': double.parse(_selectedPoint!.latitude.toStringAsFixed(6)),
      'longitude': double.parse(_selectedPoint!.longitude.toStringAsFixed(6)),
      'location_source': _source,
      'consent_given': true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final point = _selectedPoint;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Farm Location'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Brand.softGreen,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Brand.borderColor),
            ),
            child: const Row(
              children: [
                Icon(Icons.privacy_tip_outlined, color: Brand.primaryGreen),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Shared ONLY with the owner of your booked equipment. No background tracking. You can update or delete it before acceptance.',
                    style: TextStyle(fontSize: 12, color: Brand.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 240,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: point ?? _nepalDefault,
                  initialZoom: point != null ? 14.0 : 7.0,
                  onTap: (_, latLng) {
                    setState(() {
                      _selectedPoint = latLng;
                      _source = 'manual_map';
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.agriculture_equipment_app',
                  ),
                  if (point != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 44,
                          height: 44,
                          child: const Icon(
                            Icons.location_on,
                            color: Brand.primaryGreen,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _locating ? null : _useCurrentGpsOnce,
                  icon: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  label: Text(_locating ? 'Locating...' : 'Use Current GPS'),
                ),
              ),
              if (point != null) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() => _selectedPoint = null),
                  child: const Text('Clear Pin'),
                ),
              ],
            ],
          ),
          if (_gpsMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _gpsMessage!,
                style: const TextStyle(fontSize: 12, color: Brand.earthBrown),
              ),
            ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _province ?? '',
            decoration: const InputDecoration(labelText: 'Province (Nepal)'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Select Province')),
              ...NepalContext.provinces
                  .map((p) => DropdownMenuItem(value: p, child: Text(p))),
            ],
            onChanged: (v) => setState(
              () => _province = (v == null || v.isEmpty) ? null : v,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _districtCtrl,
            decoration: const InputDecoration(labelText: 'District'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _municipalityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Municipality / Rural Mun.',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _wardCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Ward (1-35)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _landmarkCtrl,
            decoration: const InputDecoration(
              labelText: 'Tole / Landmark (Optional)',
            ),
          ),
          if (point != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Location Preview',
                      style: TextStyle(fontWeight: FontWeight.w700, color: Brand.primaryGreen),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Coordinates: ${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)} (${_source == 'gps' ? 'GPS' : 'Map Pin'})',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    if (_province != null || _districtCtrl.text.trim().isNotEmpty)
                      Text(
                        [
                          _municipalityCtrl.text.trim(),
                          if (_wardCtrl.text.trim().isNotEmpty) 'Ward ${_wardCtrl.text.trim()}',
                          _districtCtrl.text.trim(),
                          _province ?? '',
                        ].where((s) => s.isNotEmpty).join(', '),
                        style: const TextStyle(fontSize: 12.5, color: Brand.textSecondary),
                      ),
                  ],
                ),
              ),
            ),
          ],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _consentGiven,
            onChanged: (v) => setState(() => _consentGiven = v == true),
            title: const Text(
              'I consent to share this farm location solely with the booked equipment owner for service delivery.',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _confirm,
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('CONFIRM FARM LOCATION'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _districtCtrl.dispose();
    _municipalityCtrl.dispose();
    _wardCtrl.dispose();
    _landmarkCtrl.dispose();
    super.dispose();
  }
}
