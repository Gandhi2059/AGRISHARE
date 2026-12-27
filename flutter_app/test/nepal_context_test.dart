import 'package:agriculture_equipment_app/utils/app_locale.dart';
import 'package:agriculture_equipment_app/utils/nepal_context.dart';
import 'package:agriculture_equipment_app/widgets/availability_calendar_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NepalContext defines all 7 official provinces', () {
    expect(NepalContext.provinces.length, 7);
    expect(NepalContext.provinces, containsAll([
      'Koshi', 'Madhesh', 'Bagmati', 'Gandaki', 'Lumbini', 'Karnali', 'Sudurpashchim',
    ]));
  });

  test('Survey Department land unit conversions are accurate', () {
    expect(NepalContext.teraiToSqMeters(bigha: 1), closeTo(6772.63, 0.01));
    expect(NepalContext.teraiToSqMeters(kattha: 20), closeTo(6772.63, 0.01));
    expect(NepalContext.teraiToSqMeters(dhur: 400), closeTo(6772.63, 0.01));
    expect(NepalContext.hillToSqMeters(ropani: 1), closeTo(508.72, 0.01));
    expect(NepalContext.hillToSqMeters(aana: 16), closeTo(508.72, 0.01));
  });

  test('NepalContext formats NPR with South Asian grouping', () {
    expect(NepalContext.formatNpr(500), 'Rs. 500');
    expect(NepalContext.formatNpr(1500), 'Rs. 1,500');
    expect(NepalContext.formatNpr(125000, usePrefixRs: false), 'NPR 1,25,000');
  });

  test('NepalContext normalizes and validates Nepal mobile numbers', () {
    expect(NepalContext.normalizeNepaliPhone('+977 9801-234567'), '9801234567');
    expect(NepalContext.isValidNepaliMobile('+9779841234567'), true);
    expect(NepalContext.isValidNepaliMobile('9701234567'), true);
    expect(NepalContext.isValidNepaliMobile('9501234567'), false);
    expect(NepalContext.isValidNepaliMobile('12345'), false);
  });

  test('AvailabilityCalendarCard detects booked and blocked interval conflicts', () {
    final future = DateTime.now().add(const Duration(days: 10));
    final fUtc = DateTime.utc(future.year, future.month, future.day);
    final booked = [
      {
        'start_at': fUtc.toIso8601String(),
        'end_at': fUtc.add(const Duration(days: 2)).toIso8601String(),
        'status': 'confirmed',
      }
    ];
    final blocked = [
      {
        'start_at': fUtc.add(const Duration(days: 5)).toIso8601String(),
        'end_at': fUtc.add(const Duration(days: 7)).toIso8601String(),
      }
    ];

    expect(
      AvailabilityCalendarCard.isDayUnavailable(
        fUtc,
        blackoutWindows: blocked,
        activeBookings: booked,
      ),
      true,
    );
    expect(
      AvailabilityCalendarCard.intervalHasConflict(
        fUtc.add(const Duration(days: 1)),
        fUtc.add(const Duration(days: 3)),
        blackoutWindows: blocked,
        activeBookings: booked,
      ),
      true,
    );
    expect(
      AvailabilityCalendarCard.intervalHasConflict(
        fUtc.add(const Duration(days: 2)),
        fUtc.add(const Duration(days: 4)),
        blackoutWindows: blocked,
        activeBookings: booked,
      ),
      false,
    );
  });

  test('AppLocale toggles naturally between English and Nepali labels', () {
    AppLocale.setLanguage(AppLanguage.en);
    expect(AppLocale.navAlerts, 'Alerts');
    expect(AppLocale.categoryLabel('Tractor'), 'Tractor');
    expect(AppLocale.roleLabel('owner'), 'Equipment Owner');
    expect(AppLocale.farmerGreeting('Sita Poudel'), 'Namaste, Sita Poudel');
    expect(AppLocale.farmerGreeting(''), 'Namaste, Farmer');
    expect(AppLocale.farmerGreeting(null), 'Namaste, Farmer');

    AppLocale.toggle();
    expect(AppLocale.isNepali, true);
    expect(AppLocale.navAlerts, 'सूचना');
    expect(AppLocale.categoryLabel('Tractor'), 'ट्र्याक्टर');
    expect(AppLocale.roleLabel('farmer'), 'किसान');
    expect(AppLocale.farmerGreeting('Sita Poudel'), 'नमस्ते, Sita Poudel');
    expect(AppLocale.farmerGreeting('   '), 'नमस्ते, किसान साथी');

    AppLocale.setLanguage(AppLanguage.en);
    expect(AppLocale.isNepali, false);
  });
}
