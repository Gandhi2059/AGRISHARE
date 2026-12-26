import 'package:flutter/material.dart';

import '../services/api_service.dart';

class EquipmentAvailabilityScreen extends StatefulWidget {
  final String equipmentId;
  final String equipmentName;

  const EquipmentAvailabilityScreen({
    super.key,
    required this.equipmentId,
    required this.equipmentName,
  });

  @override
  State<EquipmentAvailabilityScreen> createState() =>
      _EquipmentAvailabilityScreenState();
}

class _EquipmentAvailabilityScreenState
    extends State<EquipmentAvailabilityScreen> {
  final reasonController = TextEditingController();
  DateTimeRange? _selectedRange;
  late Future<Map<String, dynamic>> _availabilityFuture;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _availabilityFuture = ApiService.getEquipmentAvailability(widget.equipmentId);
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedRange = picked);
    }
  }

  Future<void> _addBlackout() async {
    if (_selectedRange == null) return;
    setState(() => _saving = true);

    try {
      final start = DateTime.utc(
        _selectedRange!.start.year,
        _selectedRange!.start.month,
        _selectedRange!.start.day,
      );
      final rawEnd = DateTime.utc(
        _selectedRange!.end.year,
        _selectedRange!.end.month,
        _selectedRange!.end.day,
      );
      final end = rawEnd.isAfter(start)
          ? rawEnd
          : start.add(const Duration(days: 1));

      await ApiService.addEquipmentBlackout(
        widget.equipmentId,
        startAt: start.toIso8601String(),
        endAt: end.toIso8601String(),
        reason: reasonController.text.trim(),
      );
      if (!mounted) return;
      reasonController.clear();
      setState(() {
        _selectedRange = null;
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dates blocked successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.equipmentName} Availability')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Block Unavailable Dates', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickRange,
                    icon: const Icon(Icons.date_range),
                    label: Text(
                      _selectedRange == null
                          ? 'Select Dates to Block'
                          : '${_selectedRange!.start.toIso8601String().split('T').first} → ${_selectedRange!.end.toIso8601String().split('T').first}',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(labelText: 'Reason (optional)'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: (_selectedRange == null || _saving) ? null : _addBlackout,
                    child: Text(_saving ? 'SAVING...' : 'BLOCK DATES'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, dynamic>>(
            future: _availabilityFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snapshot.data ?? {};
              final blackouts = (data['blackout_windows'] as List?) ?? [];
              final bookings = (data['active_bookings'] as List?) ?? [];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Blocked Windows (${blackouts.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ...blackouts.map((raw) {
                    final b = Map<String, dynamic>.from(raw as Map);
                    final bId = b['id']?.toString() ?? '';
                    return Card(
                      child: ListTile(
                        title: Text('${b['start_at'].toString().split('T').first} → ${b['end_at'].toString().split('T').first}'),
                        subtitle: Text(b['reason']?.toString() ?? 'Owner blackout'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () async {
                            await ApiService.deleteEquipmentBlackout(widget.equipmentId, bId);
                            if (mounted) setState(_reload);
                          },
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  Text('Active Bookings (${bookings.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ...bookings.map((raw) {
                    final bk = Map<String, dynamic>.from(raw as Map);
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_busy, color: Colors.orange),
                        title: Text('${bk['start_at'].toString().split('T').first} → ${bk['end_at'].toString().split('T').first}'),
                        subtitle: Text('Status: ${bk['status']}'),
                      ),
                    );
                  }),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }
}
