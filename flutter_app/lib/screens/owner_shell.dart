import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'owner_dashboard_screen.dart';
import 'owner_equipment_screen.dart';
import 'owner_bookings_screen.dart';
import 'notification_screen.dart';
import 'profile_screen.dart';

class OwnerShell extends StatefulWidget {
  const OwnerShell({super.key});

  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> {
  int selectedIndex = 0;

  final pages = const [
    OwnerDashboardScreen(),
    OwnerEquipmentScreen(),
    OwnerBookingsScreen(),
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

      // Only show new booking request notifications to owner
      final bookingNotifications = notifications.where((notification) {
        return notification['title'] == 'New Booking Request';
      }).toList();

      if (!mounted || bookingNotifications.isEmpty) return;

      for (final notification in bookingNotifications) {
        if (!mounted) return;

        final id = notification['id']?.toString();

        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              title: Row(
                children: const [
                  Icon(
                    Icons.notifications_active,
                    color: Colors.green,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'New Booking Request',
                      style: TextStyle(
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
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('CLOSE'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);

                    setState(() {
                      selectedIndex = 2;
                    });
                  },
                  child: const Text('VIEW BOOKING'),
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
      debugPrint('Owner notification error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.agriculture),
            label: 'Equipment',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications),
            label: 'Notifications',
          ),
          NavigationDestination(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}