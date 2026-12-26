import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import '../utils/nepal_context.dart';
import 'farm_location_picker_screen.dart';

/// Displays the farmer's consent-shared farm location for an authorized booking.
/// Enforces authorization on the backend (`GET /api/bookings/:id/location`).
class BookingLocationViewerScreen extends StatefulWidget {
  final String bookingId;
  final String bookingStatus;
  final bool isFarmer;

  const BookingLocationViewerScreen({
    super.key,
    required this.bookingId,
    required this.bookingStatus,
    this.isFarmer = false,
  });

  @override
  State<BookingLocationViewerScreen> createState() =>
      _BookingLocationViewerScreenState();
}

class _BookingLocationViewerScreenState
    extends State<BookingLocationViewerScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _location;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loc = await ApiService.getBookingLocation(widget.bookingId);
      if (!mounted) return;
      setState(() => _location = loc);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editLocation() async {
    final picked = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => FarmLocationPickerScreen(initialLocation: _location),
      ),
    );
    if (picked == null) return;
    try {
      await ApiService.saveBookingLocation(widget.bookingId, picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Farm location saved.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save location: $e')),
      );
    }
  }

  Future<void> _deleteLocation() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Shared Location?'),
        content: const Text(
          'Your farm location will be permanently deleted from this booking.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Brand.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.deleteBookingLocation(widget.bookingId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shared farm location removed.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove location: $e')),
      );
    }
  }

  Future<void> _openDirections(double lat, double lng) async {
    final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng(Farm+Location)');
    if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
      return;
    }
    final osmUri = Uri.parse(
      'https://www.openstreetmap.org/directions?to=$lat,$lng',
    );
    await launchUrl(osmUri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.isFarmer && widget.bookingStatus == 'pending';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shared Farm Location'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 48, color: Brand.danger),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : _location == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_off_outlined, size: 54, color: Colors.grey),
                            const SizedBox(height: 12),
                            const Text(
                              'No farm location shared for this booking.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                            if (canEdit) ...[
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                onPressed: _editLocation,
                                icon: const Icon(Icons.add_location_alt),
                                label: const Text('SHARE FARM LOCATION'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : Builder(
                      builder: (context) {
                        final loc = _location!;
                        final lat = double.tryParse(loc['latitude'].toString()) ?? 0;
                        final lng = double.tryParse(loc['longitude'].toString()) ?? 0;
                        final point = LatLng(lat, lng);
                        final address = [
                          loc['landmark']?.toString(),
                          loc['municipality']?.toString(),
                          if (loc['ward_number'] != null) 'Ward ${loc['ward_number']}',
                          loc['district']?.toString(),
                          loc['province']?.toString(),
                        ].where((s) => s != null && s.trim().isNotEmpty).join(', ');

                        return ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            SizedBox(
                              height: 260,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: FlutterMap(
                                  options: MapOptions(
                                    initialCenter: point,
                                    initialZoom: 15.0,
                                  ),
                                  children: [
                                    TileLayer(
                                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                      userAgentPackageName: 'com.example.agriculture_equipment_app',
                                    ),
                                    MarkerLayer(
                                      markers: [
                                        Marker(
                                          point: point,
                                          width: 44,
                                          height: 44,
                                          child: const Icon(
                                            Icons.location_on,
                                            color: Brand.primaryGreen,
                                            size: 42,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Farm Address',
                                      style: TextStyle(fontWeight: FontWeight.w700, color: Brand.primaryGreen),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(address.isEmpty ? 'Map pin provided' : address),
                                    const Divider(height: 18),
                                    Text(
                                      'Coordinates: ${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      'Source: ${loc['location_source'] == 'gps' ? 'Foreground GPS' : 'Manual Map Pin'}',
                                      style: const TextStyle(fontSize: 12, color: Brand.textSecondary),
                                    ),
                                    if (loc['retention_until'] != null)
                                      Text(
                                        'Auto-retention limit: ${NepalContext.formatKathmanduDate(loc['retention_until'])}',
                                        style: const TextStyle(fontSize: 12, color: Brand.textSecondary),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () => _openDirections(lat, lng),
                              icon: const Icon(Icons.directions),
                              label: const Text('OPEN DIRECTIONS'),
                            ),
                            if (widget.isFarmer) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (canEdit) ...[
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _editLocation,
                                        icon: const Icon(Icons.edit_location_alt),
                                        label: const Text('UPDATE'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Brand.danger,
                                      ),
                                      onPressed: _deleteLocation,
                                      icon: const Icon(Icons.delete_outline),
                                      label: const Text('REMOVE'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
    );
  }
}
