import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import '../utils/app_locale.dart';
import 'complaints_screen.dart';
import 'login_screen.dart';
import 'owner_payment_details_screen.dart';
import 'owner_verification_screen.dart';
import 'payment_history_screen.dart';

// =========================================================
// PROFILE SCREEN
// =========================================================

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String name = '';
  String email = '';
  String phone = '';
  String role = '';
  bool isVerified = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (ApiService.isSupabaseReady) {
      try {
        await ApiService.fetchCurrentProfile();
      } catch (_) {}
    }

    if (!mounted) return;

    setState(() {
      name = ApiService.name ?? '';
      email = ApiService.email ?? '';
      phone = ApiService.phone ?? '';
      role = ApiService.role ?? '';
      isVerified = ApiService.isVerified;
    });
  }

  Future<void> logout() async {
    await ApiService.logout();

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _editProfile() async {
    final nameController = TextEditingController(text: name);
    final phoneController = TextEditingController(text: phone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Phone (98XXXXXXXX)',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(ctx);
              try {
                await ApiService.updateCurrentProfile(
                  name: nameController.text.trim(),
                  phone: phoneController.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Failed: $e')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    nameController.dispose();
    phoneController.dispose();
    if (saved == true && mounted) {
      await load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: AppLocale.notifier,
      builder: (context, lang, _) => Scaffold(
        appBar: AppBar(
          title: Text(AppLocale.navProfile),
          actions: [
            IconButton(
              tooltip: AppLocale.t('Edit Profile', 'प्रोफाइल सम्पादन'),
              icon: const Icon(Icons.edit),
              onPressed: _editProfile,
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: load,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
          const CircleAvatar(
            radius: 45,
            child: Icon(Icons.person, size: 50),
          ),
          const SizedBox(height: 15),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name.isEmpty ? 'User' : name,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (isVerified) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.verified, color: Colors.green, size: 20),
                ],
              ],
            ),
          ),
          Center(
            child: Text(
              role.toUpperCase(),
              style: const TextStyle(color: Colors.green),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.email),
              title: const Text('Email'),
              subtitle: Text(email.isEmpty ? 'Not available' : email),
            ),
          ),
          if (phone.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone),
                title: const Text('Phone'),
                subtitle: Text(phone),
              ),
            ),
          if (role == 'owner' || role == 'admin') ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.qr_code_2, color: Colors.green),
                title: const Text('Payment Details & QR'),
                subtitle: const Text(
                  'Edit eSewa / Khalti / Bank info (0% commission)',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OwnerPaymentDetailsScreen(),
                    ),
                  );
                },
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user, color: Colors.green),
                title: const Text('Owner Verification'),
                subtitle: const Text(
                  'Upload identity or ownership documents',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OwnerVerificationScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long, color: Colors.green),
              title: const Text('Payment History'),
              subtitle: const Text(
                'View direct NPR payment records (0% commission)',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PaymentHistoryScreen(),
                  ),
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.report_problem_outlined, color: Colors.orange),
              title: const Text('Complaints & Support'),
              subtitle: const Text('Report an issue or view complaint status'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ComplaintsScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 15),
          Card(
            child: ListTile(
              leading: const Icon(Icons.translate_rounded, color: Brand.himalayanBlue),
              title: Text(AppLocale.t('Language / भाषा', 'भाषा / Language')),
              subtitle: Text(
                lang == AppLanguage.ne
                    ? 'नेपाली सक्रिय छ (बदल्न ट्याप गर्नुहोस्)'
                    : 'English active (tap to switch to नेपाली)',
              ),
              trailing: SegmentedButton<AppLanguage>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(value: AppLanguage.en, label: Text('EN')),
                  ButtonSegment(value: AppLanguage.ne, label: Text('ने')),
                ],
                selected: {lang},
                onSelectionChanged: (sel) => AppLocale.setLanguage(sel.first),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: logout,
            icon: const Icon(Icons.logout),
            label: Text(AppLocale.t('LOGOUT', 'लगआउट गर्नुहोस्')),
          ),
          const SizedBox(height: 24),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    Brand.logoTransparent,
                    width: 24,
                    height: 24,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.agriculture_rounded,
                      size: 20,
                      color: Brand.primaryGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    Brand.fullName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Brand.primaryGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Text(
                Brand.nepaliTagline,
                style: TextStyle(fontSize: 11.5, color: Brand.textSecondary),
              ),
              const Text(
                Brand.englishTagline,
                style: TextStyle(fontSize: 10.5, color: Brand.textSecondary),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
