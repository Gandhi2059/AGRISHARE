/// Nepal-specific constants, Survey Department land unit conversions,
/// NPR formatting, Asia/Kathmandu (+05:45) timestamps, and equipment categories.
class NepalContext {
  /// All 7 official Provinces of Nepal (National Statistics Office).
  static const List<String> provinces = [
    'Koshi',
    'Madhesh',
    'Bagmati',
    'Gandaki',
    'Lumbini',
    'Karnali',
    'Sudurpashchim',
  ];

  /// Nepal-relevant agricultural equipment categories.
  static const List<String> equipmentCategories = [
    'Tractors',
    'Power Tillers',
    'Mini Tillers',
    'Rotavators',
    'Cultivators',
    'Seed Drills',
    'Rice Transplanters',
    'Combine Harvesters',
    'Reapers',
    'Threshers',
    'Water Pumps',
    'Sprayers',
    'Chaff Cutters',
    'Trailers',
  ];

  static String normalizeCategory(dynamic value) {
    final raw = (value ?? '').toString().trim();
    if (raw.isEmpty) return 'Other Equipment';
    final lower = raw.toLowerCase();
    const aliases = {
      'tractor': 'Tractors',
      'tractors': 'Tractors',
      'power tiller': 'Power Tillers',
      'power tillers': 'Power Tillers',
      'mini tiller': 'Mini Tillers',
      'mini tillers': 'Mini Tillers',
      'rotavator': 'Rotavators',
      'rotavators': 'Rotavators',
      'cultivator': 'Cultivators',
      'cultivators': 'Cultivators',
      'seed drill': 'Seed Drills',
      'seed drills': 'Seed Drills',
      'rice transplanter': 'Rice Transplanters',
      'rice transplanters': 'Rice Transplanters',
      'combine harvester': 'Combine Harvesters',
      'combine harvesters': 'Combine Harvesters',
      'harvester': 'Combine Harvesters',
      'reaper': 'Reapers',
      'reapers': 'Reapers',
      'thresher': 'Threshers',
      'threshers': 'Threshers',
      'water pump': 'Water Pumps',
      'water pumps': 'Water Pumps',
      'sprayer': 'Sprayers',
      'sprayers': 'Sprayers',
      'chaff cutter': 'Chaff Cutters',
      'chaff cutters': 'Chaff Cutters',
      'trailer': 'Trailers',
      'trailers': 'Trailers',
    };
    return aliases[lower] ?? raw;
  }

  /// Survey Department of Nepal standard land area equivalents (square meters).
  /// - Hill system: 1 Ropani = 16 Aana = 64 Paisa = 256 Daam = 508.72 sq. m.
  /// - Terai system: 1 Bigha = 20 Kattha = 400 Dhur = 6772.63 sq. m.
  static const double sqMetersPerRopani = 508.72;
  static const double sqMetersPerAana = sqMetersPerRopani / 16.0;
  static const double sqMetersPerBigha = 6772.63;
  static const double sqMetersPerKattha = sqMetersPerBigha / 20.0;
  static const double sqMetersPerDhur = sqMetersPerKattha / 20.0;

  static double teraiToSqMeters({
    double bigha = 0,
    double kattha = 0,
    double dhur = 0,
  }) =>
      (bigha * sqMetersPerBigha) +
      (kattha * sqMetersPerKattha) +
      (dhur * sqMetersPerDhur);

  static double hillToSqMeters({
    double ropani = 0,
    double aana = 0,
  }) =>
      (ropani * sqMetersPerRopani) + (aana * sqMetersPerAana);

  /// Formats NPR cleanly with grouping (e.g. `NPR 1,500` or `NPR 1,500.50`).
  static String formatNpr(dynamic value, {bool usePrefixRs = true}) {
    final numVal = double.tryParse((value ?? '0').toString()) ?? 0;
    final negative = numVal < 0;
    final absVal = numVal.abs();
    final isWhole = (absVal - absVal.round()).abs() < 0.005;
    final raw = isWhole ? absVal.round().toString() : absVal.toStringAsFixed(2);
    final parts = raw.split('.');
    final intPart = parts[0];

    // Simple South Asian / Nepali grouping: last 3 digits, then pairs.
    String grouped;
    if (intPart.length <= 3) {
      grouped = intPart;
    } else {
      final last3 = intPart.substring(intPart.length - 3);
      var rest = intPart.substring(0, intPart.length - 3);
      final chunks = <String>[];
      while (rest.length > 2) {
        chunks.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) chunks.insert(0, rest);
      grouped = '${chunks.join(',')},$last3';
    }

    final prefix = usePrefixRs ? 'Rs.' : 'NPR';
    final number = parts.length > 1 ? '$grouped.${parts[1]}' : grouped;
    return '${negative ? '-' : ''}$prefix $number';
  }

  /// Converts a UTC/ISO timestamp to Nepal Standard Time (Asia/Kathmandu, UTC+05:45).
  static DateTime toKathmandu(DateTime dt) =>
      dt.toUtc().add(const Duration(hours: 5, minutes: 45));

  static String formatKathmanduDate(dynamic iso) {
    if (iso == null) return '—';
    try {
      final nst = toKathmandu(DateTime.parse(iso.toString()));
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      return '${months[nst.month - 1]} ${nst.day}, ${nst.year}';
    } catch (_) {
      return iso.toString();
    }
  }

  static String formatKathmanduDateTime(dynamic iso) {
    if (iso == null) return '—';
    try {
      final nst = toKathmandu(DateTime.parse(iso.toString()));
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ];
      final h = nst.hour % 12 == 0 ? 12 : nst.hour % 12;
      final m = nst.minute.toString().padLeft(2, '0');
      final ampm = nst.hour >= 12 ? 'PM' : 'AM';
      return '${months[nst.month - 1]} ${nst.day}, ${nst.year} • $h:$m $ampm NPT';
    } catch (_) {
      return iso.toString();
    }
  }

  /// Normalizes a Nepali mobile number by stripping spaces, dashes, and `+977`/`977`.
  static String normalizeNepaliPhone(String input) {
    var digits = input.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.startsWith('+977')) {
      digits = digits.substring(4);
    } else if (digits.startsWith('977') && digits.length == 13) {
      digits = digits.substring(3);
    }
    return digits;
  }

  static bool isValidNepaliMobile(String input) =>
      RegExp(r'^9[678]\d{8}$').hasMatch(normalizeNepaliPhone(input));
}
