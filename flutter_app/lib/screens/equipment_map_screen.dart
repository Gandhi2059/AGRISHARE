import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../services/api_service.dart';
import 'equipment_details_screen.dart';

class EquipmentMapScreen extends StatefulWidget {
  const EquipmentMapScreen({super.key});

  @override
  State<EquipmentMapScreen> createState() => _EquipmentMapScreenState();
}

class _EquipmentMapScreenState extends State<EquipmentMapScreen> {
  static const LatLng _nepalDefaultCenter = LatLng(27.7172, 85.3240);

  final MapController _mapController = MapController();
  final TextEditingController _districtController = TextEditingController();
  final TextEditingController _municipalityController = TextEditingController();

  List<Map<String, dynamic>> _items = [];
  LatLng? _userLocation;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initLocationAndLoad();
  }

  Future<void> _initLocationAndLoad() async {
    await _tryLoadUserLocation();
    await _loadEquipment();
  }

  Future<void> _tryLoadUserLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (mounted) {
        setState(() {
          _userLocation = LatLng(pos.latitude, pos.longitude);
        });
      }
    } catch (_) {
      // Fall back to default Nepal center silently.
    }
  }

  Future<void> _loadEquipment() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final district = _districtController.text.trim();
      final municipality = _municipalityController.text.trim();

      final raw = await ApiService.equipment(
        district: district.isEmpty ? null : district,
        municipality: municipality.isEmpty ? null : municipality,
      );

      final mapped = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (!mounted) return;
      setState(() => _items = mapped);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  LatLng? _extractCoords(Map<String, dynamic> item) {
    final lat = double.tryParse((item['latitude'] ?? '').toString());
    final lng = double.tryParse((item['longitude'] ?? '').toString());
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      return null;
    }
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  void _showEquipmentSheet(Map<String, dynamic> item, LatLng coords) {
    double? distanceKm;
    if (_userLocation != null) {
      distanceKm = Geolocator.distanceBetween(
            _userLocation!.latitude,
            _userLocation!.longitude,
            coords.latitude,
            coords.longitude,
          ) /
          1000.0;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item['name']?.toString() ?? 'Equipment',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '${item['type'] ?? ''} • ${item['district'] ?? item['location'] ?? 'Nepal'}',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            if (distanceKm != null) ...[
              const SizedBox(height: 4),
              Text(
                '${distanceKm.toStringAsFixed(1)} km away',
                style: TextStyle(
                  color: Colors.green.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Hourly: Rs. ${item['price_per_hour'] ?? 0}  •  Daily: Rs. ${item['price_per_day'] ?? 0}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EquipmentDetailsScreen(equipment: item),
                    ),
                  );
                },
                icon: const Icon(Icons.visibility),
                label: const Text('VIEW & BOOK'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[];

    if (_userLocation != null) {
      markers.add(
        Marker(
          point: _userLocation!,
          width: 36,
          height: 36,
          child: const Icon(Icons.my_location, color: Colors.blue, size: 28),
        ),
      );
    }

    int mappableCount = 0;
    for (final item in _items) {
      final coords = _extractCoords(item);
      if (coords == null) continue;
      mappableCount += 1;

      markers.add(
        Marker(
          point: coords,
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _showEquipmentSheet(item, coords),
            child: Tooltip(
              message: item['name']?.toString() ?? 'Equipment',
              child: Icon(
                Icons.location_on,
                color: Colors.green.shade800,
                size: 38,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Equipment Map'),
        actions: [
          if (_userLocation != null)
            IconButton(
              tooltip: 'Center on my location',
              icon: const Icon(Icons.my_location),
              onPressed: () => _mapController.move(_userLocation!, 12),
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loadEquipment,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _districtController,
                    decoration: const InputDecoration(
                      labelText: 'District',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _loadEquipment(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _municipalityController,
                    decoration: const InputDecoration(
                      labelText: 'Municipality',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _loadEquipment(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _loading ? null : _loadEquipment,
                  child: const Text('Filter'),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Text(
                  _loading
                      ? 'Loading equipment markers...'
                      : 'Showing $mappableCount of ${_items.length} listings with GPS coordinates',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _userLocation ?? _nepalDefaultCenter,
                initialZoom: _userLocation != null ? 11.0 : 7.0,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.agriculture_equipment_app',
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _districtController.dispose();
    _municipalityController.dispose();
    super.dispose();
  }
}
