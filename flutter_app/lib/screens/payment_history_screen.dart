import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils/nepal_context.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  late Future<List<dynamic>> _paymentsFuture;

  @override
  void initState() {
    super.initState();
    _paymentsFuture = ApiService.myPayments();
  }

  Future<void> _refresh() async {
    final req = ApiService.myPayments();
    setState(() => _paymentsFuture = req);
    try {
      await req;
    } catch (_) {}
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'paid':
        return Colors.green;
      case 'submitted':
      case 'awaiting_payment':
      case 'pending':
        return Colors.orange;
      case 'rejected':
      case 'failed':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
  }

  String _shortRef(dynamic value) {
    final s = (value ?? '').toString();
    if (s.isEmpty) return '—';
    return s.length > 8 ? '${s.substring(0, 8)}...' : s;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment History'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _paymentsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load payment history:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _refresh,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final payments = snapshot.data ?? [];
          if (payments.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Icon(Icons.payments_outlined, size: 58, color: Colors.grey),
                  SizedBox(height: 12),
                  Center(
                    child: Text(
                      'No payments recorded yet.',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Direct owner payments (0% commission) will appear here.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: payments.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.verified, color: Colors.green, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '0% Krishi Sathi Commission — Direct NPR payments between farmers and equipment owners.',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final p = Map<String, dynamic>.from(payments[index - 1] as Map);
                final status = (p['status'] ?? 'unknown').toString();
                final color = _statusColor(status);
                final equipmentName = (p['equipment_name'] ?? 'Equipment').toString();
                final bookingRef = _shortRef(p['booking_id']);
                final method = (p['provider'] ?? 'owner_qr').toString().toUpperCase();
                final txRef = (p['farmer_reference'] ?? p['transaction_id'] ?? '').toString().trim();
                final amountStr = NepalContext.formatNpr(p['amount'], usePrefixRs: false);
                final dateStr = NepalContext.formatKathmanduDateTime(p['created_at']);
                final direction = (p['direction'] ?? 'outgoing').toString();
                final counterparty = (p['counterparty_name'] ?? '').toString();
                final rejectionReason = (p['rejection_reason'] ?? '').toString().trim();

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                equipmentName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status.replaceAll('_', ' ').toUpperCase(),
                                style: TextStyle(
                                  color: color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              amountStr,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: direction == 'incoming'
                                    ? Colors.green.shade800
                                    : Colors.black87,
                              ),
                            ),
                            Text(
                              direction == 'incoming' ? 'RECEIVED' : 'PAID / SENT',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Text('Booking Ref: $bookingRef'),
                        Text('Method: $method • Commission: NPR 0'),
                        if (counterparty.isNotEmpty)
                          Text(direction == 'incoming'
                              ? 'From Farmer: $counterparty'
                              : 'To Owner: $counterparty'),
                        Text('Reference: ${txRef.isEmpty ? 'Not provided' : txRef}'),
                        Text(
                          'Date: $dateStr',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                        if (rejectionReason.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Reason: $rejectionReason',
                            style: const TextStyle(color: Colors.red, fontSize: 12),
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
