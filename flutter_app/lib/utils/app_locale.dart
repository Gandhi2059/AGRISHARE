import 'package:flutter/foundation.dart';

enum AppLanguage { en, ne }

/// Lightweight bilingual (English / नेपाली) state and natural Nepali copy.
/// No external i18n package required; screens listen to [notifier].
class AppLocale {
  static final ValueNotifier<AppLanguage> notifier =
      ValueNotifier<AppLanguage>(AppLanguage.en);

  static AppLanguage get current => notifier.value;
  static bool get isNepali => notifier.value == AppLanguage.ne;

  static void toggle() {
    notifier.value = isNepali ? AppLanguage.en : AppLanguage.ne;
  }

  static void setLanguage(AppLanguage lang) {
    notifier.value = lang;
  }

  /// Picks Nepali or English copy naturally.
  static String t(String en, String ne) => isNepali ? ne : en;

  // Common navigation labels (kept concise to avoid wrapping on 720px phones)
  static String get navHome => t('Home', 'गृह');
  static String get navEquipment => t('Equipment', 'यन्त्र');
  static String get navBookings => t('Bookings', 'बुकिङ');
  static String get navAlerts => t('Alerts', 'सूचना');
  static String get navProfile => t('Profile', 'प्रोफाइल');

  // Common Farmer Home copy
  static String farmerGreeting([String? userName]) {
    final cleanName = (userName ?? '').trim();
    if (cleanName.isNotEmpty) {
      return t('Namaste, $cleanName', 'नमस्ते, $cleanName');
    }
    return t('Namaste, Farmer', 'नमस्ते, किसान साथी');
  }
  static String get farmerSubtitle => t(
        'Book trusted farm machinery nearby at 0% platform commission.',
        'नजिकैका भरपर्दो कृषि यन्त्र ०% कमिसनमा सिधै भाडामा लिनुहोस्।',
      );
  static String get searchHint =>
      t('Search tractor, tiller, pump...', 'ट्र्याक्टर, टिलर, पम्प खोज्नुहोस्...');
  static String get categoriesTitle => t('Categories', 'प्रकारहरू');
  static String get availableTitle => t('Available Machinery', 'उपलब्ध यन्त्रहरू');
  static String get viewAll => t('View All Equipment', 'सबै यन्त्र हेर्नुहोस्');

  static String categoryLabel(String type) {
    final key = type.toLowerCase();
    if (key.contains('tractor')) return t('Tractor', 'ट्र्याक्टर');
    if (key.contains('tiller')) return t('Tiller', 'टिलर');
    if (key.contains('pump')) return t('Pump', 'पम्प');
    if (key.contains('harvester')) return t('Harvester', 'हार्वेस्टर');
    if (key.contains('rotavator')) return t('Rotavator', 'रोटाभेटर');
    if (key.contains('thresher')) return t('Thresher', 'थ्रेसर');
    if (key.contains('seed')) return t('Seed Drill', 'सीड ड्रिल');
    return type;
  }

  static String roleLabel(String role) {
    switch (role.toLowerCase()) {
      case 'farmer':
        return t('Farmer', 'किसान');
      case 'owner':
        return t('Equipment Owner', 'यन्त्र धनी');
      case 'admin':
        return t('Administrator', 'प्रशासक');
      default:
        return role;
    }
  }
}
