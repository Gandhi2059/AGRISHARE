import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils/nepal_context.dart';
import '../widgets/owner/owner_dashboard_sections.dart';
import '../widgets/owner/owner_equipment_form_dialog.dart';
import 'equipment_gallery_manager_screen.dart';
import 'owner_payment_details_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<List> equipment;
  late Future<List> bookings;

  @override
  void initState() {
    super.initState();
    equipment = ApiService.ownerEquipment();
    bookings = ApiService.ownerBookings();
  }

  String _rentalTypeLabel(dynamic value) {
    final type = (value ?? 'Both').toString().trim().toLowerCase();
    if (type == 'hourly' || type == 'hourly only') return 'Hourly Only';
    if (type == 'daily' || type == 'per day only') return 'Per Day Only';
    return 'Both';
  }

  Future<void> refreshData() async {
    setState(() {
      equipment = ApiService.ownerEquipment();
      bookings = ApiService.ownerBookings();
    });
    await Future.wait([equipment, bookings]);
  }

  Future<void> _addEquipment() async {
    final saved = await showOwnerEquipmentFormDialog(context: context);
    if (saved && mounted) await refreshData();
  }

  Future<void> _editEquipment(Map<String, dynamic> item) async {
    final saved = await showOwnerEquipmentFormDialog(
      context: context,
      existing: item,
    );
    if (saved && mounted) await refreshData();
  }

  Future<void> _deleteEquipment(Map<String, dynamic> item) async {
    final id = item['id']?.toString().trim() ?? '';
    if (id.isEmpty) return;
    final name = item['name']?.toString() ?? 'this equipment';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Equipment?'),
        content: Text('Are you sure you want to delete "$name"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ApiService.deleteEquipment(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Equipment deleted successfully.')),
      );
      await refreshData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete equipment: $e')),
      );
    }
  }

  Widget _buildGroupedEquipment(List items) {
    final categories = <String, List<Map<String, dynamic>>>{};
    for (final rawItem in items) {
      final item = Map<String, dynamic>.from(rawItem as Map);
      final category = NepalContext.normalizeCategory(item['type']);
      categories.putIfAbsent(category, () => []).add(item);
    }

    final ordered = [
      ...NepalContext.equipmentCategories.where(categories.containsKey),
      ...categories.keys
          .where((c) => !NepalContext.equipmentCategories.contains(c))
          .toList()
        ..sort(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: ordered.map((category) {
        final list = categories[category] ?? [];
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('${list.length} items'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...list.map((item) {
                final rentalLabel = _rentalTypeLabel(item['rental_type']);
                final eqId = item['id']?.toString() ?? '';
                return OwnerEquipmentCard(
                  item: item,
                  rentalTypeLabel: rentalLabel,
                  onTap: () => showOwnerEquipmentDetailsSheet(
                    context: context,
                    item: item,
                    rentalTypeLabel: rentalLabel,
                    onEdit: () => _editEquipment(item),
                    onDelete: () => _deleteEquipment(item),
                    onManagePhotos: () {
                      if (eqId.isEmpty) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EquipmentGalleryManagerScreen(
                            equipmentId: eqId,
                            equipmentName: item['name']?.toString() ?? 'Equipment',
                            equipmentType: item['type']?.toString(),
                          ),
                        ),
                      ).then((_) => refreshData());
                    },
                  ),
                );
              }),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Owner Dashboard',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Payment Details & QR',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const OwnerPaymentDetailsScreen(),
              ),
            ),
            icon: const Icon(Icons.qr_code_2),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: refreshData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refreshData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Manage Your Equipment',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add, edit, upload photos and manage your agricultural equipment.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: FutureBuilder<List>(
                    future: equipment,
                    builder: (_, snap) => OwnerStatCard(
                      title: 'Equipment',
                      value: '${snap.data?.length ?? 0}',
                      icon: Icons.agriculture,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FutureBuilder<List>(
                    future: bookings,
                    builder: (_, snap) => OwnerStatCard(
                      title: 'Requests',
                      value: '${snap.data?.length ?? 0}',
                      icon: Icons.calendar_month,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OwnerReviewSummarySection(equipmentFuture: equipment),
            const SizedBox(height: 20),
            OwnerBookingRequestsSection(bookingsFuture: bookings),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _addEquipment,
                icon: const Icon(Icons.add),
                label: const Text('ADD EQUIPMENT'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OwnerPaymentDetailsScreen(),
                  ),
                ),
                icon: const Icon(Icons.qr_code_2),
                label: const Text('MANAGE PAYMENT DETAILS & QR (0% FEE)'),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'My Equipment',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List>(
              future: equipment,
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'Failed to load equipment.\n${snap.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final items = snap.data ?? [];
                if (items.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.agriculture, size: 50, color: Colors.grey),
                        SizedBox(height: 10),
                        Text('No equipment added yet.', style: TextStyle(fontSize: 16)),
                        SizedBox(height: 5),
                        Text(
                          'Tap ADD EQUIPMENT to add your first equipment.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }
                return _buildGroupedEquipment(items);
              },
            ),
          ],
        ),
      ),
    );
  }
}
