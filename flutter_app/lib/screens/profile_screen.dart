import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'login_screen.dart';
import 'owner_payment_details_screen.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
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
          if (role == 'owner' || role == 'admin')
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
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: logout,
            icon: const Icon(Icons.logout),
            label: const Text('LOGOUT'),
          ),
        ],
      ),
    );
  }
}
