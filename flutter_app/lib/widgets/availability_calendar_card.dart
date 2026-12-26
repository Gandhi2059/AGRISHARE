import 'package:flutter/material.dart';

/// Represents a date-only availability state for an equipment listing.
enum AvailabilityDayStatus { available, booked, blocked, past }

/// Parses booking/blackout intervals returned by `/api/equipment/:id/availability`
/// and renders a clear monthly availability calendar for farmers.
class AvailabilityCalendarCard extends StatefulWidget {
  final List<dynamic> blackoutWindows;
  final List<dynamic> activeBookings;
  final bool loading;
  final String? error;
  final VoidCallback? onRefresh;
  final ValueChanged<DateTime>? onDayTapped;
  final DateTimeRange? selectedRange;

  const AvailabilityCalendarCard({
    super.key,
    required this.blackoutWindows,
    required this.activeBookings,
    this.loading = false,
    this.error,
    this.onRefresh,
    this.onDayTapped,
    this.selectedRange,
  });

  /// Returns true if the given day falls inside any booked or blocked window.
  static bool isDayUnavailable(
    DateTime day, {
    required List<dynamic> blackoutWindows,
    required List<dynamic> activeBookings,
  }) {
    final status = dayStatus(
      day,
      blackoutWindows: blackoutWindows,
      activeBookings: activeBookings,
    );
    return status == AvailabilityDayStatus.booked ||
        status == AvailabilityDayStatus.blocked;
  }

  /// Returns true if `[start, end)` overlaps any booked or blocked window.
  static bool intervalHasConflict(
    DateTime start,
    DateTime end, {
    required List<dynamic> blackoutWindows,
    required List<dynamic> activeBookings,
  }) {
    final sUtc = start.toUtc();
    final eUtc = end.toUtc();
    bool overlapsAny(List<dynamic> windows) {
      for (final raw in windows) {
        if (raw is! Map) continue;
        final wStart = DateTime.tryParse(raw['start_at']?.toString() ?? '')?.toUtc();
        final wEnd = DateTime.tryParse(raw['end_at']?.toString() ?? '')?.toUtc();
        if (wStart == null || wEnd == null) continue;
        if (sUtc.isBefore(wEnd) && eUtc.isAfter(wStart)) return true;
      }
      return false;
    }

    return overlapsAny(blackoutWindows) || overlapsAny(activeBookings);
  }

  static AvailabilityDayStatus dayStatus(
    DateTime day, {
    required List<dynamic> blackoutWindows,
    required List<dynamic> activeBookings,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dayOnly = DateTime(day.year, day.month, day.day);
    if (dayOnly.isBefore(today)) return AvailabilityDayStatus.past;

    final dayStartUtc = DateTime.utc(day.year, day.month, day.day);
    final dayEndUtc = dayStartUtc.add(const Duration(days: 1));

    bool matches(List<dynamic> windows) {
      for (final raw in windows) {
        if (raw is! Map) continue;
        final wStart = DateTime.tryParse(raw['start_at']?.toString() ?? '')?.toUtc();
        final wEnd = DateTime.tryParse(raw['end_at']?.toString() ?? '')?.toUtc();
        if (wStart == null || wEnd == null) continue;
        if (dayStartUtc.isBefore(wEnd) && dayEndUtc.isAfter(wStart)) {
          return true;
        }
      }
      return false;
    }

    if (matches(blackoutWindows)) return AvailabilityDayStatus.blocked;
    if (matches(activeBookings)) return AvailabilityDayStatus.booked;
    return AvailabilityDayStatus.available;
  }

  @override
  State<AvailabilityCalendarCard> createState() =>
      _AvailabilityCalendarCardState();
}

class _AvailabilityCalendarCardState extends State<AvailabilityCalendarCard> {
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month, 1);
  }

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  bool _isInSelectedRange(DateTime day) {
    final range = widget.selectedRange;
    if (range == null) return false;
    final d = DateTime(day.year, day.month, day.day);
    final s = DateTime(range.start.year, range.start.month, range.start.day);
    final e = DateTime(range.end.year, range.end.month, range.end.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = _visibleMonth;
    final daysInMonth = DateTime(firstDay.year, firstDay.month + 1, 0).day;
    final leadingBlanks = firstDay.weekday % 7; // Sunday = 0
    final cellCount = leadingBlanks + daysInMonth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.calendar_month, color: Colors.green),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Availability Calendar',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                if (widget.onRefresh != null)
                  IconButton(
                    tooltip: 'Refresh availability',
                    onPressed: widget.loading ? null : widget.onRefresh,
                    icon: const Icon(Icons.refresh, size: 20),
                  ),
              ],
            ),
            if (widget.loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (widget.error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Could not load availability: ${widget.error}',
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              )
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _visibleMonth = DateTime(
                          _visibleMonth.year,
                          _visibleMonth.month - 1,
                          1,
                        );
                      });
                    },
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    '${_months[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _visibleMonth = DateTime(
                          _visibleMonth.year,
                          _visibleMonth.month + 1,
                          1,
                        );
                      });
                    },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text('S', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('M', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('T', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('W', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('T', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('F', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  Text('S', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.05,
                ),
                itemCount: cellCount,
                itemBuilder: (context, index) {
                  if (index < leadingBlanks) return const SizedBox.shrink();
                  final dayNum = index - leadingBlanks + 1;
                  final day = DateTime(_visibleMonth.year, _visibleMonth.month, dayNum);
                  final status = AvailabilityCalendarCard.dayStatus(
                    day,
                    blackoutWindows: widget.blackoutWindows,
                    activeBookings: widget.activeBookings,
                  );
                  final selected = _isInSelectedRange(day);

                  Color bg;
                  Color fg;
                  switch (status) {
                    case AvailabilityDayStatus.booked:
                      bg = Colors.orange.shade100;
                      fg = Colors.orange.shade900;
                      break;
                    case AvailabilityDayStatus.blocked:
                      bg = Colors.red.shade100;
                      fg = Colors.red.shade900;
                      break;
                    case AvailabilityDayStatus.past:
                      bg = Colors.grey.shade100;
                      fg = Colors.grey.shade500;
                      break;
                    case AvailabilityDayStatus.available:
                      bg = selected ? Colors.green.shade700 : Colors.green.shade50;
                      fg = selected ? Colors.white : Colors.green.shade900;
                      break;
                  }

                  final tappable = status == AvailabilityDayStatus.available &&
                      widget.onDayTapped != null;

                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: tappable ? () => widget.onDayTapped!(day) : null,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(8),
                        border: selected
                            ? Border.all(color: Colors.green.shade900, width: 1.4)
                            : null,
                      ),
                      child: Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: fg,
                          decoration: status == AvailabilityDayStatus.blocked ||
                                  status == AvailabilityDayStatus.booked
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _legendItem(Colors.green.shade100, 'Available'),
                  _legendItem(Colors.orange.shade200, 'Booked'),
                  _legendItem(Colors.red.shade200, 'Owner Blocked'),
                  _legendItem(Colors.grey.shade200, 'Past'),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
