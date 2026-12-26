import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import 'equipment_details_screen.dart';
import 'find_equipment_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List> equipment;

  @override
  void initState() {
    super.initState();
    equipment = _loadNearbyEquipment();
  }

  // Fetch equipment and sort it by distance from the farmer's current location.
  // If GPS is unavailable or permission is denied, show the normal equipment list.
  Future<List> _loadNearbyEquipment() async {
    final items = await ApiService.equipment();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return items;

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return items;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final sortedItems = items.map((item) {
        final equipmentItem = Map<String, dynamic>.from(item as Map);
        final latitude = double.tryParse(
          (equipmentItem['latitude'] ?? '').toString(),
        );
        final longitude = double.tryParse(
          (equipmentItem['longitude'] ?? '').toString(),
        );

        if (latitude == null ||
            longitude == null ||
            !latitude.isFinite ||
            !longitude.isFinite) {
          equipmentItem['_distanceKm'] = null;
        } else {
          final distanceMeters = Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            latitude,
            longitude,
          );
          equipmentItem['_distanceKm'] = distanceMeters / 1000;
        }

        return equipmentItem;
      }).toList();

      sortedItems.sort((a, b) {
        final distanceA = a['_distanceKm'] as double?;
        final distanceB = b['_distanceKm'] as double?;

        if (distanceA == null && distanceB == null) return 0;
        if (distanceA == null) return 1;
        if (distanceB == null) return -1;
        return distanceA.compareTo(distanceB);
      });

      return sortedItems;
    } catch (error) {
      debugPrint('Location sorting unavailable: $error');
      return items;
    }
  }

  // ============================================================
  // EQUIPMENT ICON
  // ============================================================

  IconData equipmentIcon(String? type) {
    final t = (type ?? '').toLowerCase().trim();

    if (t.contains('tractor')) {
      return Icons.agriculture;
    }

    if (t.contains('tiller') || t.contains('cultivator')) {
      return Icons.grass;
    }

    if (t.contains('harvester')) {
      return Icons.agriculture;
    }

    if (t.contains('pump') ||
        t.contains('water') ||
        t.contains('irrigation')) {
      return Icons.water_drop;
    }

    if (t.contains('sprayer')) {
      return Icons.water_drop;
    }

    if (t.contains('plough') || t.contains('plow')) {
      return Icons.agriculture;
    }

    if (t.contains('seeder') || t.contains('planter')) {
      return Icons.grass;
    }

    // Unknown equipment
    return Icons.build;
  }

  // ============================================================
  // EQUIPMENT ICON CONTAINER
  // ============================================================

  Widget equipmentIconBox(String? type, {double size = 36}) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.green.shade100,
        ),
      ),
      child: Icon(
        equipmentIcon(type),
        size: size,
        color: Colors.green.shade700,
      ),
    );
  }

  // ============================================================
  // OPEN ALL EQUIPMENT
  // ============================================================

  void openAllEquipment() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FindEquipmentScreen(),
      ),
    );
  }

  // ============================================================
  // OPEN CATEGORY
  // ============================================================

  void openCategory(String category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FindEquipmentScreen(
          initialSearch: category,
        ),
      ),
    );
  }

  // ============================================================
  // CATEGORY COUNT
  // ============================================================

  int categoryCount(List items, String category) {
    return items.where((item) {
      final type =
          (item['type'] ?? '').toString().toLowerCase();

      switch (category) {
        case 'Tractor':
          return type.contains('tractor');

        case 'Tiller':
          return type.contains('tiller') ||
              type.contains('cultivator');

        case 'Water Pump':
          return type.contains('pump') ||
              type.contains('water') ||
              type.contains('irrigation');

        case 'Harvester':
          return type.contains('harvester');

        default:
          return false;
      }
    }).length;
  }

  // ============================================================
  // EQUIPMENT CARD
  // ============================================================

  Widget equipmentCard(dynamic item) {
    final name =
        item['name']?.toString() ?? 'Equipment';

    final type =
        item['type']?.toString() ?? '';

    final location =
        item['location']?.toString() ??
            'Location not available';

    final rentalType =
        (item['rental_type'] ?? 'both').toString().toLowerCase().trim();
    final showHourly =
        rentalType == 'hourly' || rentalType == 'hourly only' || rentalType == 'both';
    final showDaily =
        rentalType == 'daily' || rentalType == 'per day only' || rentalType == 'both';

    final priceHour =
        item['price_per_hour']?.toString() ?? '0';

    final priceDay =
        item['price_per_day']?.toString() ?? '0';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1.5,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EquipmentDetailsScreen(
                equipment: item,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              // ICON
              equipmentIconBox(type),

              const SizedBox(width: 14),

              // DETAILS
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    if (type.isNotEmpty)
                      Text(
                        type,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),

                    const SizedBox(height: 4),

                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow:
                                TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color:
                                  Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (item['_distanceKm'] != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${(item['_distanceKm'] as num).toStringAsFixed(1)} km away',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],

                    const SizedBox(height: 6),

                    // PRICE PER HOUR
                    if (showHourly && priceHour != '0')
                      Text(
                        'Rs. $priceHour / hour',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),

                    // PRICE PER DAY
                    if (showDaily && priceDay != '0')
                      Text(
                        'Rs. $priceDay / day',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              const Icon(
                Icons.chevron_right,
                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CATEGORY CARD
  // ============================================================

  Widget categoryCard({
    required String title,
    required String type,
    required int count,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => openCategory(type),
      child: Container(
        width: 82,
        padding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 5,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.grey.shade200,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                equipmentIcon(type),
                size: 28,
                color: Colors.green.shade700,
              ),
            ),

            const SizedBox(height: 7),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 2),

            Text(
              '$count available',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.surfaceTint,

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Brand.primaryGreen,
        foregroundColor: Brand.white,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Brand.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Image.asset(
                Brand.logoTransparent,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.agriculture_rounded,
                  size: 20,
                  color: Brand.primaryGreen,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Brand.appName,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Brand.white,
                  ),
                ),
                Text(
                  Brand.nepaliName,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Brand.accentOrange,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),

      body: FutureBuilder<List>(
        future: equipment,
        builder: (context, snapshot) {
          // ======================================================
          // LOADING
          // ======================================================

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // ======================================================
          // ERROR
          // ======================================================

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 55,
                      color: Colors.red.shade400,
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Unable to load equipment',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 18),

                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          equipment =
                              _loadNearbyEquipment();
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final items = snapshot.data ?? [];

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                equipment =
                    _loadNearbyEquipment();
              });

              await equipment;
            },

            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                // ==================================================
                // WELCOME
                // ==================================================

                const Text(
                  'Hello, Farmer 👋',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  'Find agricultural equipment near you.',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 20),

                // ==================================================
                // SEARCH
                // ==================================================

                InkWell(
                  borderRadius:
                      BorderRadius.circular(16),
                  onTap: openAllEquipment,

                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search,
                          color: Colors.green.shade700,
                          size: 27,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'Search agricultural equipment',
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),

                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ==================================================
                // CATEGORY TITLE
                // ==================================================

                const Text(
                  'Equipment Categories',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 13),

                // ==================================================
                // CATEGORIES
                // ==================================================

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      categoryCard(
                        title: 'Tractor',
                        type: 'Tractor',
                        count: categoryCount(
                          items,
                          'Tractor',
                        ),
                      ),

                      const SizedBox(width: 10),

                      categoryCard(
                        title: 'Tiller',
                        type: 'Tiller',
                        count: categoryCount(
                          items,
                          'Tiller',
                        ),
                      ),

                      const SizedBox(width: 10),

                      categoryCard(
                        title: 'Water Pump',
                        type: 'Water Pump',
                        count: categoryCount(
                          items,
                          'Water Pump',
                        ),
                      ),

                      const SizedBox(width: 10),

                      categoryCard(
                        title: 'Harvester',
                        type: 'Harvester',
                        count: categoryCount(
                          items,
                          'Harvester',
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ==================================================
                // AVAILABLE EQUIPMENT TITLE
                // ==================================================

                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Available Equipment',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    if (items.isNotEmpty)
                      Text(
                        '${items.length} total',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 13),

                // ==================================================
                // NO EQUIPMENT
                // ==================================================

                if (items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.agriculture_outlined,
                          size: 50,
                          color: Colors.grey.shade400,
                        ),

                        const SizedBox(height: 10),

                        const Text(
                          'No equipment available',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                // ==================================================
                // EQUIPMENT LIST
                // ==================================================

                ...items
                    .take(5)
                    .map(
                      (item) => equipmentCard(item),
                    ),

                // ==================================================
                // VIEW ALL
                // ==================================================

                if (items.length > 5)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: openAllEquipment,
                      child: const Text(
                        'View All Equipment',
                      ),
                    ),
                  ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}