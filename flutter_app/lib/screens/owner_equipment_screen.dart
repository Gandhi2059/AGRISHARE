
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'equipment_availability_screen.dart';
import 'equipment_gallery_manager_screen.dart';
import 'equipment_maintenance_screen.dart';

class OwnerEquipmentScreen extends StatefulWidget {
  const OwnerEquipmentScreen({super.key});

  @override
  State<OwnerEquipmentScreen> createState() =>
      _OwnerEquipmentScreenState();
}

class _OwnerEquipmentScreenState extends State<OwnerEquipmentScreen> {
  late Future<List<dynamic>> equipmentFuture;

  final Map<String, Future<List<dynamic>>> reviewFutures = {};

  @override
  void initState() {
    super.initState();
    loadEquipment();
  }

  void loadEquipment() {
    equipmentFuture = ApiService.ownerEquipment();
    reviewFutures.clear();
  }

  Future<void> refreshData() async {
    final request = ApiService.ownerEquipment();

    setState(() {
      equipmentFuture = request;
      reviewFutures.clear();
    });

    try {
      await request;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  String? getEquipmentId(Map item) {
    final value = (item['id'] ?? item['equipment_id'])?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<List<dynamic>> getReviews(String equipmentId) {
    return reviewFutures.putIfAbsent(
      equipmentId,
      () => ApiService.reviews(equipmentId),
    );
  }

  IconData equipmentIcon(String? type) {
    final value = (type ?? '').toLowerCase();

    if (value.contains('tractor') ||
        value.contains('harvester') ||
        value.contains('plough') ||
        value.contains('plow')) {
      return Icons.agriculture;
    }

    if (value.contains('rotavator') ||
        value.contains('tiller') ||
        value.contains('cultivator')) {
      return Icons.settings;
    }

    if (value.contains('seeder') ||
        value.contains('planter')) {
      return Icons.grass;
    }

    if (value.contains('water') ||
        value.contains('pump') ||
        value.contains('irrigation')) {
      return Icons.water_drop;
    }

    if (value.contains('sprayer')) {
      return Icons.water;
    }

    return Icons.agriculture;
  }

  Widget equipmentVisual(Map item) {
    final type = item['equipment_type']?.toString() ??
        item['type']?.toString() ??
        item['name']?.toString();

    final imageUrl = item['image_url']?.toString();

    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl != null && imageUrl.trim().isNotEmpty
          ? Image.network(
              ApiService.imageUrl(imageUrl),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Icon(
                  equipmentIcon(type),
                  size: 34,
                  color: Colors.green.shade700,
                );
              },
            )
          : Icon(
              equipmentIcon(type),
              size: 34,
              color: Colors.green.shade700,
            ),
    );
  }

  Widget buildStars(int rating, {double size = 18}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (index) => Icon(
          index < rating ? Icons.star : Icons.star_border,
          color: Colors.amber,
          size: size,
        ),
      ),
    );
  }

  Future<void> showReviews(String equipmentId, String name) async {
    final future = getReviews(equipmentId);

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('$name Reviews'),
          content: SizedBox(
            width: double.maxFinite,
            child: FutureBuilder<List<dynamic>>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const SizedBox(
                    height: 120,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return const Text(
                    'Unable to load reviews. Please try again.',
                  );
                }

                final reviews = snapshot.data ?? [];

                if (reviews.isEmpty) {
                  return const Text('No reviews yet.');
                }

                return SizedBox(
                  height: 350,
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: reviews.length,
                    separatorBuilder: (_, __) =>
                        const Divider(),
                    itemBuilder: (context, index) {
                      final review = Map<String, dynamic>.from(
                        reviews[index] as Map,
                      );

                      final rating = int.tryParse(
                            review['rating']?.toString() ?? '',
                          ) ??
                          0;

                      final farmerName =
                          review['farmer_name']?.toString() ??
                              review['name']?.toString() ??
                              'Farmer';

                      final comment =
                          review['comment']?.toString() ?? '';

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: Colors.green.shade50,
                          child: const Icon(
                            Icons.person,
                            color: Colors.green,
                          ),
                        ),
                        title: Text(
                          farmerName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            buildStars(rating),
                            const SizedBox(height: 5),
                            Text(
                              comment.isEmpty
                                  ? 'No comment'
                                  : comment,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: const Text('CLOSE'),
            ),
          ],
        );
      },
    );
  }

  Widget ratingSummary(String equipmentId, String name) {
    return FutureBuilder<List<dynamic>>(
      future: getReviews(equipmentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Loading reviews...',
                style: TextStyle(fontSize: 12),
              ),
            ],
          );
        }

        if (snapshot.hasError) {
          return const Text(
            'Reviews unavailable',
            style: TextStyle(
              color: Colors.red,
              fontSize: 13,
            ),
          );
        }

        final reviews = snapshot.data ?? [];

        if (reviews.isEmpty) {
          return const Text(
            'No reviews yet',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          );
        }

        double totalRating = 0;

        for (final review in reviews) {
          final rating = double.tryParse(
                review['rating']?.toString() ?? '',
              ) ??
              0;

          totalRating += rating;
        }

        final average = totalRating / reviews.length;

        return InkWell(
          onTap: () => showReviews(equipmentId, name),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                const Icon(
                  Icons.star,
                  color: Colors.amber,
                  size: 21,
                ),
                const SizedBox(width: 4),
                Text(
                  '${average.toStringAsFixed(1)}/5',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${reviews.length} reviews)',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 5),
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 12,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Equipment',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: refreshData,
          ),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: equipmentFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 45,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 12),
                  const Text('Failed to load equipment'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: refreshData,
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            );
          }

          final equipmentList = snapshot.data ?? [];

          if (equipmentList.isEmpty) {
            return RefreshIndicator(
              onRefresh: refreshData,
              child: ListView(
                children: const [
                  SizedBox(height: 200),
                  Center(child: Text('No equipment found')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: refreshData,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: equipmentList.length,
              itemBuilder: (context, index) {
                final item = Map<String, dynamic>.from(
                  equipmentList[index] as Map,
                );

                final name =
                    item['name']?.toString() ?? 'Equipment';

                final price =
                    item['price_per_day'] ?? 0;

                final location =
                    item['location']?.toString() ?? 'N/A';

                final type =
                    item['equipment_type']?.toString() ??
                        item['type']?.toString() ??
                        name;

                final equipmentId = getEquipmentId(item);

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  elevation: 1,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            equipmentVisual(item),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Type: $type'),
                        const SizedBox(height: 5),
                        Text('Rs. $price/day'),
                        const SizedBox(height: 5),
                        Text('Location: $location'),
                        const Divider(height: 24),
                        if (equipmentId != null)
                          ratingSummary(equipmentId, name)
                        else
                          const Text(
                            'Equipment ID unavailable',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        if (equipmentId != null) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EquipmentGalleryManagerScreen(
                                        equipmentId: equipmentId,
                                        equipmentName: name,
                                        equipmentType: type,
                                      ),
                                    ),
                                  ).then((_) => refreshData());
                                },
                                icon: const Icon(Icons.photo_library, size: 16),
                                label: const Text('Photos'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EquipmentAvailabilityScreen(
                                        equipmentId: equipmentId,
                                        equipmentName: name,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.event_busy, size: 16),
                                label: const Text('Availability'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EquipmentMaintenanceScreen(
                                        equipmentId: equipmentId,
                                        equipmentName: name,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.build, size: 16),
                                label: const Text('Maintenance'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
