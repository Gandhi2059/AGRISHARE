import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/equipment_visual.dart';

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

    selectedRentalMode = _supportsDaily && !_supportsHourly ? 'daily' : (_supportsHourly && !_supportsDaily ? 'hourly' : 'daily');

    final equipmentId = widget.equipment['id']?.toString() ?? '';
    reviews = equipmentId.isEmpty
        ? Future.value([])
        : ApiService.reviews(equipmentId);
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

  Future<void> selectDailyDates() async {
    final selectedRange = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (selectedRange == null) return;

    setState(() {
      range = selectedRange;
    });
  }

  Future<void> selectHourlySlot() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: hourlyDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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
      if (!end.isAfter(start)) {
        return null;
      }
      return (start.toUtc().toIso8601String(), end.toUtc().toIso8601String());
    }

    if (range == null) return null;
    final start = DateTime.utc(range!.start.year, range!.start.month, range!.start.day);
    final rawEnd = DateTime.utc(range!.end.year, range!.end.month, range!.end.day);
    final end = rawEnd.isAfter(start)
        ? rawEnd
        : start.add(const Duration(days: 1));
    return (start.toIso8601String(), end.toIso8601String());
  }

  double? _estimatedTotal() {
    final interval = _resolvedBookingInterval();
    if (interval == null) return null;

    final start = DateTime.parse(interval.$1);
    final end = DateTime.parse(interval.$2);
    final seconds = end.difference(start).inSeconds;

    if (selectedRentalMode == 'hourly') {
      final rate =
          double.tryParse(widget.equipment['price_per_hour']?.toString() ?? '0') ?? 0;
      final hours = (seconds / 3600).ceil().clamp(1, 10000);
      return rate * hours;
    }

    final rate =
        double.tryParse(widget.equipment['price_per_day']?.toString() ?? '0') ?? 0;
    final days = (seconds / 86400).ceil().clamp(1, 3650);
    return rate * days;
  }

  Future<void> _submitBooking() async {
    final equipmentId = widget.equipment['id']?.toString() ?? '';
    final interval = _resolvedBookingInterval();

    if (equipmentId.isEmpty || interval == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a valid booking period.'),
        ),
      );
      return;
    }

    setState(() => isBooking = true);

    try {
      final result = await ApiService.book(
        equipmentId,
        interval.$1,
        interval.$2,
        rentalType: selectedRentalMode,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']?.toString() ?? 'Booking created successfully'),
        ),
      );

      Navigator.pop(context);
    } catch (error) {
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

  @override
  Widget build(BuildContext context) {
    final equipment = widget.equipment;
    final estimate = _estimatedTotal();
    final canBook = _resolvedBookingInterval() != null && !isBooking;

    return Scaffold(
      appBar: AppBar(
        title: Text(equipment['name']?.toString() ?? 'Equipment'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            height: 190,
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              borderRadius: BorderRadius.circular(18),
            ),
            clipBehavior: Clip.antiAlias,
            child: Center(
              child: EquipmentVisual(
                type: equipment['type']?.toString(),
                imageUrl: equipment['image_url']?.toString(),
                iconSize: 90,
              ),
            ),
          ),
          const SizedBox(height: 15),
          Text(
            equipment['name']?.toString() ?? '',
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
          ),
          Text(
            equipment['type']?.toString() ?? '',
            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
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
            title: Text(equipment['location']?.toString() ?? 'Location not set'),
          ),
          if (_supportsHourly)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule, color: Colors.green),
              title: Text('Rs. ${equipment['price_per_hour'] ?? 0}/hour'),
            ),
          if (_supportsDaily)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.payments, color: Colors.green),
              title: Text('Rs. ${equipment['price_per_day'] ?? 0}/day'),
            ),
          if (_supportsHourly && _supportsDaily) ...[
            const SizedBox(height: 8),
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
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: isBooking
                ? null
                : (selectedRentalMode == 'hourly'
                    ? selectHourlySlot
                    : selectDailyDates),
            icon: Icon(
              selectedRentalMode == 'hourly' ? Icons.access_time : Icons.date_range,
            ),
            label: Text(
              selectedRentalMode == 'hourly'
                  ? (hourlyDate == null || startTime == null || endTime == null
                      ? 'Select date & hours'
                      : '${formatDate(hourlyDate!)} (${formatTime(startTime!)} → ${formatTime(endTime!)})')
                  : (range == null
                      ? 'Select dates'
                      : '${formatDate(range!.start)} → ${formatDate(range!.end)}'),
            ),
          ),
          if (estimate != null) ...[
            const SizedBox(height: 8),
            Text(
              'Estimated Total: Rs. ${estimate.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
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
                        title: Text(review['farmer_name']?.toString() ?? 'Farmer'),
                        subtitle: Text(review['comment']?.toString() ?? ''),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
