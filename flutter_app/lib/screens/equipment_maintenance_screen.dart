import 'package:flutter/material.dart';

import '../services/api_service.dart';

class EquipmentMaintenanceScreen extends StatefulWidget {
  final String equipmentId;
  final String equipmentName;

  const EquipmentMaintenanceScreen({
    super.key,
    required this.equipmentId,
    required this.equipmentName,
  });

  @override
  State<EquipmentMaintenanceScreen> createState() =>
      _EquipmentMaintenanceScreenState();
}

class _EquipmentMaintenanceScreenState
    extends State<EquipmentMaintenanceScreen> {
  final descController = TextEditingController();
  final costController = TextEditingController();
  final dateController = TextEditingController(
    text: DateTime.now().toIso8601String().split('T').first,
  );
  late Future<List<dynamic>> _recordsFuture;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _recordsFuture = ApiService.getEquipmentMaintenance(widget.equipmentId);
  }

  Future<void> _addRecord() async {
    final desc = descController.text.trim();
    final date = dateController.text.trim();
    if (desc.length < 3 || date.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter description and date (YYYY-MM-DD).')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiService.addMaintenanceRecord(
        equipmentId: widget.equipmentId,
        description: desc,
        maintenanceDate: date,
        cost: double.tryParse(costController.text.trim()),
      );
      if (!mounted) return;
      descController.clear();
      costController.clear();
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maintenance record saved.')),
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
      appBar: AppBar(title: Text('${widget.equipmentName} Maintenance')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Log Service / Repair', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(labelText: 'Service Description'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: costController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cost (Rs., optional)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: dateController,
                    decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _saving ? null : _addRecord,
                    child: Text(_saving ? 'SAVING...' : 'ADD RECORD'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<dynamic>>(
            future: _recordsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final records = snapshot.data ?? [];
              if (records.isEmpty) {
                return const Text('No maintenance records yet.');
              }
              return Column(
                children: records.map((raw) {
                  final r = Map<String, dynamic>.from(raw as Map);
                  final id = r['id']?.toString() ?? '';
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.build, color: Colors.green),
                      title: Text(r['description']?.toString() ?? ''),
                      subtitle: Text('Date: ${r['maintenance_date']} • Cost: Rs. ${r['cost'] ?? 0}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await ApiService.deleteMaintenanceRecord(id);
                          if (mounted) setState(_reload);
                        },
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    descController.dispose();
    costController.dispose();
    dateController.dispose();
    super.dispose();
  }
}
