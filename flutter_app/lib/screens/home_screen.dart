import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import '../utils/app_locale.dart';
import '../utils/nepal_context.dart';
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

  Widget equipmentIconBox(String? type, {String? imagePath, double size = 34}) {
    final cleanImg = (imagePath ?? '').trim();
    if (cleanImg.isNotEmpty && cleanImg != 'null') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          ApiService.imageUrl(cleanImg),
          width: 78,
          height: 78,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: Brand.softGreen,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Brand.borderColor),
            ),
            child: Icon(equipmentIcon(type), size: size, color: Brand.primaryGreen),
          ),
        ),
      );
    }
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        color: Brand.softGreen,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Brand.borderColor),
      ),
      child: Icon(
        equipmentIcon(type),
        size: size,
        color: Brand.primaryGreen,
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

    final priceHour = item['price_per_hour']?.toString() ?? '0';
    final priceDay = item['price_per_day']?.toString() ?? '0';
    final imagePath = (item['image_url'] ?? item['image_path'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Brand.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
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
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // PHOTO (with clean icon fallback)
              equipmentIconBox(type, imagePath: imagePath),

              const SizedBox(width: 14),

              // DETAILS
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Brand.textPrimary,
                      ),
                    ),

                    const SizedBox(height: 2),

                    if (type.isNotEmpty)
                      Text(
                        AppLocale.categoryLabel(type),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Brand.earthBrown,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                    const SizedBox(height: 3),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: Brand.textSecondary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Brand.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (showDaily && priceDay != '0')
                          Text(
                            '${NepalContext.formatNpr(priceDay)} / ${AppLocale.t('day', 'दिन')}',
                            style: const TextStyle(
                              color: Brand.primaryGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        if (showHourly && priceHour != '0')
                          Text(
                            '${NepalContext.formatNpr(priceHour)} / ${AppLocale.t('hr', 'घण्टा')}',
                            style: const TextStyle(
                              color: Brand.textSecondary,
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        if (item['_distanceKm'] != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Brand.himalayanBlueSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${(item['_distanceKm'] as num).toStringAsFixed(1)} km',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Brand.himalayanBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              const Icon(
                Icons.chevron_right_rounded,
                color: Brand.textSecondary,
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
      borderRadius: BorderRadius.circular(12),
      onTap: () => openCategory(type),
      child: Container(
        width: 88,
        height: 108,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Brand.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Brand.borderColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Brand.softGreen,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                equipmentIcon(type),
                size: 24,
                color: Brand.primaryGreen,
              ),
            ),

            const SizedBox(height: 7),

            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Brand.textPrimary,
              ),
            ),

            const SizedBox(height: 2),

            Text(
              AppLocale.t('$count listed', '$count वटा'),
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                color: Brand.textSecondary,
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
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: AppLocale.notifier,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Brand.warmBackground,

        appBar: AppBar(
          elevation: 0,
          backgroundColor: Brand.primaryGreen,
          foregroundColor: Brand.white,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(3),
            child: ColoredBox(color: Brand.accentOrange, child: SizedBox(height: 3, width: double.infinity)),
          ),
          actions: [
            TextButton(
              onPressed: AppLocale.toggle,
              style: TextButton.styleFrom(
                foregroundColor: Brand.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(
                AppLocale.isNepali ? 'EN' : 'नेपाली',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Brand.white,
                  borderRadius: BorderRadius.circular(9),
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
                    Brand.nepaliName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Brand.white,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    Brand.appName,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFDCEFD8),
                      height: 1.2,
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

                Text(
                  AppLocale.farmerGreeting(ApiService.name),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Brand.textPrimary,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  AppLocale.farmerSubtitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: Brand.textSecondary,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 16),

                // ==================================================
                // SEARCH
                // ==================================================

                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: openAllEquipment,

                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: Brand.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Brand.borderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          color: Brand.primaryGreen,
                          size: 23,
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            AppLocale.searchHint,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Brand.textSecondary,
                            ),
                          ),
                        ),

                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: Brand.earthBrown,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // ==================================================
                // CATEGORY TITLE
                // ==================================================

                Text(
                  AppLocale.categoriesTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Brand.textPrimary,
                  ),
                ),

                const SizedBox(height: 10),

                // ==================================================
                // CATEGORIES
                // ==================================================

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      categoryCard(
                        title: AppLocale.categoryLabel('Tractor'),
                        type: 'Tractor',
                        count: categoryCount(items, 'Tractor'),
                      ),
                      const SizedBox(width: 9),
                      categoryCard(
                        title: AppLocale.categoryLabel('Tiller'),
                        type: 'Tiller',
                        count: categoryCount(items, 'Tiller'),
                      ),
                      const SizedBox(width: 9),
                      categoryCard(
                        title: AppLocale.categoryLabel('Water Pump'),
                        type: 'Water Pump',
                        count: categoryCount(items, 'Water Pump'),
                      ),
                      const SizedBox(width: 9),
                      categoryCard(
                        title: AppLocale.categoryLabel('Harvester'),
                        type: 'Harvester',
                        count: categoryCount(items, 'Harvester'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ==================================================
                // AVAILABLE EQUIPMENT TITLE
                // ==================================================

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocale.availableTitle,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Brand.textPrimary,
                      ),
                    ),

                    if (items.isNotEmpty)
                      Text(
                        AppLocale.t('${items.length} total', '${items.length} वटा'),
                        style: const TextStyle(
                          color: Brand.primaryGreen,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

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
                      child: Text(AppLocale.viewAll),
                    ),
                  ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
      ),
    );
  }
}