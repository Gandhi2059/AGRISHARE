# Krishi Sathi (`कृषि साथी`) — Authentic Nepali Design & UX Upgrade Report

**Date:** 2026-12-27 (Asia/Kathmandu)  
**Repository:** `/home/dhruva/Desktop/Agriculture_Equipment_Sharing` (`Gandhi2059/AGRISHARE`, branch `main`)  
**Brand:** **कृषि साथी | Krishi Sathi** — *सँगै कृषि, सँगै समृद्धि।*

---

## 1. Visual & Design System Upgrades

Replaced generic green-tinted card styling with a restrained, flat editorial palette inspired by Nepal's terraced hills, paddy fields, golden harvest, Himalayan skies, rich soil, and warm handmade paper:

| Token | Hex | Role |
|---|---|---|
| Forest Green | `#1B5E20` | Primary headers, primary buttons, active tabs |
| Paddy Green | `#43A047` | Secondary interactive accents |
| Golden Harvest | `#F9A825` | 3px top accent rule on AppBar/Splash/Web Admin |
| Himalayan Blue | `#1976D2` | Distance pills, language switcher icon, informational tags |
| Earth Brown | `#6D4C41` | Category subtitles, Nepali brand sub-labels |
| Warm Background | `#FAF9F4` | Global canvas across Flutter & Web Admin |
| Editorial Border | `#E3E1D6` | Crisp flat 1px card borders (replaced drop shadows) |

### Typography & Devanagari Rendering
- Bundled offline fonts preserved: `Poppins` (weights 400–700) + `NotoSansDevanagari`.
- Tuned line heights (`1.25–1.45`) across `TextTheme` and `NavigationBar` so Devanagari matras (`कृ`, `ृ`, `ी`, `ं`) render without clipping on `720×1604` phones.

---

## 2. Files Added / Modified

- **Added:** `flutter_app/lib/utils/app_locale.dart` — lightweight bilingual (`EN` / `नेपाली`) `ValueNotifier` helper with natural Nepali labels (zero extra dependencies).
- **Modified:**
  - `flutter_app/lib/theme/brand.dart` — added `himalayanBlue`, `himalayanBlueSoft`, `warmBackground`, `softGold`, `softEarth`, `borderColor` `#E3E1D6`, and Nepali-first `fullName` (`कृषि साथी | Krishi Sathi`).
  - `flutter_app/lib/theme/app_theme.dart` — flat editorial cards (`elevation: 0`, 1px border), `#FAF9F4` scaffold, tuned Devanagari line-heights, `48dp` minimum button heights, and crisp `NavigationBarTheme`.
  - `flutter_app/lib/widgets/branded_splash_screen.dart` — Forest Green canvas with Golden Harvest top rule and Nepali-first wordmark.
  - `flutter_app/lib/widgets/equipment_visual.dart` — replaced hardcoded `Colors.green.shade700` with `Brand.primaryGreen`.
  - `flutter_app/lib/screens/login_screen.dart` — Nepali-first **कृषि साथी** title hierarchy on warm `#FAF9F4` paper.
  - `flutter_app/lib/screens/home_screen.dart` — renders actual uploaded machinery photos (`78×78` with icon fallback), Himalayan Blue GPS distance pill, NPR formatting via `NepalContext.formatNpr`, Golden Harvest AppBar rule, and live `नेपाली` / `EN` toggle button.
  - `flutter_app/lib/screens/farmer_shell.dart` & `owner_shell.dart` — reactive bilingual bottom navigation (`Home/गृह`, `Equipment/यन्त्र`, `Bookings/बुकिङ`, `Alerts/सूचना`, `Profile/प्रोफाइल`) with subtle top border.
  - `flutter_app/lib/screens/profile_screen.dart` — full-screen reactive bilingual `EN` / `ने` `SegmentedButton`, fixed Nepali spelling (`बदल्न`), localized `Profile/प्रोफाइल` header and `LOGOUT/लगआउट गर्नुहोस्` button.
  - `backend/public/admin/styles.css` — updated Web Admin palette to `#FAF9F4`, `#E3E1D6`, `#1976D2`, Golden Harvest top border on login card, and flat `1px` shadows.
  - `flutter_app/test/nepal_context_test.dart` — added unit test for `AppLocale` EN/NE switching.
- **Updated Screenshots (`docs/screenshots/`):** `phone_01_login.png`, `phone_02_farmer_home_en.png`, `phone_02_farmer_home_ne.png`, `phone_13_profile_ne.png`, `admin_01_login.png`, `admin_02_overview_desktop.png`, `admin_03..06`.

---

## 3. Verification & Build Results

| Check | Result | Details |
|---|---|---|
| `backend npm test` | **PASS** | `14/14` passed (`0` failed, `519 ms`) |
| `flutter analyze --no-fatal-infos` | **PASS** | `0` errors, `0` warnings (`34 info` deprecations for Flutter 3.47+ `material_ui.dart`) |
| `flutter test` | **PASS** | `7/7` passed (includes new `AppLocale` test) |
| `flutter build apk --debug` | **PASS** | `13.4s` (`API_SERVER_URL=http://192.168.114.8:5000` + public Supabase defines; no secret key) |
| `flutter build web --release` | **PASS** | `38.8s` (Wasm dry run succeeded; icons tree-shaken 99.0%) |
| Web Admin headless Brave (`1280×800` & `390×844`) | **PASS** | All 9 tabs verified; `0` console errors, `0` JS exceptions, `0` unexpected network failures, `horizontalOverflow=false` |
| Physical Device (`realme RMX5303`, Android 16) | **PASS** | Live EN/NE switching, uploaded machinery photos on Home, warm `#FAF9F4` design verified |

---

## 4. Known Issues & Preservation Guarantees

- **Strict 0% commission direct-payment model**, RBAC, Supabase Auth/Storage, and API contracts are completely preserved. No database schema or remote migration changes were made.
- `supabase/migrations/20261226120000_booking_farm_locations.sql` remains intentionally unapplied remotely pending explicit approval (`/api/bookings/:id/location` returns `503`).
- `AppLocale` currently drives the core navigation shells, `HomeScreen`, and `ProfileScreen` language switcher; secondary screens can incrementally read `AppLocale.t(...)` without changing architecture.
- Local Gradle/AGP/Kotlin upgrade notices and `material_ui.dart` migration infos remain non-blocking warnings.
