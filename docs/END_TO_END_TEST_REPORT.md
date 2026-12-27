# Krishi Sathi (AgriShare) — Complete End-to-End Test & Live Device Demonstration Report

**Date:** 2026-12-27 (Asia/Kathmandu)  
**Repository:** `/home/dhruva/Desktop/Agriculture_Equipment_Sharing` (`Gandhi2059/AGRISHARE`, branch `main`)  
**Supabase Project:** `jupdxjdjwnbaweuftsig` (`jupdxjdjwnbaweuftsig.supabase.co`)  
**Environment:** Garuda Linux `7.4.0-1-garuda`  
**Business Model Verified:** Strict **0% platform commission** — direct farmer-to-owner payments (manual JSON reference QR, not EMVCo/NepalQR wallet gateway integration).

---

## 1. Connected Device & Environment Inventory

| Component | Detected Value | Status |
|---|---|---|
| Physical Android Device | `realme RMX5303` (`007514870a158898`), Android 16 (API 36), `720x1604`, `android-arm64` | PASS |
| Android Emulators (AVD) | None configured (`flutter emulators` returned no AVD images) | NOT TESTED |
| Linux Desktop Toolchain | `clang 23.1.7`, `cmake 4.5.2`, `ninja 1.13.2`, Mesa Iris Xe | PASS |
| Browser | Brave (`/usr/bin/brave`) used headless via CDP for Web Admin verification | PASS |
| Flutter / Dart SDK | Flutter `3.50.4` stable (`/home/dhruva/flutter/bin`), Dart `3.14.4` | PASS |
| Android SDK / JDK | Platform `android-36`, build-tools `36.0.0`, Temurin OpenJDK `17.0.21.1` (Gradle JDK) | PASS |
| Node.js / npm | Node `v26.15.1`, npm `12.2.3` | PASS |
| Supabase CLI | Not installed on host (`which supabase`: not found) | WARNING |
| Local Wi-Fi Interface | `wlo1` — `192.168.114.8/24` | PASS |
| Express Backend | Running on `http://0.0.0.0:5000` (reachable at `127.0.0.1:5000` and `192.168.114.8:5000`) | PASS |

---

## 2. Project Architecture & Feature Audit Summary

- **Flutter Mobile Client (`flutter_app/`):** 25 screens + reusable widgets (`availability_calendar_card`, `equipment_image_gallery`, `branded_splash_screen`, `owner/*`). Uses `supabase_flutter` for session management and `ApiService` (`http`) against Express REST APIs. Branded as **Krishi Sathi (`कृषि साथी`)** with offline bundled Poppins & Noto Sans Devanagari fonts.
- **Express Backend (`backend/`):** 10 route modules (`/api/auth`, `/api/equipment`, `/api/bookings`, `/api/payments`, `/api/reviews`, `/api/notifications`, `/api/complaints`, `/api/verifications`, `/api/maintenance`, `/api/admin`), centralized error handler, security headers (`X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`), Multer limits (5 MB images / 10 MB documents), magic-byte file signature validation, auth rate limiter, and booking expiry background worker.
- **Web Admin Portal (`backend/public/admin/`):** Responsive single-page dashboard served at `/admin/` sharing the exact same Express API & Supabase database as mobile `AdminShell`.
- **Supabase Database & Storage (`supabase/migrations/`):** PostgreSQL with RLS policies, RPCs (`create_booking`, `expire_stale_pending_bookings`), `owner_public_profiles` view, and 2 Storage buckets (`equipment-images` public, `verification-documents` private).
- **Notable Gap / Partial Features:**
  - `Forgot password?` button calls `ApiService.resetPassword(email)` (requires Supabase client config; real email delivery not tested).
  - `HomeScreen` available-equipment card renders a category icon placeholder instead of the uploaded equipment photo (`FindEquipmentScreen`, `EquipmentDetailsScreen`, and `OwnerEquipmentScreen` render actual uploaded photos).
  - Direct payment QR is explicitly labeled **Manual Payment QR (Direct to Owner)** containing JSON reference data; no automated eSewa/Khalti/Fonepay merchant settlement exists.

---

## 3. Supabase Database & Migration Status

Live read-only verification against `jupdxjdjwnbaweuftsig.supabase.co`:

| Table / View / Function / Bucket | Status | Notes |
|---|---|---|
| `profiles`, `equipment`, `equipment_images`, `equipment_availability`, `bookings`, `owner_payment_accounts`, `payments`, `reviews`, `notifications`, `complaints`, `user_verifications`, `maintenance_records`, `audit_logs`, `owner_public_profiles` | PASS | All 14 objects accessible via service role |
| Bucket `equipment-images` | PASS | `public: true`, 5 MB limit, `image/jpeg`, `image/png`, `image/webp` |
| Bucket `verification-documents` | PASS | `public: false`, 10 MB limit, `image/jpeg`, `image/png`, `application/pdf`, `image/webp` |
| RPC `expire_stale_pending_bookings()` | PASS | Returned HTTP `200`, result `0` |
| `20261226000000_verification_webp_mime.sql` | PASS | `image/webp` active on `verification-documents`; live WebP upload returned `201` and spoofed WebP returned `400` |
| `20261226120000_booking_farm_locations.sql` (`booking_locations` + `purge_expired_booking_locations()`) | WARNING | **NOT applied remotely** (`PGRST205`/`PGRST202`); API safely returns HTTP `503` until explicitly approved and applied |

No database reset, destructive SQL, or unapproved migration push was performed. All 3 pre-existing accounts remained untouched.

---

## 4. Realistic `DEMO_` Dataset Inventory

All demo records use the `DEMO_` prefix (no real personal data; generated passwords stored only in local ignored scratch storage and **never committed to Git**).

### Users (6 new `DEMO_` accounts; 9 total profiles in DB)
| Role | Name | Email | UUID |
|---|---|---|---|
| Farmer | `DEMO_Sita Poudel` | `demo.farmer1@krishisathi.test` | `a31ac9c1-b7f2-492a-881f-2dacc538c383` |
| Farmer | `DEMO_Bikash Tamang` | `demo.farmer2@krishisathi.test` | `8b4806bd-dce9-49a3-9ef5-d144b3f01c11` |
| Farmer | `DEMO_Kamala Rai` | `demo.farmer3@krishisathi.test` | `e972de16-0a71-4a9f-91e8-2ddab4668655` |
| Owner | `DEMO_Rajesh Chaudhary` | `demo.owner1@krishisathi.test` | `37bab016-c721-4a69-8b02-b56a7cfa6699` |
| Owner | `DEMO_Sunita Adhikari` | `demo.owner2@krishisathi.test` | `fc1e0ecd-b430-4cc6-9baf-534ae297789f` |
| Admin | `DEMO_Admin Evaluator` | `demo.admin@krishisathi.test` | `575d5dc6-0dda-4a10-8434-d7e2734e15dd` |

### Equipment (9 listings: 8 approved + 1 pending, all with uploaded images)
| Name | Type | District | Daily Rate (NPR) | Status | UUID |
|---|---|---|---|---|---|
| `DEMO_Mahindra 575 DI Tractor` | Tractor | Chitwan | 6,500 | approved (2 gallery images) | `3c76d69b-8fc5-4d80-bcdc-7b58c087646d` |
| `DEMO_Kubota Power Tiller 12HP` | Power Tiller | Kavrepalanchok | 2,800 | approved | `4e9cf18e-1ed1-49f3-8450-55ab72275bd5` |
| `DEMO_Yanmar Rice Transplanter` | Rice Transplanter | Rupandehi | 4,500 | approved | `ff622f41-3e04-41cf-9ab3-d920b200f693` |
| `DEMO_John Deere W70 Harvester` | Combine Harvester | Morang | 14,000 | approved | `c4d54be6-64ab-45ca-8cda-9880222ceccd` |
| `DEMO_Shaktiman Rotavator 6ft` | Rotavator | Sunsari | 3,500 | approved | `8b53f3ec-493c-4564-a35e-dfd86d1e1a72` |
| `DEMO_Honda WB30X Water Pump` | Water Pump | Jhapa | 1,400 | approved | `f0233249-e8be-4ed7-a7d2-21d220601c1d` |
| `DEMO_Sonalika Multi-Crop Thresher` | Thresher | Dang | 3,800 | approved | `4cc378d1-4938-47cc-b21a-15440e246eac` |
| `DEMO_National Seed Drill Machine` | Seed Drill | Kaski | 2,600 | approved | `e68989ec-8d42-409c-a4e5-385b69d9e356` |
| `DEMO_Sonalika Mini Tractor 20HP` | Tractor | Palpa | 4,200 | pending (for admin review) | `907d7bc4-f567-4e70-a1c9-32b804855f23` |

### Bookings, Payments & Supporting Records
- **Completed Booking:** `43b99c96-3943-452d-b1ec-0994e09b6268` (Tractor, Rs. 6,500, paid via simulated `DEMO-ESEWA-1001`, Payment `c307979f-db32-4a37-9c31-94b5612f58b8`, 5-star review attached)
- **Confirmed + Payment Submitted:** `aaa45db9-1b1e-4fc1-a3cc-c7af012c3613` (Power Tiller, Rs. 2,800, simulated `DEMO-KHALTI-2002`, Payment `7e4eaec9-945e-4210-8acd-bdf957127ce7`, awaiting owner confirmation)
- **Confirmed Unpaid (QR Ready):** `522dd247-4b91-4fac-93fb-6ae8b23231d3` (Water Pump, Rs. 1,400)
- **Pending:** `3dc661d2-6140-44f0-a507-ece9ba37e038` (Rice Transplanter, Rs. 4,500)
- **Cancelled:** `c76028be-7058-4e6c-b43d-33fe791c4d25` (Rotavator, Rs. 3,500)
- **Conflicting Booking Attempt:** Overlapping dates on Tractor (`2027-01-05` to `2027-01-07`) rejected with HTTP `409`.
- **Verifications:** Owner 1 approved WebP (`262a1dc1-815f-4556-b357-d73fa1894872`); Owner 2 pending PDF (`b8b6d9e2-176c-4213-81fb-50cdf619bb95`, signed URL generated for Admin only).
- **Maintenance:** 2 records (Tractor 500hr service + Water Pump impeller/spark plug).
- **Blackout Date:** Tractor blocked `2027-01-20` to `2027-01-22`.
- **Complaint:** 1 open complaint (`DEMO_Minor delay in pickup schedule`).

*(Cleanup note: delete `equipment` where `name LIKE 'DEMO_%'`, delete `profiles` / Auth users where `email LIKE 'demo.%@krishisathi.test'`, and remove corresponding storage objects under those user IDs.)*

---

## 5. Automated Backend & Live API Test Results

- **Backend unit tests (`npm test`):** **14/14 PASS** (`0` fail, `293 ms`) — covers pricing, payload validation, interval parsing, `23P01` exclusion mapping, PostgREST escaping, UUID checks, 0% commission QR builder, magic-byte file signature checks, RBAC middleware, rate limiter, payment security, and farm location API.
- **Live API E2E suite (against live Express + live Supabase):** **54 checks — 53 PASS, 1 WARNING, 0 FAIL**:
  - Health checks (`GET /`, `GET /test-db`): **PASS** (`200`)
  - Auth (`POST /auth/login`, `GET /auth/me`, `PUT /auth/me`, role escalation blocked): **PASS** (`200`/`400`)
  - Owner payment details (`PUT /payments/owner-details`): **PASS** (`200`)
  - Verifications (WebP upload `201`, PDF upload `201`, spoofed WebP rejected `400`, admin approve `200`, signed URL `200`, farmer blocked `403`): **PASS**
  - Equipment CRUD, search, province filter, sorting, locations, gallery upload, blackout, maintenance: **PASS** (`200`/`201`)
  - Booking lifecycle (create `201`, overlap rejected `409`, confirm, complete, cancel, unconfirmed QR blocked `400`): **PASS**
  - Payment lifecycle (`GET /qr` `commission_amount=0`, wrong amount rejected `400`, submit `200`, duplicate rejected `409`, cross-owner confirm blocked `403`, owner confirm `200`, `/payments/my` isolation): **PASS**
  - Reviews, complaints, notifications, audit logs, admin stats/users/equipment/bookings/payments/reports/reviews, invalid UUID `400`: **PASS**
  - Farm location API (`PUT /bookings/:id/location` while pending): **WARNING** (`HTTP 503` — expected until `20261226120000_booking_farm_locations.sql` is applied remotely).
- **Note on initial script mismatch:** The first pass hit 404/400 on test-script assumptions (`/payments/owner/details` vs `/payments/owner-details`, `signedUrl` vs `url`, same-day `start_date == end_date`), and calling `/location` post-confirm correctly returned `400`. Fixing the test script produced 53 PASS / 1 WARNING / 0 FAIL.

---

## 6. Flutter Build, Tests & Web Admin Verification

| Suite | Result | Details |
|---|---|---|
| `flutter analyze --no-fatal-infos` | PASS | **0 errors, 0 warnings**, 34 `info` deprecation notices (`package:flutter/material.dart` → `package:material_ui/material_ui.dart` in Flutter 3.47+) |
| `flutter test` | PASS | **6/6 tests passed** (before and after UI polish fixes) |
| `flutter build apk --debug` | PASS | Built in `10.5s` (`183 MB`) with `API_SERVER_URL=http://192.168.114.8:5000` and public `SUPABASE_URL` + `SUPABASE_PUBLISHABLE_KEY` (no secret key embedded) |
| `adb install -r` (`realme RMX5303`) | PASS | `Performing Streamed Install` → `Success`, launched `MainActivity` |
| Web Admin headless Brave (`1280x800` & `390x844`) | PASS | All 9 tabs loaded (`overview`, `users`, `equipment`, `verifications`, `bookings`, `payments`, `complaints`, `reviews`, `audit`); farmer rejected; **0 console errors, 0 JS exceptions, 0 unexpected network failures, `horizontalOverflow=false`** |

---

## 7. Live Device Workflow & Security Results

| Workflow / Test | Status | Evidence |
|---|---|---|
| Farmer login, session restore, logout | PASS | Live `realme RMX5303` over Wi-Fi (`192.168.114.8:5000`); session auto-restored across APK reinstall |
| Farmer browse, details, calendar, bookings, payment history, QR (0% fee), notifications | PASS | `phone_02`..`phone_07`, `phone_12` screenshots |
| Owner dashboard, incoming bookings, payment review buttons, equipment management | PASS | `phone_08`..`phone_10` screenshots (4 equipment, 2 requests, 1 review, 5.0/5 rating) |
| Mobile Admin Shell statistics parity with Web Admin | PASS | Both display identical live stats: `4` farmers, `3` owners, `1` pending, `8` approved, `5` bookings, `1` complaint, `NPR 6,500` verified |
| Public registration admin role escalation | PASS | Rejected `HTTP 400: Role must be farmer or owner` |
| Auth rate limiting | PASS | Triggered live during repeated runs (`HTTP 429: Too many authentication attempts. Please try again later.`) |
| Unauthenticated / Farmer / Owner access to `/admin/*` | PASS | `401` / `403` / `403` |
| Cross-farmer QR / Cross-owner payment confirmation / Farmer verification URL | PASS | All blocked `HTTP 403` |
| Payment amount tampering & duplicate submission | PASS | Rejected `HTTP 400` and `HTTP 409` |
| Spoofed WebP magic-byte verification upload | PASS | Rejected `HTTP 400` |
| Farmer Farm Location Sharing end-to-end DB persistence | WARNING | Blocked in live DB until `20261226120000_booking_farm_locations.sql` is applied (unit-tested with 2/2 backend suites passing) |
| Physical GPS prompt & manual map tile tap | NOT TESTED | Not driven via ADB coordinates; home screen did compute live `20.6 km away` from device/cached location |
| Simultaneous multi-device sync | NOT TESTED | Only 1 physical Android device connected (no emulator AVD available) |

---

## 8. Bugs Discovered & Fixed

| Bug / Defect | Root Cause | Fix Applied | Re-verified |
|---|---|---|---|
| **Phone login error (`Supabase is not configured...`)** | Debug APK was previously built without `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` | Rebuilt APK passing both public client config values alongside `API_SERVER_URL=http://192.168.114.8:5000` (secret key excluded) | **PASS** — Farmer, Owner & Admin all logged in live on phone |
| **Bottom nav tab wrap (`Notification` / `s`) on 720px phones** | `"Notifications"` label exceeded slot width in `NavigationBar` | Renamed 4th tab label to `"Alerts"` in `flutter_app/lib/screens/farmer_shell.dart` and `owner_shell.dart` | **PASS** — verified single-line in `phone_02_farmer_home.png` |
| **Off-center wrapped `CONFIRM PAYMENT` button text** | Multi-line `Text` inside `ElevatedButton` lacked center alignment | Added `textAlign: TextAlign.center` in `flutter_app/lib/screens/owner_bookings_screen.dart` | **PASS** — `flutter test` 6/6 + APK rebuilt |
| **Web Admin sidebar email mid-word break (`demo.ad` / `min@...`)** | `.admin-profile` used `word-break: break-all` | Changed to `overflow-wrap: anywhere` in `backend/public/admin/styles.css` | **PASS** — Brave Web Admin re-verified cleanly |

---

## 9. Remaining Issues

1. **Apply `20261226120000_booking_farm_locations.sql`** (pending user approval / Supabase SQL Editor) so live farm location sharing switches from `503` to persistent PostgreSQL storage with RLS.
2. **Gradle/AGP/Kotlin warnings** during Android build (Gradle `9.3.1` vs `9.5.0`, AGP `9.1.1` vs `9.3.1`, Kotlin `2.4.10` vs `2.4.20`) and 34 `info` deprecation notices for `package:material_ui/material_ui.dart` in Flutter 3.50.4.
3. **`HomeScreen` card thumbnails** currently render category icons rather than uploaded `image_url` photos.
4. **Release keystore signing** not configured (`flutter build apk --release` previously used debug signing).
5. **Local LAN IP drift:** APK embeds `http://192.168.114.8:5000`; rebuild with updated `API_SERVER_URL` whenever laptop Wi-Fi IP changes.

---

## 10. Captured Screenshots (`docs/screenshots/`)

| File | Description |
|---|---|
| `admin_01_login.png` | Web Admin Krishi Sathi login portal (desktop) |
| `admin_02_overview_desktop.png` | Web Admin overview KPIs (4 farmers, 3 owners, 1 pending, 8 approved, 5 bookings, 1 complaint, Rs. 6,500) |
| `admin_03_equipment_desktop.png` | Web Admin equipment approval queue (9 `DEMO_` rows) |
| `admin_04_bookings_desktop.png` | Web Admin bookings table (all 5 lifecycle states) |
| `admin_05_payments_desktop.png` | Web Admin direct payments table (`FEE: Rs. 0`, eSewa completed + Khalti submitted) |
| `admin_06_overview_mobile.png` | Web Admin responsive mobile view (`390x844`, zero overflow) |
| `phone_01_login.png` | Krishi Sathi login screen on `realme RMX5303` |
| `phone_02_farmer_home.png` | Farmer dashboard with `8 total`, live `20.6 km away`, fixed `Alerts` tab |
| `phone_03_find_equipment.png` | Equipment browse with photorealistic thresher & demo cards |
| `phone_04_equipment_details.png` | Equipment details view with NPR pricing & description |
| `phone_05_details_calendar.png` | Availability calendar + `Share Farm Location (Optional)` button |
| `phone_06_farmer_bookings.png` | Farmer bookings with `PAY VIA QR (0% FEE)` & completed booking |
| `phone_07_payment_history.png` | Farmer payment history (`NPR 6,500`, `Commission: NPR 0`, `DEMO-ESEWA-1001`) |
| `phone_08_owner_dashboard.png` | Owner dashboard (`4` equipment, `2` requests, `1` review, `5.0 / 5`) |
| `phone_09_owner_bookings.png` | Owner booking requests with submitted Khalti payment verification actions |
| `phone_10_owner_equipment.png` | Owner equipment list with Photos, Availability & Maintenance actions |
| `phone_11_admin_shell.png` | Mobile Admin Shell matching Web Admin stats identically |
| `phone_12_payment_qr.png` | Live Manual Payment QR screen (`Rs. 1400`, 0% commission disclaimer) |

---

## 11. Overall Project Readiness

**Assessment: Functionally Tested Locally & Ready for BSc CSIT Live Demonstration** (with `20261226120000_booking_farm_locations.sql` pending manual approval to activate live farm-location persistence).

- Core **Farmer**, **Equipment Owner**, **Mobile Admin**, and **Web Admin** workflows all execute live end to end across **Flutter (`realme RMX5303`) → Express (`192.168.114.8:5000`) → Supabase (`jupdxjdjwnbaweuftsig`)**.
- Strict **0% commission direct-payment model** and RBAC/security guards are enforced both in code and verified against live endpoints.
