import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

// =========================================================
// NOTIFICATION SCREEN
// =========================================================

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({
    super.key,
  });

  @override
  State<NotificationScreen> createState() =>
      _NotificationScreenState();
}

// =========================================================
// NOTIFICATION STATE
// =========================================================

class _NotificationScreenState extends State<NotificationScreen> {
  late Future<List> notifications;

  Timer? _notificationTimer;
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSub;

  // Store notification IDs that have already shown as popup
  final Set<String> _shownPopupIds = {};

  bool _firstLoad = true;

  @override
  void initState() {
    super.initState();

    notifications = ApiService.notifications();

    final stream = ApiService.notificationsStream();
    if (stream != null) {
      _realtimeSub = stream.listen(
        (items) {
          _handleNotificationSnapshot(items);
        },
        onError: (e) {
          debugPrint('Realtime notification error: $e');
        },
      );
    } else {
      // Fallback periodic check when Realtime stream is unavailable.
      _notificationTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) {
          _checkForNewNotifications();
        },
      );
    }
  }

  void _handleNotificationSnapshot(List<dynamic> result) {
    if (!mounted) return;

    setState(() {
      notifications = Future.value(result);
    });

    if (result.isEmpty) return;

    if (_firstLoad) {
      for (final notification in result) {
        final id = notification['id']?.toString();
        if (id != null && id.isNotEmpty) {
          _shownPopupIds.add(id);
        }
      }
      _firstLoad = false;
      return;
    }

    for (final notification in result) {
      final id = notification['id']?.toString();
      if (id == null || id.isEmpty) continue;

      if (!_shownPopupIds.contains(id)) {
        _shownPopupIds.add(id);
        _showNotificationPopup(notification);
        break;
      }
    }
  }

  // =========================================================
  // CHECK NEW NOTIFICATIONS
  // =========================================================

  Future<void> _checkForNewNotifications() async {
    try {
      final result = await ApiService.notifications();
      _handleNotificationSnapshot(result);
    } catch (e) {
      // Do not show error popup for background checking.
      debugPrint(
        'Notification check error: $e',
      );
    }
  }

  // =========================================================
  // SHOW POPUP
  // =========================================================

  Future<void> _showNotificationPopup(
    dynamic notification,
  ) async {
    if (!mounted) return;

    final title =
        notification['title']?.toString() ??
            'Notification';

    final message =
        notification['message']?.toString() ??
            '';

    IconData icon = Icons.notifications;

    // Booking request
    if (title.toLowerCase().contains('booking request')) {
      icon = Icons.calendar_month;
    }

    // Booking confirmed
    else if (title.toLowerCase().contains('confirmed')) {
      icon = Icons.check_circle;
    }

    // Booking cancelled
    else if (title.toLowerCase().contains('cancelled')) {
      icon = Icons.cancel;
    }

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),

          // ---------------------------------------------
          // TITLE
          // ---------------------------------------------

          title: Row(
            children: [
              CircleAvatar(
                backgroundColor:
                    Colors.green.shade100,
                child: Icon(
                  icon,
                  color: Colors.green.shade700,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          // ---------------------------------------------
          // MESSAGE
          // ---------------------------------------------

          content: Text(
            message,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
            ),
          ),

          // ---------------------------------------------
          // BUTTON
          // ---------------------------------------------

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'OK',
              ),
            ),
          ],
        );
      },
    );
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> _refreshNotifications() async {
    setState(() {
      notifications = ApiService.notifications();
    });

    await notifications;
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _notificationTimer?.cancel();
    _realtimeSub?.cancel();
    super.dispose();
  }

  // =========================================================
  // BUILD UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(

      // -----------------------------------------------------
      // APP BAR
      // -----------------------------------------------------

      appBar: AppBar(
        title: const Text(
          'Notifications',
        ),

        actions: [
          IconButton(
            tooltip: 'Mark all read',
            onPressed: () async {
              try {
                await ApiService.markAllNotificationsRead();
                await _refreshNotifications();
              } catch (_) {}
            },
            icon: const Icon(Icons.done_all),
          ),
          IconButton(
            onPressed: _refreshNotifications,
            icon: const Icon(
              Icons.refresh,
            ),
          ),
        ],
      ),

      // -----------------------------------------------------
      // NOTIFICATIONS
      // -----------------------------------------------------

      body: FutureBuilder<List>(
        future: notifications,

        builder: (
          context,
          snapshot,
        ) {

          // -------------------------------------------------
          // LOADING
          // -------------------------------------------------

          if (
            snapshot.connectionState ==
                ConnectionState.waiting &&
            !snapshot.hasData
          ) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // -------------------------------------------------
          // ERROR
          // -------------------------------------------------

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment:
                    MainAxisAlignment.center,

                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 50,
                    color: Colors.red,
                  ),

                  const SizedBox(height: 10),

                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 15),

                  ElevatedButton(
                    onPressed: _refreshNotifications,
                    child: const Text(
                      'Retry',
                    ),
                  ),
                ],
              ),
            );
          }

          final notificationList =
              snapshot.data ?? [];

          // -------------------------------------------------
          // NO NOTIFICATIONS
          // -------------------------------------------------

          if (notificationList.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refreshNotifications,

              child: ListView(
                children: const [
                  SizedBox(height: 180),

                  Center(
                    child: Text(
                      'No notifications yet.',
                    ),
                  ),
                ],
              ),
            );
          }

          // -------------------------------------------------
          // NOTIFICATION LIST
          // -------------------------------------------------

          return RefreshIndicator(
            onRefresh: _refreshNotifications,

            child: ListView.builder(
              padding: const EdgeInsets.all(10),

              itemCount:
                  notificationList.length,

              itemBuilder: (
                context,
                index,
              ) {

                final notification =
                    notificationList[index];

                final title =
                    notification['title']
                            ?.toString() ??
                        '';

                final message =
                    notification['message']
                            ?.toString() ??
                        '';

                IconData icon =
                    Icons.notifications;

                // -----------------------------------------
                // ICON BASED ON NOTIFICATION TYPE
                // -----------------------------------------

                if (
                  title
                      .toLowerCase()
                      .contains('booking request')
                ) {
                  icon =
                      Icons.calendar_month;
                }

                else if (
                  title
                      .toLowerCase()
                      .contains('confirmed')
                ) {
                  icon =
                      Icons.check_circle;
                }

                else if (
                  title
                      .toLowerCase()
                      .contains('cancelled')
                ) {
                  icon =
                      Icons.cancel;
                }

                return Card(
                  margin: const EdgeInsets.only(
                    bottom: 10,
                  ),

                  child: ListTile(

                    // -------------------------------------
                    // ICON
                    // -------------------------------------

                    leading: CircleAvatar(
                      child: Icon(
                        icon,
                      ),
                    ),

                    // -------------------------------------
                    // TITLE
                    // -------------------------------------

                    title: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    // -------------------------------------
                    // MESSAGE
                    // -------------------------------------

                    subtitle: Padding(
                      padding:
                          const EdgeInsets.only(
                        top: 5,
                      ),

                      child: Text(
                        message,
                      ),
                    ),

                    // -------------------------------------
                    // TAP NOTIFICATION
                    // -------------------------------------

                    onTap: () async {
                      final id = notification['id']?.toString();
                      if (id != null && id.isNotEmpty && notification['is_read'] != true) {
                        try {
                          await ApiService.markNotificationRead(id);
                        } catch (_) {}
                      }
                      await _showNotificationPopup(
                        notification,
                      );
                    },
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