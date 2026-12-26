import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../utils/nepal_context.dart';
import '../equipment_image_gallery.dart';
import '../equipment_visual.dart';

class OwnerStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const OwnerStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color = Colors.green,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                Text(
                  value,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OwnerReviewSummarySection extends StatelessWidget {
  final Future<List> equipmentFuture;

  const OwnerReviewSummarySection({
    super.key,
    required this.equipmentFuture,
  });

  Future<Map<String, dynamic>> _loadStats(List items) async {
    int totalReviews = 0;
    double totalRating = 0;

    final futures = items.map((rawItem) async {
      final item = Map<String, dynamic>.from(rawItem as Map);
      final id = (item['id'] ?? item['equipment_id'])?.toString().trim();
      if (id == null || id.isEmpty) return null;

      try {
        final reviews = await ApiService.reviews(id);
        double itemTotal = 0;
        for (final review in reviews) {
          itemTotal += double.tryParse(review['rating']?.toString() ?? '') ?? 0;
        }
        totalReviews += reviews.length;
        totalRating += itemTotal;
        return <String, dynamic>{
          'id': id,
          'name': item['name']?.toString() ?? 'Equipment',
          'count': reviews.length,
          'average': reviews.isEmpty ? 0.0 : itemTotal / reviews.length,
        };
      } catch (_) {
        return <String, dynamic>{
          'id': id,
          'name': item['name']?.toString() ?? 'Equipment',
          'count': 0,
          'average': 0.0,
          'failed': true,
        };
      }
    }).toList();

    final results = (await Future.wait(futures))
        .whereType<Map<String, dynamic>>()
        .toList();

    return {
      'totalReviews': totalReviews,
      'averageRating': totalReviews == 0 ? 0.0 : totalRating / totalReviews,
      'equipmentRatings': results,
    };
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List>(
      future: equipmentFuture,
      builder: (context, equipmentSnapshot) {
        if (equipmentSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (equipmentSnapshot.hasError) {
          return const Text('Unable to load review summary.');
        }
        final items = equipmentSnapshot.data ?? [];
        if (items.isEmpty) {
          return const Text('Add equipment to see reviews.');
        }

        return FutureBuilder<Map<String, dynamic>>(
          future: _loadStats(items),
          builder: (context, reviewSnapshot) {
            if (reviewSnapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (reviewSnapshot.hasError || !reviewSnapshot.hasData) {
              return const Text('Review summary is unavailable.');
            }
            final stats = reviewSnapshot.data!;
            final totalReviews = stats['totalReviews'] as int;
            final averageRating = stats['averageRating'] as double;
            final ratings =
                stats['equipmentRatings'] as List<Map<String, dynamic>>;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OwnerStatCard(
                        title: 'Total Reviews',
                        value: '$totalReviews',
                        icon: Icons.rate_review,
                        color: Colors.orange.shade800,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OwnerStatCard(
                        title: 'Avg Rating',
                        value: totalReviews == 0
                            ? '0.0 / 5'
                            : '${averageRating.toStringAsFixed(1)} / 5',
                        icon: Icons.star,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Equipment Ratings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...ratings.map((rating) {
                  final count = rating['count'] as int;
                  final average = rating['average'] as double;
                  final failed = rating['failed'] == true;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE8F5E9),
                        child: Icon(Icons.agriculture, color: Colors.green),
                      ),
                      title: Text(
                        rating['name'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        failed
                            ? 'Reviews could not be loaded'
                            : count == 0
                                ? 'No reviews yet'
                                : '$count ${count == 1 ? 'review' : 'reviews'}',
                      ),
                      trailing: failed
                          ? const Icon(Icons.error_outline, color: Colors.red)
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star, color: Colors.amber),
                                const SizedBox(width: 4),
                                Text(
                                  count == 0 ? '—' : average.toStringAsFixed(1),
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }
}

class OwnerBookingRequestsSection extends StatelessWidget {
  final Future<List> bookingsFuture;

  const OwnerBookingRequestsSection({
    super.key,
    required this.bookingsFuture,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List>(
      future: bookingsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Text('Unable to load booking requests: ${snapshot.error}');
        }
        final requests = snapshot.data ?? [];
        if (requests.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text('No booking requests yet.'),
          );
        }

        final pending = requests
            .where((b) => (b['status'] ?? 'pending').toString().toLowerCase() == 'pending')
            .length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Booking Requests',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                if (pending > 0)
                  Chip(
                    label: Text('$pending Pending'),
                    backgroundColor: Colors.orange.shade100,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...requests.take(5).map((booking) {
              final status = (booking['status'] ?? 'pending').toString();
              final normalized = status.toLowerCase();
              final statusColor = normalized == 'confirmed' || normalized == 'completed'
                  ? Colors.green
                  : normalized == 'cancelled' || normalized == 'rejected'
                      ? Colors.red
                      : Colors.orange;

              final equipmentName = booking['equipment_name']?.toString() ?? 'Equipment';
              final farmerName = booking['farmer_name']?.toString() ?? 'Farmer';
              final startRaw = (booking['start_date'] ?? booking['start_at'] ?? '').toString();
              final endRaw = (booking['end_date'] ?? booking['end_at'] ?? '').toString();
              final rentalType = booking['rental_type']?.toString() ?? 'daily';
              final totalPrice = booking['total_price'];

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              equipmentName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Farmer: $farmerName'),
                      Text(
                        'Dates: ${NepalContext.formatKathmanduDate(startRaw)} → ${NepalContext.formatKathmanduDate(endRaw)}',
                      ),
                      Text('Rental type: $rentalType'),
                      if (totalPrice != null)
                        Text('Total: ${NepalContext.formatNpr(totalPrice, usePrefixRs: false)}'),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class OwnerEquipmentCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String rentalTypeLabel;
  final VoidCallback onTap;

  const OwnerEquipmentCard({
    super.key,
    required this.item,
    required this.rentalTypeLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final image = item['image_url']?.toString();
    final status = item['status']?.toString() ?? 'available';
    final isAvailable = status == 'available';
    final hourlyPrice = item['price_per_hour']?.toString() ?? '0';
    final dailyPrice = item['price_per_day']?.toString() ?? '0';
    final listingStatus = item['listing_status']?.toString();

    return _OwnerHoverCard(
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 82,
                    height: 82,
                    child: image != null && image.isNotEmpty
                        ? Image.network(
                            ApiService.imageUrl(image),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: Colors.green.shade50,
                              child: Icon(
                                equipmentIcon(item['type']?.toString()),
                                size: 38,
                                color: Colors.green,
                              ),
                            ),
                          )
                        : Container(
                            color: Colors.green.shade50,
                            child: Icon(
                              equipmentIcon(item['type']?.toString()),
                              size: 38,
                              color: Colors.green,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['name']?.toString() ?? 'Equipment',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text('Type: ${item['type'] ?? 'N/A'}'),
                      Text(
                        'Location: ${item['location'] ?? item['district'] ?? 'N/A'}',
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      if (rentalTypeLabel != 'Per Day Only')
                        Text(
                          '${NepalContext.formatNpr(hourlyPrice)} / hour',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      if (rentalTypeLabel != 'Hourly Only')
                        Text(
                          '${NepalContext.formatNpr(dailyPrice)} / day',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isAvailable
                                  ? Colors.green.shade100
                                  : Colors.red.shade100,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isAvailable ? 'Available' : 'Unavailable',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isAvailable ? Colors.green.shade800 : Colors.red,
                              ),
                            ),
                          ),
                          if (listingStatus != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: listingStatus == 'approved'
                                    ? Colors.blue.shade50
                                    : listingStatus == 'rejected'
                                        ? Colors.red.shade50
                                        : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                listingStatus.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: listingStatus == 'approved'
                                      ? Colors.blue.shade700
                                      : listingStatus == 'rejected'
                                          ? Colors.red.shade700
                                          : Colors.orange.shade800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void showOwnerEquipmentDetailsSheet({
  required BuildContext context,
  required Map<String, dynamic> item,
  required String rentalTypeLabel,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
  required VoidCallback onManagePhotos,
}) {
  Widget detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: Colors.green.shade700),
          const SizedBox(width: 10),
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.grey),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  final status = item['status']?.toString() ?? 'available';
  final images = (item['images'] as List?) ?? [];

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 45,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            EquipmentImageGallery(
              images: images,
              fallbackImageUrl: item['image_url']?.toString(),
              equipmentType: item['type']?.toString(),
              height: 200,
            ),
            const SizedBox(height: 14),
            Text(
              item['name']?.toString() ?? 'Equipment',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              'Category: ${item['type'] ?? 'N/A'}',
              style: const TextStyle(fontSize: 14, color: Colors.green),
            ),
            const Divider(height: 22),
            detailRow(Icons.business, 'Brand', item['brand']?.toString() ?? 'N/A'),
            detailRow(Icons.settings, 'Model', item['model']?.toString() ?? 'N/A'),
            detailRow(Icons.confirmation_number, 'Number Plate', item['number_plate']?.toString() ?? 'N/A'),
            detailRow(Icons.factory, 'Mfg. Year', item['manufacturing_year']?.toString() ?? 'N/A'),
            detailRow(Icons.verified, 'Condition', item['equipment_condition']?.toString() ?? 'N/A'),
            detailRow(Icons.location_on, 'Location', item['location']?.toString() ?? 'N/A'),
            detailRow(Icons.currency_rupee, 'Hourly Rate', '${NepalContext.formatNpr(item['price_per_hour'])} / hour'),
            detailRow(Icons.currency_rupee, 'Daily Rate', '${NepalContext.formatNpr(item['price_per_day'])} / day'),
            detailRow(Icons.schedule, 'Rental Type', rentalTypeLabel),
            detailRow(
              status == 'available' ? Icons.check_circle : Icons.cancel,
              'Status',
              status == 'available' ? 'Available' : 'Unavailable',
            ),
            if ((item['description']?.toString() ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Description', style: TextStyle(fontWeight: FontWeight.bold)),
              Text(item['description'].toString()),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onEdit();
                  },
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onManagePhotos();
                  },
                  icon: const Icon(Icons.photo_library, size: 18),
                  label: const Text('Photos'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onDelete();
                  },
                  icon: const Icon(Icons.delete, size: 18),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _OwnerHoverCard extends StatefulWidget {
  final Widget child;
  const _OwnerHoverCard({required this.child});

  @override
  State<_OwnerHoverCard> createState() => _OwnerHoverCardState();
}

class _OwnerHoverCardState extends State<_OwnerHoverCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovering ? -3 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: _hovering
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: widget.child,
      ),
    );
  }
}
