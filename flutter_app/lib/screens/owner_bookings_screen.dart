import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'booking_location_viewer_screen.dart';
import 'owner_payment_details_screen.dart';

// =========================================================
// OWNER BOOKINGS SCREEN
// =========================================================

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({super.key});

  @override
  State<OwnerBookingsScreen> createState() =>
      _OwnerBookingsScreenState();
}

// =========================================================
// OWNER BOOKINGS STATE
// =========================================================

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  late Future<List> bookings;

  @override
  void initState() {
    super.initState();
    bookings = ApiService.ownerBookings();
  }

  // =====================================================
  // FORMAT DATE
  // =====================================================

  String formatDate(dynamic date) {
    if (date == null) {
      return '';
    }

    try {
      final parsedDate =
          DateTime.parse(date.toString()).toLocal();

      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];

      return '${months[parsedDate.month - 1]} '
          '${parsedDate.day}, '
          '${parsedDate.year}';
    } catch (e) {
      return date.toString();
    }
  }

  // =====================================================
  // RELOAD BOOKINGS
  // =====================================================

  void reload() {
    setState(() {
      bookings = ApiService.ownerBookings();
    });
  }

  // =====================================================
  // CHANGE BOOKING STATUS
  // =====================================================

  Future<void> change(String id, String status) async {
    try {
      final result = await ApiService.status(
        id,
        status,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? '',
            ),
          ),
        );

        reload();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
          ),
        );
      }
    }
  }

  // =====================================================
  // BUILD UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // -------------------------------------------------
      // APP BAR
      // -------------------------------------------------

      appBar: AppBar(
        title: const Text('Booking Requests'),
        actions: [
          IconButton(
            tooltip: 'Payment Details & QR',
            icon: const Icon(Icons.qr_code_2),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OwnerPaymentDetailsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: reload,
          ),
        ],
      ),

      // -------------------------------------------------
      // BOOKING REQUESTS
      // -------------------------------------------------

      body: FutureBuilder<List>(
        future: bookings,
        builder: (context, snapshot) {
          // Loading
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // Error
          if (snapshot.hasError) {
            return Center(
              child: Text(
                '${snapshot.error}',
              ),
            );
          }

          final bookingList = snapshot.data ?? [];

          // No booking requests
          if (bookingList.isEmpty) {
            return const Center(
              child: Text(
                'No booking requests.',
              ),
            );
          }

          // Booking list
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: bookingList.length,
            itemBuilder: (context, index) {
              final booking = bookingList[index];

              final startDate = formatDate(
                booking['start_date'] ?? booking['start_at'],
              );

              final endDate = formatDate(
                booking['end_date'] ?? booking['end_at'],
              );

              final status =
                  booking['status']?.toString() ?? 'pending';
              final bookingId = booking['id']?.toString() ?? '';
              final rentalType =
                  booking['rental_type']?.toString() ?? 'daily';
              final paymentStatus =
                  booking['payment_status']?.toString() ?? 'unpaid';
              final latestPayment = booking['latest_payment'] is Map
                  ? Map<String, dynamic>.from(booking['latest_payment'] as Map)
                  : null;
              final pendingPaymentId =
                  latestPayment != null &&
                          latestPayment['status']?.toString() == 'submitted'
                      ? latestPayment['id']?.toString() ?? ''
                      : '';

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      // =================================
                      // EQUIPMENT NAME
                      // =================================

                      Text(
                        booking['equipment_name'] ?? '',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      // =================================
                      // FARMER NAME
                      // =================================

                      Text(
                        'Farmer: '
                        '${booking['farmer_name'] ?? ''}',
                      ),

                      // =================================
                      // FARMER PHONE
                      // =================================

                      if (booking['farmer_phone'] != null &&
                          booking['farmer_phone']
                              .toString()
                              .isNotEmpty)
                        Text(
                          'Phone: '
                          '${booking['farmer_phone']}',
                        ),

                      const SizedBox(height: 4),

                      // =================================
                      // BOOKING DATES
                      // =================================

                      Text(
                        'Dates: '
                        '$startDate → $endDate',
                      ),

                      // =================================
                      // TOTAL PRICE
                      // =================================

                      Text(
                        'Total: '
                        'Rs. ${booking['total_price']}',
                      ),

                      // =================================
                      // STATUS & RENTAL DETAILS
                      // =================================

                      Text(
                        'Status: $status ($rentalType • $paymentStatus)',
                      ),

                      if (bookingId.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => BookingLocationViewerScreen(
                                    bookingId: bookingId,
                                    bookingStatus: status.toLowerCase(),
                                    isFarmer: false,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.location_on_outlined, size: 18),
                            label: const Text('View Shared Farm Location'),
                          ),
                        ),

                      const SizedBox(height: 8),

                      // =================================
                      // PENDING ACTION BUTTONS
                      // =================================

                      if (status == 'pending' && bookingId.isNotEmpty)
                        Row(
                          children: [
                            // CANCEL
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  change(
                                    bookingId,
                                    'cancelled',
                                  );
                                },
                                child: const Text(
                                  'CANCEL',
                                ),
                              ),
                            ),

                            const SizedBox(width: 8),

                            // CONFIRM
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  change(
                                    bookingId,
                                    'confirmed',
                                  );
                                },
                                child: const Text(
                                  'CONFIRM',
                                ),
                              ),
                            ),
                          ],
                        ),

                      // =================================
                      // COMPLETE BUTTON
                      // =================================

                      if (status == 'confirmed' && bookingId.isNotEmpty)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              change(
                                bookingId,
                                'completed',
                              );
                            },
                            child: const Text(
                              'COMPLETE',
                            ),
                          ),
                        ),

                      if (pendingPaymentId.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Payment Submitted by Farmer',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Method: ${(latestPayment!['provider'] ?? 'owner_qr').toString().toUpperCase()}'
                                '${latestPayment['farmer_reference'] != null ? ' • Ref: ${latestPayment['farmer_reference']}' : ''}',
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        try {
                                          await ApiService.confirmOwnerPayment(
                                            pendingPaymentId,
                                            action: 'reject',
                                          );
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            const SnackBar(
                                              content: Text('Payment rejected.'),
                                            ),
                                          );
                                          reload();
                                        } catch (e) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text('Failed: $e'),
                                            ),
                                          );
                                        }
                                      },
                                      child: const Text('REJECT'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        try {
                                          await ApiService.confirmOwnerPayment(
                                            pendingPaymentId,
                                            action: 'confirm',
                                          );
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Payment confirmed!',
                                              ),
                                            ),
                                          );
                                          reload();
                                        } catch (e) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text('Failed: $e'),
                                            ),
                                          );
                                        }
                                      },
                                      child: const Text(
                                        'CONFIRM PAYMENT',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}