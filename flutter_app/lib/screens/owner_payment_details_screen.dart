import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/api_service.dart';

class OwnerPaymentDetailsScreen extends StatefulWidget {
  const OwnerPaymentDetailsScreen({super.key});

  @override
  State<OwnerPaymentDetailsScreen> createState() =>
      _OwnerPaymentDetailsScreenState();
}

class _OwnerPaymentDetailsScreenState extends State<OwnerPaymentDetailsScreen> {
  final _formKey = GlobalKey<FormState>();

  final accountHolderController = TextEditingController();
  final esewaController = TextEditingController();
  final khaltiController = TextEditingController();
  final fonepayController = TextEditingController();
  final bankNameController = TextEditingController();
  final bankAccountController = TextEditingController();
  final bankBranchController = TextEditingController();
  final instructionsController = TextEditingController();

  String preferredMethod = 'esewa';
  String? previewQrPayload;
  bool isLoading = true;
  bool isSaving = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    _loadPaymentDetails();
  }

  Future<void> _loadPaymentDetails() async {
    setState(() {
      isLoading = true;
      loadError = null;
    });

    try {
      final response = await ApiService.getOwnerPaymentDetails();
      final details = response['paymentDetails'];

      if (details is Map) {
        preferredMethod =
            (details['preferred_method']?.toString() ?? 'esewa').toLowerCase();
        accountHolderController.text =
            details['account_holder_name']?.toString() ?? '';
        esewaController.text = details['esewa_id']?.toString() ?? '';
        khaltiController.text = details['khalti_id']?.toString() ?? '';
        fonepayController.text = details['fonepay_id']?.toString() ?? '';
        bankNameController.text = details['bank_name']?.toString() ?? '';
        bankAccountController.text =
            details['bank_account_number']?.toString() ?? '';
        bankBranchController.text = details['bank_branch']?.toString() ?? '';
        instructionsController.text =
            details['payment_instructions']?.toString() ?? '';
      } else {
        accountHolderController.text = ApiService.name ?? '';
      }

      previewQrPayload = response['previewQrPayload']?.toString();
    } catch (e) {
      loadError = '$e';
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> _savePaymentDetails() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);

    try {
      final response = await ApiService.saveOwnerPaymentDetails({
        'preferred_method': preferredMethod,
        'account_holder_name': accountHolderController.text.trim(),
        'esewa_id': esewaController.text.trim(),
        'khalti_id': khaltiController.text.trim(),
        'fonepay_id': fonepayController.text.trim(),
        'bank_name': bankNameController.text.trim(),
        'bank_account_number': bankAccountController.text.trim(),
        'bank_branch': bankBranchController.text.trim(),
        'payment_instructions': instructionsController.text.trim(),
      });

      if (!mounted) return;

      setState(() {
        previewQrPayload = response['previewQrPayload']?.toString();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            response['message']?.toString() ?? 'Payment details saved',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Details & QR'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadPaymentDetails,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.verified, color: Colors.green),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '0% Krishi Sathi Commission — Farmers use your manual payment reference QR and account details to pay you directly.',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (previewQrPayload != null &&
                          previewQrPayload!.isNotEmpty) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Text(
                                  'Manual Payment Reference QR (Preview)',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Encodes Krishi Sathi JSON reference data (not a wallet-native EMVCo/NepalQR code).',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                ),
                                const SizedBox(height: 12),
                                QrImageView(
                                  data: previewQrPayload!,
                                  version: QrVersions.auto,
                                  size: 180,
                                  backgroundColor: Colors.white,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Preferred: ${preferredMethod.toUpperCase()}',
                                  style: TextStyle(
                                    color: Colors.green.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      DropdownButtonFormField<String>(
                        initialValue: preferredMethod,
                        decoration: const InputDecoration(
                          labelText: 'Preferred Payment Method',
                          prefixIcon: Icon(Icons.account_balance_wallet),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'esewa', child: Text('eSewa')),
                          DropdownMenuItem(value: 'khalti', child: Text('Khalti')),
                          DropdownMenuItem(value: 'fonepay', child: Text('Fonepay')),
                          DropdownMenuItem(value: 'bank', child: Text('Bank Transfer')),
                        ],
                        onChanged: isSaving
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => preferredMethod = val);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: accountHolderController,
                        decoration: const InputDecoration(
                          labelText: 'Account Holder Name',
                          prefixIcon: Icon(Icons.person),
                        ),
                        validator: (val) {
                          if ((val ?? '').trim().length < 2) {
                            return 'Enter account holder name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: esewaController,
                        decoration: const InputDecoration(
                          labelText: 'eSewa ID / Mobile',
                          prefixIcon: Icon(Icons.phone_android),
                        ),
                        validator: (val) {
                          if (preferredMethod == 'esewa' &&
                              (val ?? '').trim().isEmpty) {
                            return 'eSewa ID is required when eSewa is preferred';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: khaltiController,
                        decoration: const InputDecoration(
                          labelText: 'Khalti ID / Mobile',
                          prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        ),
                        validator: (val) {
                          if (preferredMethod == 'khalti' &&
                              (val ?? '').trim().isEmpty) {
                            return 'Khalti ID is required when Khalti is preferred';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: fonepayController,
                        decoration: const InputDecoration(
                          labelText: 'Fonepay Merchant / ID',
                          prefixIcon: Icon(Icons.qr_code_2),
                        ),
                        validator: (val) {
                          if (preferredMethod == 'fonepay' &&
                              (val ?? '').trim().isEmpty) {
                            return 'Fonepay ID is required when Fonepay is preferred';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankNameController,
                        decoration: const InputDecoration(
                          labelText: 'Bank Name',
                          prefixIcon: Icon(Icons.account_balance),
                        ),
                        validator: (val) {
                          if (preferredMethod == 'bank' &&
                              (val ?? '').trim().isEmpty) {
                            return 'Bank name is required for Bank Transfer';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankAccountController,
                        decoration: const InputDecoration(
                          labelText: 'Bank Account Number',
                          prefixIcon: Icon(Icons.numbers),
                        ),
                        validator: (val) {
                          if (preferredMethod == 'bank' &&
                              (val ?? '').trim().isEmpty) {
                            return 'Account number is required for Bank Transfer';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankBranchController,
                        decoration: const InputDecoration(
                          labelText: 'Bank Branch (Optional)',
                          prefixIcon: Icon(Icons.location_city),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: instructionsController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Payment Instructions (Optional)',
                          hintText: 'e.g. Mention your name in remarks',
                          prefixIcon: Icon(Icons.notes),
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: isSaving ? null : _savePaymentDetails,
                        icon: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save),
                        label: Text(
                          isSaving ? 'SAVING...' : 'SAVE & GENERATE QR',
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  @override
  void dispose() {
    accountHolderController.dispose();
    esewaController.dispose();
    khaltiController.dispose();
    fonepayController.dispose();
    bankNameController.dispose();
    bankAccountController.dispose();
    bankBranchController.dispose();
    instructionsController.dispose();
    super.dispose();
  }
}
