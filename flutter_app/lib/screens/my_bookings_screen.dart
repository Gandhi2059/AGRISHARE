import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'booking_location_viewer_screen.dart';
import 'booking_qr_payment_screen.dart';
import 'complaints_screen.dart';
import 'payment_history_screen.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() =>
      _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  late Future<List> bookings;

  @override
  void initState() {
    super.initState();
    loadBookings();
  }

  void loadBookings() {
    bookings = ApiService.myBookings();
  }

  Future<void> refreshBookings() async {
    setState(() {
      loadBookings();
    });
    await bookings;
  }

  String formatDate(dynamic date) {
    if (date == null) return '';

    try {
      final parsedDate =
          DateTime.parse(date.toString()).toLocal();

      const months = [
        'Jan', 'Feb', 'Mar', 'Apr',
        'May', 'Jun', 'Jul', 'Aug',
        'Sep', 'Oct', 'Nov', 'Dec',
      ];

      return '${months[parsedDate.month - 1]} '
          '${parsedDate.day}, ${parsedDate.year}';
    } catch (_) {
      return date.toString();
    }
  }

  IconData equipmentIcon(String? type) {
    final value = (type ?? '').toLowerCase();

    if (value.contains('water') ||
        value.contains('pump') ||
        value.contains('irrigation')) {
      return Icons.water_drop;
    }

    if (value.contains('tiller') ||
        value.contains('cultivator')) {
      return Icons.settings;
    }

    if (value.contains('sprayer')) {
      return Icons.water;
    }

    if (value.contains('seeder') ||
        value.contains('planter') ||
        value.contains('transplanter')) {
      return Icons.grass;
    }

    return Icons.agriculture;
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.green;
      case 'confirmed':
        return Colors.blue;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget statusWidget(String status) {
    final color = statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  // =====================================================
  // REVIEW DIALOG
  // =====================================================

  Future<void> showReviewDialog(Map booking) async {
    int selectedRating = 5;
    bool submitting = false;

    final commentController = TextEditingController();

    final bookingId = booking['id']?.toString() ?? '';
    final equipmentId = booking['equipment_id']?.toString() ?? '';

    if (bookingId.isEmpty || equipmentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Booking information is missing.'),
        ),
      );
      commentController.dispose();
      return;
    }

    // Capture these before opening the dialog.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Rate & Review'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('How was your experience?'),
                  const SizedBox(height: 15),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starNumber = index + 1;

                      return IconButton(
                        onPressed: submitting
                            ? null
                            : () {
                                setDialogState(() {
                                  selectedRating = starNumber;
                                });
                              },
                        icon: Icon(
                          starNumber <= selectedRating
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                          size: 32,
                        ),
                      );
                    }),
                  ),

                  Text(
                    '$selectedRating out of 5 stars',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 15),

                  TextField(
                    controller: commentController,
                    maxLength: 500,
                    maxLines: 4,
                    enabled: !submitting,
                    decoration: const InputDecoration(
                      hintText: 'Write your review...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),

              actions: [
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('CANCEL'),
                ),

                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          setDialogState(() {
                            submitting = true;
                          });

                          try {
                            final result =
                                await ApiService.addReview(
                              bookingId: bookingId,
                              equipmentId: equipmentId,
                              rating: selectedRating,
                              comment:
                                  commentController.text.trim(),
                            );

                            if (!mounted ||
                                !navigator.mounted ||
                                !messenger.mounted ||
                                !dialogContext.mounted) {
                              return;
                            }

                            if (result['message'] ==
                                'Review submitted successfully') {
                              navigator.pop();

                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Review submitted successfully!',
                                  ),
                                ),
                              );
                            } else {
                              setDialogState(() {
                                submitting = false;
                              });

                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    result['message'] ??
                                        'Failed to submit review',
                                  ),
                                ),
                              );
                            }
                          } catch (error) {
                            if (!mounted ||
                                !messenger.mounted ||
                                !dialogContext.mounted) {
                              return;
                            }

                            setDialogState(() {
                              submitting = false;
                            });

                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('Error: $error'),
                              ),
                            );
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('SUBMIT REVIEW'),
                ),
              ],
            );
          },
        );
      },
    );

    commentController.dispose();
  }

  // =====================================================
  // BUILD UI
  // =====================================================
    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
        actions: [
          IconButton(
            tooltip: 'Payment History',
            icon: const Icon(Icons.receipt_long),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PaymentHistoryScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: refreshBookings,
          ),
        ],
      ),

      body: FutureBuilder<List>(
        future: bookings,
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
                  Text('${snapshot.error}'),
                  ElevatedButton(
                    onPressed: refreshBookings,
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            );
          }

          final bookingList = snapshot.data ?? [];

          if (bookingList.isEmpty) {
            return RefreshIndicator(
              onRefresh: refreshBookings,
              child: ListView(
                physics:
                    const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Center(
                    child: Text('No bookings found.'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: refreshBookings,
            child: ListView.builder(
              physics:
                  const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: bookingList.length,

              itemBuilder: (context, index) {
                final booking = bookingList[index];

                final equipmentName =
                    booking['equipment_name']?.toString() ??
                        'Equipment';

                final status =
                    booking['status']?.toString() ??
                        'pending';

                final isCompleted =
                    status.toLowerCase() == 'completed';
                final isPending =
                    status.toLowerCase() == 'pending';
                final bookingId = booking['id']?.toString() ?? '';
                final rentalType =
                    booking['rental_type']?.toString() ?? 'daily';
                final paymentStatus =
                    booking['payment_status']?.toString() ?? 'unpaid';
                final ownerPhone = booking['owner_phone']?.toString() ?? '';

                final startDate =
                    formatDate(booking['start_date'] ?? booking['start_at']);

                final endDate =
                    formatDate(booking['end_date'] ?? booking['end_at']);

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),

                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 55,
                              height: 55,
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius:
                                    BorderRadius.circular(12),
                              ),
                              child: Icon(
                                equipmentIcon(
                                  booking['equipment_type']
                                      ?.toString(),
                                ),
                                size: 30,
                                color: Colors.green.shade700,
                              ),
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Text(
                                equipmentName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),

                            statusWidget(status),
                          ],
                        ),

                        const Divider(height: 25),

                        Row(
                          children: [
                            const Icon(
                              Icons.date_range,
                              size: 18,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '$startDate → $endDate',
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        Row(
                          children: [
                            const Icon(
                              Icons.payments,
                              size: 18,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Rs. ${booking['total_price']} ($rentalType • $paymentStatus)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),

                        if (ownerPhone.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.phone,
                                size: 18,
                                color: Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text('Owner phone: $ownerPhone'),
                            ],
                          ),
                        ],

                        if (status.toLowerCase() == 'confirmed' &&
                            (paymentStatus == 'unpaid' ||
                                paymentStatus == 'failed') &&
                            bookingId.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final paid = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BookingQrPaymentScreen(
                                      bookingId: bookingId,
                                    ),
                                  ),
                                );
                                if (paid == true && mounted) {
                                  await refreshBookings();
                                }
                              },
                              icon: const Icon(Icons.qr_code_2),
                              label: const Text('PAY VIA QR (0% FEE)'),
                            ),
                          ),
                        ] else if (paymentStatus == 'pending') ...[
                          const SizedBox(height: 10),
                          Text(
                            'Payment submitted — awaiting owner confirmation',
                            style: TextStyle(
                              color: Colors.orange.shade800,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ] else if (paymentStatus == 'paid') ...[
                          const SizedBox(height: 10),
                          Text(
                            'Payment confirmed by owner',
                            style: TextStyle(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],

                        if (isPending && bookingId.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await ApiService.cancelBooking(bookingId);
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Booking cancelled.'),
                                    ),
                                  );
                                  await refreshBookings();
                                } catch (e) {
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(content: Text('Failed: $e')),
                                  );
                                }
                              },
                              child: const Text('CANCEL BOOKING'),
                            ),
                          ),
                        ],

                        if (bookingId.isNotEmpty)
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 6,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BookingLocationViewerScreen(
                                        bookingId: bookingId,
                                        bookingStatus: status.toLowerCase(),
                                        isFarmer: true,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.location_on_outlined, size: 16),
                                label: const Text('Farm Location'),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ComplaintsScreen(
                                        bookingId: bookingId,
                                        equipmentId: booking['equipment_id']?.toString(),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.report_problem_outlined, size: 16),
                                label: const Text('Report Issue'),
                              ),
                            ],
                          ),

                        if (isCompleted) ...[
                          const SizedBox(height: 12),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                showReviewDialog(booking);
                              },
                              icon: const Icon(Icons.star),
                              label: const Text('RATE & REVIEW'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              ),
                            ),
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