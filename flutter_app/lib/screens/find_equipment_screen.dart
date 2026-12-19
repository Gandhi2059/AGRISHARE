
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'equipment_details_screen.dart';

class FindEquipmentScreen extends StatefulWidget {
  final String? initialSearch;

  const FindEquipmentScreen({
    super.key,
    this.initialSearch,
  });

  @override
  State<FindEquipmentScreen> createState() =>
      _FindEquipmentScreenState();
}

class _FindEquipmentScreenState
    extends State<FindEquipmentScreen> {
  final TextEditingController searchController =
      TextEditingController();

  late Future<List> equipment;

  @override
  void initState() {
    super.initState();

    searchController.text = widget.initialSearch ?? '';

    equipment = ApiService.equipment(
      search: widget.initialSearch ?? '',
    );
  }

  // SEARCH EQUIPMENT
  void searchEquipment() {
    setState(() {
      equipment = ApiService.equipment(
        search: searchController.text.trim(),
      );
    });
  }

  // REFRESH EQUIPMENT
  Future<void> refreshEquipment() async {
    final request = ApiService.equipment(
      search: searchController.text.trim(),
    );

    setState(() {
      equipment = request;
    });

    await request;
  }

  // EQUIPMENT ICON BASED ON TYPE
  IconData equipmentIcon(String? type) {
    final value = (type ?? '').toLowerCase().trim();

    if (value.contains('seed drill') ||
        value.contains('seeder')) {
      return Icons.grass;
    }

    if (value.contains('rotavator')) {
      return Icons.settings;
    }

    if (value.contains('tractor')) {
      return Icons.agriculture;
    }

    if (value.contains('power tiller') ||
        value.contains('tiller') ||
        value.contains('cultivator')) {
      return Icons.settings;
    }

    if (value.contains('harvester')) {
      return Icons.agriculture;
    }

    if (value.contains('water pump') ||
        value.contains('pump') ||
        value.contains('irrigation')) {
      return Icons.water_drop;
    }

    if (value.contains('sprayer')) {
      return Icons.water;
    }

    if (value.contains('transplanter')) {
      return Icons.grass_outlined;
    }

    if (value.contains('planter')) {
      return Icons.grass;
    }

    if (value.contains('plough') ||
        value.contains('plow')) {
      return Icons.agriculture;
    }

    if (value.contains('thresher')) {
      return Icons.settings;
    }

    return Icons.agriculture;
  }

  // PRICE HELPER
  String priceText(Map item) {
    final rentalType =
        (item['rental_type'] ?? 'both').toString().toLowerCase().trim();
    final showHourly =
        rentalType == 'hourly' || rentalType == 'hourly only' || rentalType == 'both';
    final showDaily =
        rentalType == 'daily' || rentalType == 'per day only' || rentalType == 'both';

    final hour = item['price_per_hour'];
    final day = item['price_per_day'];

    final parts = <String>[];

    if (showHourly && hour != null && hour.toString() != '0') {
      parts.add('Rs. $hour / hour');
    }

    if (showDaily && day != null && day.toString() != '0') {
      parts.add('Rs. $day / day');
    }

    if (parts.isEmpty) {
      return 'Price not available';
    }

    return parts.join('\n');
  }

  // EQUIPMENT IMAGE OR TYPE ICON
  Widget equipmentImage(Map item) {
    final image = item['image_url']?.toString();
    final type = item['type']?.toString();

    final icon = equipmentIcon(type);

    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: image != null && image.trim().isNotEmpty
          ? Image.network(
              ApiService.imageUrl(image),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Center(
                  child: Icon(
                    icon,
                    size: 42,
                    color: Colors.green.shade700,
                  ),
                );
              },
            )
          : Center(
              child: Icon(
                icon,
                size: 42,
                color: Colors.green.shade700,
              ),
            ),
    );
  }

  // BUILD SCREEN
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Find Equipment',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // SEARCH BAR
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText:
                          'Search Tractor, Seed Drill...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onSubmitted: (_) => searchEquipment(),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: searchEquipment,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                  ),
                  child: const Icon(Icons.search),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // EQUIPMENT LIST
            Expanded(
              child: FutureBuilder<List>(
                future: equipment,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return ListView(
                      physics:
                          const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 100),
                        const Icon(
                          Icons.error_outline,
                          size: 55,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            'Failed to load equipment',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              '${snapshot.error}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        Center(
                          child: ElevatedButton(
                            onPressed: searchEquipment,
                            child: const Text('Try Again'),
                          ),
                        ),
                      ],
                    );
                  }

                  final items = snapshot.data ?? [];

                  if (items.isEmpty) {
                    return ListView(
                      physics:
                          const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 120),
                        Icon(
                          Icons.agriculture_outlined,
                          size: 60,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Center(
                          child: Text(
                            'No equipment found.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: refreshEquipment,
                    child: ListView.builder(
                      physics:
                          const AlwaysScrollableScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item =
                            Map<String, dynamic>.from(
                          items[index],
                        );

                        final name =
                            item['name']?.toString() ??
                                'Equipment';

                        final type =
                            item['type']?.toString() ?? 'N/A';

                        final owner =
                            item['owner_name']?.toString() ??
                                'N/A';

                        final phone =
                            item['phone']?.toString() ??
                                item['owner_phone']?.toString() ??
                                '';

                        final location =
                            item['location']?.toString() ??
                                'N/A';

                        final availability =
                            item['availability']?.toString() ??
                                item['status']?.toString() ??
                                'Available';

                        return Card(
                          margin: const EdgeInsets.only(
                            bottom: 14,
                          ),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                          child: InkWell(
                            borderRadius:
                                BorderRadius.circular(14),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      EquipmentDetailsScreen(
                                    equipment: item,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding:
                                  const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  equipmentImage(item),
                                  const SizedBox(width: 14),

                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight:
                                                FontWeight.bold,
                                          ),
                                        ),

                                        const SizedBox(height: 8),

                                        Text('Type: $type'),

                                        const SizedBox(height: 5),

                                        Text(
                                          'Owner: $owner',
                                          style: TextStyle(
                                            color: Colors
                                                .grey.shade600,
                                          ),
                                        ),

                                        if (phone.isNotEmpty) ...[
                                          const SizedBox(height: 5),
                                          Text(
                                            'Phone: $phone',
                                            style: TextStyle(
                                              color: Colors
                                                  .grey.shade600,
                                            ),
                                          ),
                                        ],

                                        const SizedBox(height: 5),

                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.location_on,
                                              size: 17,
                                              color: Colors
                                                  .grey.shade600,
                                            ),
                                            const SizedBox(width: 3),
                                            Expanded(
                                              child: Text(location),
                                            ),
                                          ],
                                        ),

                                        const SizedBox(height: 8),

                                        Text(
                                          priceText(item),
                                          style: const TextStyle(
                                            fontWeight:
                                                FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),

                                        const SizedBox(height: 8),

                                        Container(
                                          padding:
                                              const EdgeInsets
                                                  .symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: availability
                                                    .toLowerCase()
                                                    .contains('available')
                                                ? Colors.green
                                                    .shade100
                                                : Colors.orange
                                                    .shade100,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    20),
                                          ),
                                          child: Text(
                                            availability,
                                            style: TextStyle(
                                              color: availability
                                                      .toLowerCase()
                                                      .contains(
                                                          'available')
                                                  ? Colors.green
                                                      .shade700
                                                  : Colors.orange
                                                      .shade800,
                                              fontWeight:
                                                  FontWeight.w600,
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 6),

                                        Align(
                                          alignment:
                                              Alignment.centerRight,
                                          child: Icon(
                                            Icons
                                                .arrow_forward_ios,
                                            size: 15,
                                            color: Colors
                                                .grey.shade500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}
