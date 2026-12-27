import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/brand.dart';
import '../utils/app_locale.dart';
import 'home_screen.dart';
import 'find_equipment_screen.dart';
import 'my_bookings_screen.dart';
import 'notification_screen.dart';
import 'profile_screen.dart';

class FarmerShell extends StatefulWidget {
  const FarmerShell({super.key});

  @override
  State<FarmerShell> createState() => _FarmerShellState();
}

class _FarmerShellState extends State<FarmerShell> {
  int selectedIndex = 0;

  final pages = const [
    HomeScreen(),
    FindEquipmentScreen(),
    MyBookingsScreen(),
    NotificationScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkNotifications();
    });
  }

  Future<void> _checkNotifications() async {
    try {
      final notifications = await ApiService.unreadNotifications();

      // Only show confirmation/rejection notifications to farmer.
      final bookingNotifications = notifications.where((notification) {
        final title = notification['title']?.toString() ?? '';

        return title == 'Booking Confirmed' ||
            title == 'Booking Cancelled';
      }).toList();

      if (!mounted || bookingNotifications.isEmpty) return;

      for (final notification in bookingNotifications) {
        if (!mounted) return;

        final id = notification['id']?.toString();

        final title = notification['title']?.toString() ?? '';
        final isConfirmed = title == 'Booking Confirmed';

        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(
                    isConfirmed
                        ? Icons.check_circle
                        : Icons.cancel,
                    color: isConfirmed
                        ? Colors.green
                        : Colors.red,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isConfirmed
                          ? 'Booking Confirmed'
                          : 'Booking Rejected',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                notification['message']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );

        // Mark notification as read after showing it
        if (id != null && id.isNotEmpty) {
          try {
            await ApiService.markNotificationRead(id);
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('Farmer notification error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: ValueListenableBuilder<AppLanguage>(
        valueListenable: AppLocale.notifier,
        builder: (context, _, __) => DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Brand.borderColor)),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                label: AppLocale.navHome,
              ),
              NavigationDestination(
                icon: const Icon(Icons.search),
                label: AppLocale.navEquipment,
              ),
              NavigationDestination(
                icon: const Icon(Icons.calendar_month_outlined),
                label: AppLocale.navBookings,
              ),
              NavigationDestination(
                icon: const Icon(Icons.notifications_outlined),
                label: AppLocale.navAlerts,
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                label: AppLocale.navProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}