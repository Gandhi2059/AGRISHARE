# AgriShare – Testing Report

**Date:** 2026-12-26
**OS:** Garuda Linux (`7.4.0-1-garuda`)
**Node.js / npm:** `v26.15.1` / `12.2.3`
**Flutter / Dart SDK:** `3.50.4` / `3.14.4` (installed at `/home/dhruva/flutter`)
**Android SDK:** `/home/dhruva/Android/Sdk` (`android-36`, `build-tools 36.0.0`, `platform-tools 37.0.3`, `ndk 28.2.13676358`, `cmake 3.22.1`)
**JDK for Flutter/Gradle:** Temurin OpenJDK `17.0.21.1` (`/home/dhruva/.local/jdks/temurin-17`; system JDK is `27.0.1.1`)
**Browser:** Brave `159.1.101.68` (headless CDP)
**ADB Devices:** None connected (`adb devices -l` empty)
**Supabase CLI:** Not installed

---

## 1. Test Suites Executed

| Suite / Check | Result | Totals / Details |
|---|---|---|
| `node --check` on all backend & admin JS | **PASS** | All files syntax clean |
| `npm --prefix backend test` | **PASS** | **12 / 12 passed, 0 failed, 0 skipped** (includes 17 security/payment assertions in test 12) |
| Live Supabase schema & bucket audit (read-only) | **PASS** | **14 / 14** tables/views, **2 / 2** buckets, `expire_stale_pending_bookings` RPC exists |
| Live E2E API + Supabase workflow (`live_e2e.mjs`) | **PASS (1 blocked)** | **33 passed, 0 failed, 1 blocked** (`verification-documents` WebP MIME type returned HTTP `415`; cleanup verified all tables back to `0` rows) |
| Headless Brave Web Admin E2E (`admin_browser_e2e.mjs`) | **PASS** | **9 / 9 passed, 0 failed** (desktop `1280×800` & mobile `390×844`, 0 console/JS/network errors) |
| `flutter analyze` | **PASS (infos only)** | **0 errors, 0 warnings, 24 `info`** (`package:flutter/material.dart` deprecated in Flutter 3.47+ in favor of `package:material_ui/material_ui.dart`) |
| `flutter test` | **PASS** | **1 / 1 passed** (`widget_test.dart`) |
| `flutter build apk --debug` | **PASS** | Built `flutter_app/build/app/outputs/flutter-apk/app-debug.apk` (`157M`) |
| `flutter build apk --release` | **PASS (debug-signed)** | Built `flutter_app/build/app/outputs/flutter-apk/app-release.apk` (`58.5MB`); `build.gradle.kts` currently uses debug signing config |
| Git hygiene & secret scan | **PASS** | Only `backend/.env.example` tracked; 0 hardcoded secrets/JWTs in source |

## 2. Tests Not Executed / Blocked

| Test | Status | Reason |
|---|---|---|
| Owner verification WebP upload on live bucket | **BLOCKED** | Live `verification-documents` bucket excludes `image/webp`; migration `20261226000000_verification_webp_mime.sql` created on disk, not pushed without explicit approval |
| Physical Android device / emulator install & interactive UI walkthrough | **NOT TESTED** | No Android device or emulator connected (`adb devices -l` empty) |
| Automated Flutter `integration_test/` suite on device | **NOT TESTED** | No connected Android device/emulator |
| Push notifications (FCM) | **NOT IMPLEMENTED** | Not configured in repository |
| Automatic bank/wallet payment verification | **NOT IMPLEMENTED** | Intentionally uses 0% commission manual reference QR + owner confirmation |

## 3. Clean Database Verification After E2E Tests

All isolated test users, uploaded storage objects, and related records were deleted after each E2E run. Verified live counts on all 13 tables: `0`.

See [AGRISHARE_END_TO_END_TEST_REPORT.md](file:///home/dhruva/Desktop/Agriculture_Equipment_Sharing/AGRISHARE_END_TO_END_TEST_REPORT.md) for the complete matrix, security findings, and exact run commands.

---

## 4. Phase 2 Feature Completion Verification (2026-12-26)

| Suite / Check | Result | Details |
|---|---|---|
| `npm --prefix backend test` | **PASS** | **12 / 12 passed** (now includes `/api/equipment/locations`, enriched `/api/payments/my`, gallery RBAC) |
| `phase2_live_e2e.mjs` (Live Supabase) | **PASS** | **5 / 5 passed** (multi-image gallery CRUD + promotion, advanced filters/sorting, availability + overlap `409` + payment history isolation, PDF verification + signed URL, complaint dismissal) |
| `admin_browser_e2e.mjs` (Headless Brave) | **PASS** | **9 / 9 passed**, 0 console/JS/network errors |
| `flutter analyze` | **PASS (infos only)** | **0 errors, 0 warnings, 30 `info`** (`material_ui` deprecation) |
| `flutter test` | **PASS** | **6 / 6 passed** (`widget_test.dart` + `nepal_context_test.dart`) |
| `flutter build apk --debug` | **PASS** | Rebuilt `app-debug.apk` (**183 MB**) in `58.8s` |
| Pending migration `20261226000000_verification_webp_mime.sql` | **NOT PUSHED** | Held on disk awaiting explicit user approval |

See [AGRISHARE_PHASE2_IMPLEMENTATION_REPORT.md](file:///home/dhruva/Desktop/Agriculture_Equipment_Sharing/AGRISHARE_PHASE2_IMPLEMENTATION_REPORT.md) for full Phase 2 details.
