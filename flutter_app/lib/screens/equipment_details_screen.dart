import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils/nepal_context.dart';
import '../widgets/availability_calendar_card.dart';
import '../widgets/equipment_image_gallery.dart';
import 'farm_location_picker_screen.dart';

// =========================================================
// EQUIPMENT DETAILS SCREEN
// =========================================================

class EquipmentDetailsScreen extends StatefulWidget {
  final Map equipment;

  const EquipmentDetailsScreen({
    super.key,
    required this.equipment,
  });

  @override
  State<EquipmentDetailsScreen> createState() =>
      _EquipmentDetailsScreenState();
}

// =========================================================
// EQUIPMENT DETAILS STATE
// =========================================================

class _EquipmentDetailsScreenState extends State<EquipmentDetailsScreen> {
  DateTimeRange? range;
  DateTime? hourlyDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  late String selectedRentalMode;
  late Future<List> reviews;
  bool isBooking = false;

  // Live availability loaded from GET /api/equipment/:id/availability
  bool _availLoading = true;
  String? _availError;
  List<dynamic> _blackoutWindows = [];
  List<dynamic> _activeBookings = [];

  // Optional consent-based farm location shared only with booked equipment owner
  Map<String, dynamic>? _sharedFarmLocation;

  String get _equipmentId => widget.equipment['id']?.toString() ?? '';

  String get _equipmentRentalType =>
      (widget.equipment['rental_type'] ?? 'both').toString().toLowerCase().trim();

  bool get _supportsHourly =>
      _equipmentRentalType == 'hourly' ||
      _equipmentRentalType == 'hourly only' ||
      _equipmentRentalType == 'both';

  bool get _supportsDaily =>
      _equipmentRentalType == 'daily' ||
      _equipmentRentalType == 'per day only' ||
      _equipmentRentalType == 'both';

  @override
  void initState() {
    super.initState();
    selectedRentalMode = _supportsDaily && !_supportsHourly
        ? 'daily'
        : (_supportsHourly && !_supportsDaily ? 'hourly' : 'daily');

    reviews = _equipmentId.isEmpty
        ? Future.value([])
        : ApiService.reviews(_equipmentId);
    _loadAvailability();
  }

  Future<void> _loadAvailability() async {
    if (_equipmentId.isEmpty) {
      setState(() => _availLoading = false);
      return;
    }
    setState(() {
      _availLoading = true;
      _availError = null;
    });
    try {
      final data = await ApiService.getEquipmentAvailability(_equipmentId);
      if (!mounted) return;
      setState(() {
        _blackoutWindows = (data['blackout_windows'] as List?) ?? [];
        _activeBookings = (data['active_bookings'] as List?) ?? [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _availError = '$e');
    } finally {
      if (mounted) setState(() => _availLoading = false);
    }
  }

  String formatDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  String formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  bool _isDaySelectable(DateTime day) {
    return !AvailabilityCalendarCard.isDayUnavailable(
      day,
      blackoutWindows: _blackoutWindows,
      activeBookings: _activeBookings,
    );
  }

  bool _hasSelectionConflict() {
    final interval = _resolvedBookingInterval();
    if (interval == null) return false;
    final start = DateTime.parse(interval.$1);
    final end = DateTime.parse(interval.$2);
    return AvailabilityCalendarCard.intervalHasConflict(
      start,
      end,
      blackoutWindows: _blackoutWindows,
      activeBookings: _activeBookings,
    );
  }

  Future<void> selectDailyDates() async {
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (selectedRange == null) return;

    final start = DateTime.utc(
      selectedRange.start.year,
      selectedRange.start.month,
      selectedRange.start.day,
    );
    final rawEnd = DateTime.utc(
      selectedRange.end.year,
      selectedRange.end.month,
      selectedRange.end.day,
    );
    final end = rawEnd.isAfter(start)
        ? rawEnd
        : start.add(const Duration(days: 1));

    if (AvailabilityCalendarCard.intervalHasConflict(
      start,
      end,
      blackoutWindows: _blackoutWindows,
      activeBookings: _activeBookings,
    )) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Selected dates include booked or owner-blocked days. Please pick available dates.',
          ),
        ),
      );
      return;
    }

    setState(() {
      range = selectedRange;
    });
  }

  Future<void> selectHourlySlot() async {
    final now = DateTime.now();
    DateTime initialDate = hourlyDate ?? now;
    if (!_isDaySelectable(initialDate)) {
      for (int i = 0; i < 60; i++) {
        final candidate = now.add(Duration(days: i));
        if (_isDaySelectable(candidate)) {
          initialDate = candidate;
          break;
        }
      }
    }

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      selectableDayPredicate: _isDaySelectable,
    );
    if (pickedDate == null || !mounted) return;

    final pickedStart = await showTimePicker(
      context: context,
      initialTime: startTime ?? const TimeOfDay(hour: 8, minute: 0),
    );
    if (pickedStart == null || !mounted) return;

    final pickedEnd = await showTimePicker(
      context: context,
      initialTime: endTime ??
          TimeOfDay(
            hour: (pickedStart.hour + 2).clamp(0, 23),
            minute: pickedStart.minute,
          ),
    );
    if (pickedEnd == null) return;

    final start = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedStart.hour,
      pickedStart.minute,
    );
    final end = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedEnd.hour,
      pickedEnd.minute,
    );

    if (!end.isAfter(start)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after start time.')),
      );
      return;
    }

    if (AvailabilityCalendarCard.intervalHasConflict(
      start,
      end,
      blackoutWindows: _blackoutWindows,
      activeBookings: _activeBookings,
    )) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected time overlaps an existing booking or blackout.'),
        ),
      );
      return;
    }

    setState(() {
      hourlyDate = pickedDate;
      startTime = pickedStart;
      endTime = pickedEnd;
    });
  }

  (String, String)? _resolvedBookingInterval() {
    if (selectedRentalMode == 'hourly') {
      if (hourlyDate == null || startTime == null || endTime == null) {
        return null;
      }
      final start = DateTime(
        hourlyDate!.year,
        hourlyDate!.month,
        hourlyDate!.day,
        startTime!.hour,
        startTime!.minute,
      );
      final end = DateTime(
        hourlyDate!.year,
        hourlyDate!.month,
        hourlyDate!.day,
        endTime!.hour,
        endTime!.minute,
      );
      if (!end.isAfter(start)) return null;
      return (start.toUtc().toIso8601String(), end.toUtc().toIso8601String());
    }

    if (range == null) return null;
    final start =
        DateTime.utc(range!.start.year, range!.start.month, range!.start.day);
    final rawEnd =
        DateTime.utc(range!.end.year, range!.end.month, range!.end.day);
    final end =
        rawEnd.isAfter(start) ? rawEnd : start.add(const Duration(days: 1));
    return (start.toIso8601String(), end.toIso8601String());
  }

  double? _estimatedTotal() {
    final interval = _resolvedBookingInterval();
    if (interval == null) return null;

    final start = DateTime.parse(interval.$1);
    final end = DateTime.parse(interval.$2);
    final seconds = end.difference(start).inSeconds;

    if (selectedRentalMode == 'hourly') {
      final rate = double.tryParse(
            widget.equipment['price_per_hour']?.toString() ?? '0',
          ) ??
          0;
      final hours = (seconds / 3600).ceil().clamp(1, 10000);
      return rate * hours;
    }

    final rate = double.tryParse(
          widget.equipment['price_per_day']?.toString() ?? '0',
        ) ??
        0;
    final days = (seconds / 86400).ceil().clamp(1, 3650);
    return rate * days;
  }

  Future<void> _submitBooking() async {
    final interval = _resolvedBookingInterval();

    if (_equipmentId.isEmpty || interval == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a valid booking period.'),
        ),
      );
      return;
    }

    if (_hasSelectionConflict()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'These dates conflict with an existing booking or blackout window.',
          ),
        ),
      );
      return;
    }

    setState(() => isBooking = true);

    try {
      final result = await ApiService.book(
        _equipmentId,
        interval.$1,
        interval.$2,
        rentalType: selectedRentalMode,
      );

      final createdBookingId = result is Map ? result['bookingId']?.toString() : null;
      String? locationNote;
      if (createdBookingId != null &&
          createdBookingId.isNotEmpty &&
          _sharedFarmLocation != null) {
        try {
          await ApiService.saveBookingLocation(createdBookingId, _sharedFarmLocation!);
          locationNote = 'Farm location shared with owner.';
        } catch (locErr) {
          locationNote = 'Booking created, but farm location could not be saved: $locErr';
        }
      }

      if (!mounted) return;

      setState(() {
        range = null;
        hourlyDate = null;
        startTime = null;
        endTime = null;
        _sharedFarmLocation = null;
      });
      await _loadAvailability();

      if (!mounted) return;
      final baseMsg = result['message']?.toString() ?? 'Booking created successfully';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(locationNote != null ? '$baseMsg • $locationNote' : baseMsg),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      await _loadAvailability();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) {
        setState(() => isBooking = false);
      }
    }
  }

  void _showLandUnitConverter() {
    final bighaCtrl = TextEditingController();
    final katthaCtrl = TextEditingController();
    final dhurCtrl = TextEditingController();
    final ropaniCtrl = TextEditingController();
    final aanaCtrl = TextEditingController();
    String mode = 'terai';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final double sqM = mode == 'terai'
              ? NepalContext.teraiToSqMeters(
                  bigha: double.tryParse(bighaCtrl.text.trim()) ?? 0,
                  kattha: double.tryParse(katthaCtrl.text.trim()) ?? 0,
                  dhur: double.tryParse(dhurCtrl.text.trim()) ?? 0,
                )
              : NepalContext.hillToSqMeters(
                  ropani: double.tryParse(ropaniCtrl.text.trim()) ?? 0,
                  aana: double.tryParse(aanaCtrl.text.trim()) ?? 0,
                );
          final ropaniEq = sqM / NepalContext.sqMetersPerRopani;
          final bighaEq = sqM / NepalContext.sqMetersPerBigha;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              18 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Nepal Land Area Converter',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Survey Dept. standards: 1 Bigha = 20 Kattha = 400 Dhur (6,772.63 m²) • 1 Ropani = 16 Aana (508.72 m²)',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'terai', label: Text('Bigha / Kattha')),
                      ButtonSegment(value: 'hill', label: Text('Ropani / Aana')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setSheet(() => mode = s.first),
                  ),
                  const SizedBox(height: 12),
                  if (mode == 'terai')
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: bighaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Bigha'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: katthaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Kattha'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: dhurCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Dhur'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ropaniCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Ropani'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: aanaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Aana'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Area: ${sqM.toStringAsFixed(2)} m²\n'
                      '≈ ${bighaEq.toStringAsFixed(3)} Bigha  •  ≈ ${ropaniEq.toStringAsFixed(2)} Ropani',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      bighaCtrl.dispose();
      katthaCtrl.dispose();
      dhurCtrl.dispose();
      ropaniCtrl.dispose();
      aanaCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final equipment = widget.equipment;
    final estimate = _estimatedTotal();
    final images = (equipment['images'] as List?) ?? [];
    final locationParts = [
      equipment['municipality']?.toString(),
      equipment['district']?.toString(),
      equipment['province']?.toString(),
    ].where((s) => s != null && s.trim().isNotEmpty).join(', ');
    final locationText = locationParts.isNotEmpty
        ? locationParts
        : (equipment['location']?.toString() ?? 'Location not set');
    final hasConflict = _hasSelectionConflict();
    final canBook = _resolvedBookingInterval() != null &&
        !isBooking &&
        !hasConflict;

    return Scaffold(
      appBar: AppBar(
        title: Text(equipment['name']?.toString() ?? 'Equipment'),
        actions: [
          IconButton(
            tooltip: 'Nepal Land Unit Converter',
            icon: const Icon(Icons.straighten),
            onPressed: _showLandUnitConverter,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAvailability,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            EquipmentImageGallery(
              images: images,
              fallbackImageUrl: equipment['image_url']?.toString(),
              equipmentType: equipment['type']?.toString(),
              height: 230,
            ),
            const SizedBox(height: 15),
            Text(
              equipment['name']?.toString() ?? '',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Text(
                  equipment['type']?.toString() ?? '',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (equipment['owner_is_verified'] == true) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.verified, color: Colors.green, size: 18),
                  const SizedBox(width: 3),
                  const Text(
                    'Verified Owner',
                    style: TextStyle(fontSize: 12, color: Colors.green),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              equipment['description']?.toString() ??
                  'Agricultural equipment available for rental.',
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on, color: Colors.green),
              title: Text(locationText),
              subtitle: equipment['owner_name'] != null
                  ? Text('Owner: ${equipment['owner_name']}')
                  : null,
            ),
            if (_supportsHourly)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule, color: Colors.green),
                title: Text(
                  '${NepalContext.formatNpr(equipment['price_per_hour'])}/hour',
                ),
              ),
            if (_supportsDaily)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.payments, color: Colors.green),
                title: Text(
                  '${NepalContext.formatNpr(equipment['price_per_day'])}/day',
                ),
              ),
            const SizedBox(height: 8),
            AvailabilityCalendarCard(
              blackoutWindows: _blackoutWindows,
              activeBookings: _activeBookings,
              loading: _availLoading,
              error: _availError,
              onRefresh: _loadAvailability,
              selectedRange: selectedRentalMode == 'daily' ? range : null,
              onDayTapped: selectedRentalMode == 'daily'
                  ? (day) {
                      setState(() {
                        if (range == null ||
                            range!.start != range!.end ||
                            day.isBefore(range!.start)) {
                          range = DateTimeRange(start: day, end: day);
                        } else {
                          final startUtc = DateTime.utc(
                            range!.start.year,
                            range!.start.month,
                            range!.start.day,
                          );
                          final endUtc =
                              DateTime.utc(day.year, day.month, day.day)
                                  .add(const Duration(days: 1));
                          if (AvailabilityCalendarCard.intervalHasConflict(
                            startUtc,
                            endUtc,
                            blackoutWindows: _blackoutWindows,
                            activeBookings: _activeBookings,
                          )) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'That range includes unavailable days.',
                                ),
                              ),
                            );
                          } else {
                            range = DateTimeRange(start: range!.start, end: day);
                          }
                        }
                      });
                    }
                  : null,
            ),
            const SizedBox(height: 12),
            if (_supportsHourly && _supportsDaily) ...[
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'daily', label: Text('Daily')),
                  ButtonSegment(value: 'hourly', label: Text('Hourly')),
                ],
                selected: {selectedRentalMode},
                onSelectionChanged: (selection) {
                  setState(() {
                    selectedRentalMode = selection.first;
                  });
                },
              ),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              onPressed: isBooking
                  ? null
                  : (selectedRentalMode == 'hourly'
                      ? selectHourlySlot
                      : selectDailyDates),
              icon: Icon(
                selectedRentalMode == 'hourly'
                    ? Icons.access_time
                    : Icons.date_range,
              ),
              label: Text(
                selectedRentalMode == 'hourly'
                    ? (hourlyDate == null || startTime == null || endTime == null
                        ? 'Select date & hours'
                        : '${formatDate(hourlyDate!)} (${formatTime(startTime!)} → ${formatTime(endTime!)})')
                    : (range == null
                        ? 'Select available dates'
                        : '${formatDate(range!.start)} → ${formatDate(range!.end)}'),
              ),
            ),
            if (hasConflict)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Selected period conflicts with an existing booking or owner blackout.',
                  style: TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            if (estimate != null) ...[
              const SizedBox(height: 8),
              Text(
                'Estimated Total: ${NepalContext.formatNpr(estimate, usePrefixRs: false)} (0% platform fee)',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isBooking
                  ? null
                  : () async {
                      final picked = await Navigator.push<Map<String, dynamic>>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FarmLocationPickerScreen(
                            initialLocation: _sharedFarmLocation,
                          ),
                        ),
                      );
                      if (picked != null && mounted) {
                        setState(() => _sharedFarmLocation = picked);
                      }
                    },
              icon: Icon(
                _sharedFarmLocation == null
                    ? Icons.add_location_alt_outlined
                    : Icons.check_circle,
              ),
              label: Text(
                _sharedFarmLocation == null
                    ? 'Share Farm Location (Optional)'
                    : 'Farm Location Attached (${_sharedFarmLocation!['district'] ?? _sharedFarmLocation!['latitude']})',
              ),
            ),
            if (_sharedFarmLocation != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _sharedFarmLocation = null),
                  child: const Text('Remove attached location'),
                ),
              ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: canBook ? _submitBooking : null,
              icon: isBooking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.calendar_month),
              label: Text(isBooking ? 'BOOKING...' : 'BOOK NOW'),
            ),
            const SizedBox(height: 20),
            const Text(
              'Reviews',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            FutureBuilder<List>(
              future: reviews,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Text('Failed to load reviews: ${snapshot.error}');
                }

                final reviewList = snapshot.data ?? [];
                if (reviewList.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('No reviews yet.'),
                  );
                }

                return Column(
                  children: reviewList
                      .map(
                        (review) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            child: Text('${review['rating']}'),
                          ),
                          title: Text(
                            review['farmer_name']?.toString() ?? 'Farmer',
                          ),
                          subtitle: Text(review['comment']?.toString() ?? ''),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
