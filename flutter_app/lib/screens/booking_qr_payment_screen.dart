import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/api_service.dart';

class BookingQrPaymentScreen extends StatefulWidget {
  final String bookingId;

  const BookingQrPaymentScreen({
    super.key,
    required this.bookingId,
  });

  @override
  State<BookingQrPaymentScreen> createState() =>
      _BookingQrPaymentScreenState();
}

class _BookingQrPaymentScreenState extends State<BookingQrPaymentScreen> {
  final referenceController = TextEditingController();

  late Future<Map<String, dynamic>> _qrFuture;
  String? selectedMethod;
  bool isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _qrFuture = ApiService.getBookingPaymentQr(widget.bookingId);
  }

  void _copyValue(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard')),
    );
  }

  Future<void> _submitPaid(String defaultMethod) async {
    setState(() => isSubmitting = true);

    try {
      final result = await ApiService.submitBookingPayment(
        widget.bookingId,
        paymentMethod: selectedMethod ?? defaultMethod,
        reference: referenceController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ??
                'Payment submitted. Waiting for owner confirmation.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  Widget _copyRow(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.copy, size: 18),
        onPressed: () => _copyValue(label, value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pay Equipment Owner'),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _qrFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.qr_code_2, size: 54, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _qrFuture =
                              ApiService.getBookingPaymentQr(widget.bookingId);
                        });
                      },
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data!;
          final recipient =
              Map<String, dynamic>.from(data['recipient'] as Map? ?? {});
          final qrPayload = data['qr_payload']?.toString() ?? '';
          final amount = data['amount'] ?? 0;
          final equipmentName = data['equipment_name']?.toString() ?? 'Equipment';
          final preferredMethod =
              (recipient['preferred_method']?.toString() ?? 'esewa')
                  .toLowerCase();
          final methodItems = <DropdownMenuItem<String>>[];
          if ((recipient['esewa_id']?.toString().trim() ?? '').isNotEmpty) {
            methodItems.add(const DropdownMenuItem(value: 'esewa', child: Text('eSewa')));
          }
          if ((recipient['khalti_id']?.toString().trim() ?? '').isNotEmpty) {
            methodItems.add(const DropdownMenuItem(value: 'khalti', child: Text('Khalti')));
          }
          if ((recipient['fonepay_id']?.toString().trim() ?? '').isNotEmpty) {
            methodItems.add(const DropdownMenuItem(value: 'fonepay', child: Text('Fonepay')));
          }
          if ((recipient['bank_name']?.toString().trim() ?? '').isNotEmpty &&
              (recipient['bank_account_number']?.toString().trim() ?? '').isNotEmpty) {
            methodItems.add(const DropdownMenuItem(value: 'bank', child: Text('Bank Transfer')));
          }
          methodItems.add(const DropdownMenuItem(value: 'cash', child: Text('Cash')));
          final validValues = methodItems.map((m) => m.value!).toSet();
          final currentMethod = selectedMethod != null && validValues.contains(selectedMethod)
              ? selectedMethod!
              : (validValues.contains(preferredMethod) ? preferredMethod : methodItems.first.value!);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipmentName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Amount to Pay: Rs. $amount',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Krishi Sathi Commission: 0% (Direct payment to equipment owner)',
                      style: TextStyle(fontSize: 12, color: Colors.green),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (qrPayload.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text(
                          'Manual Payment QR (Direct to Owner)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Contains Krishi Sathi payment reference JSON. Use the account details below to pay via your wallet/bank app, then submit your reference.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 12),
                        QrImageView(
                          data: qrPayload,
                          version: QrVersions.auto,
                          size: 220,
                          backgroundColor: Colors.white,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Recipient: ${recipient['account_holder_name'] ?? 'Owner'}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Owner Payment Details',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Divider(),
                      _copyRow(
                        'Account Holder',
                        recipient['account_holder_name']?.toString(),
                      ),
                      _copyRow('eSewa ID', recipient['esewa_id']?.toString()),
                      _copyRow('Khalti ID', recipient['khalti_id']?.toString()),
                      _copyRow('Fonepay ID', recipient['fonepay_id']?.toString()),
                      _copyRow('Bank Name', recipient['bank_name']?.toString()),
                      _copyRow(
                        'Account Number',
                        recipient['bank_account_number']?.toString(),
                      ),
                      _copyRow('Branch', recipient['bank_branch']?.toString()),
                      if (recipient['payment_instructions'] != null &&
                          recipient['payment_instructions']
                              .toString()
                              .trim()
                              .isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Note: ${recipient['payment_instructions']}',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: currentMethod,
                decoration: const InputDecoration(
                  labelText: 'Method Used',
                ),
                items: methodItems,
                onChanged: isSubmitting
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => selectedMethod = val);
                        }
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: referenceController,
                decoration: const InputDecoration(
                  labelText: 'Transaction Reference / Remarks (Optional)',
                  hintText: 'e.g. eSewa / Khalti / Bank ref code',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed:
                    isSubmitting ? null : () => _submitPaid(preferredMethod),
                icon: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle),
                label: Text(
                  isSubmitting
                      ? 'SUBMITTING...'
                      : 'I HAVE PAID (NOTIFY OWNER)',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    referenceController.dispose();
    super.dispose();
  }
}
