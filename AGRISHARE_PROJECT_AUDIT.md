# AgriShare – Complete Project Progress Audit

**Audit Date:** 2026-12-20  
**Repository:** `/home/dhruva/Desktop/7th/New Folder/Agriculture_Equipment_Sharing`  
**Audited Scope:** `database/`, `backend/`, `flutter_app/`, platform configurations, and automated checks.

---

## Executive Summary & Environment Evidence

During inspection, the following safe, non-destructive verification checks were executed:

| Check | Result | Notes |
|---|---|---|
| Node.js syntax check (`node --check` on all `backend/*.js` and `backend/*/*.js`) | **Passed** | `All JS syntax OK` |
| Backend test suite (`npm --prefix backend test`) | **Passed (10 / 10)** | Unit tests + HTTP route/RBAC tests ran against **mocked** Supabase clients |
| Backend environment (`backend/.env`) | **Not configured for Supabase** | `Warning: SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, or SUPABASE_SECRET_KEY is not set in environment.` |
| Live Supabase PostgreSQL migration | **Not executed / Unverified** | `database/agrishare_supabase_initial_migration.sql` exists on disk only |
| Flutter SDK (`flutter`, `dart`) | **Unavailable in host PATH** | `flutter pub get`, `flutter analyze`, `flutter test`, and device builds could not be run here |
| Secret exposure scan (`flutter_app/`) | **Clean** | Zero `SUPABASE_SECRET_KEY`, `service_role`, or MySQL/bcrypt remnants found in `flutter_app/lib/` |

---

## A. Overall Project Status

**Honest Overall Completion: ~62%**

The project has completed its architectural migration from MySQL/custom-JWT to a **Hybrid Supabase** codebase (PostgreSQL migration SQL, Express API with Supabase Auth/Storage/RPC, and Flutter client with `supabase_flutter`, UUIDs, and 0% commission owner QR payments). However, it is **not submission- or production-ready yet** because:
1. The Supabase migration has **not been executed** against a live Supabase project, and `backend/.env` does not contain Supabase keys yet.
2. `flutter pub get`, `flutter analyze`, and `flutter test` have **not been run** after adding `supabase_flutter` and `qr_flutter` (`flutter` is absent on this machine, and `pubspec.lock` / `android/local.properties` still reflect the prior Windows environment).
3. The **Admin Flutter UI** and several supporting workflows (`complaints`, `user_verifications`, `equipment_availability` calendar, `maintenance_records`, interactive `flutter_map` view) have database tables (and partial backend APIs) but **no Flutter screens**.
4. The QR payment system generates an **AgriShare JSON QR payload** (manual wallet copy + manual owner confirmation), not an EMVCo / NepalQR / wallet-native scannable QR.

---

## B. Feature Completion Matrix

| Feature | Status | Evidence / File | Remaining Work |
|---|---|---|---|
| **Authentication** | **PARTIAL** | `backend/middleware/authenticate.js`, `backend/controllers/authController.js`, `flutter_app/lib/main.dart`, `flutter_app/lib/services/api_service.dart`, `flutter_app/lib/screens/login_screen.dart`, `flutter_app/lib/screens/register_screen.dart` | Configure Supabase keys in `backend/.env` and Flutter `--dart-define`; verify live signup, email confirmation, session restore, and password reset flow |
| **Farmer Module** | **PARTIAL** | `flutter_app/lib/screens/home_screen.dart`, `find_equipment_screen.dart`, `equipment_details_screen.dart`, `my_bookings_screen.dart`, `booking_qr_payment_screen.dart`, `notification_screen.dart` | Build interactive `flutter_map` discovery, district/municipality filter UI, availability calendar view, complaint submission UI, and mark-read on notification tap |
| **Owner Module** | **PARTIAL** | `flutter_app/lib/screens/owner_dashboard_screen.dart`, `owner_equipment_screen.dart`, `owner_bookings_screen.dart`, `owner_payment_details_screen.dart` | Add `equipment_availability` blackout UI, `maintenance_records` UI, `user_verifications` document upload UI, and fix dashboard booking date display mismatch |
| **Admin Module** | **PARTIAL** | `backend/controllers/adminController.js`, `backend/routes/adminRoutes.js` | Build Flutter/Web Admin UI (currently `admin` routes to `OwnerShell`), add review moderation endpoint (`DELETE /api/admin/reviews/:id`), and add user verification approval endpoint |
| **Database** | **PARTIAL** | `database/agrishare_supabase_initial_migration.sql` | Execute migration on live Supabase; add scheduled expiration job for stale `pending` bookings (`expires_at`); remove/archive legacy `database/agriculture_equipment.sql` |
| **Payment System** | **PARTIAL** | `backend/controllers/paymentController.js`, `backend/routes/paymentRoutes.js`, `flutter_app/lib/screens/owner_payment_details_screen.dart`, `booking_qr_payment_screen.dart` | Block duplicate `"I HAVE PAID"` submissions while `status = 'submitted'`; restrict payment to `confirmed` bookings (or clarify policy); optionally generate EMVCo/NepalQR-compatible QR payloads |
| **Security** | **PARTIAL** | `database/agrishare_supabase_initial_migration.sql` (RLS + triggers), `backend/middleware/authenticate.js`, `authorize.js`, `rateLimit.js`, `backend/routes/equipmentRoutes.js` | Test RLS policies against live Supabase; configure `backend/.env`; add image magic-byte validation; prevent duplicate payment notification spam; clean orphaned draft Storage uploads |
| **Testing** | **PARTIAL** | `backend/tests/backend.test.js` (10/10 mocked tests pass), `flutter_app/test/widget_test.dart` | Run `flutter pub get`, `flutter analyze`, `flutter test`, live Supabase DB/RLS integration tests, and physical Android/iOS device testing |

---

## C. Completed Work

### 1. Database Migration Blueprint (`database/agrishare_supabase_initial_migration.sql`)
- **13 PostgreSQL tables** (12 blueprint tables + `owner_payment_accounts`) with UUID primary keys, `TIMESTAMPTZ`, `NUMERIC`, foreign keys, and `CHECK` constraints:
  - `profiles`, `equipment`, `equipment_images`, `equipment_availability`, `bookings`, `owner_payment_accounts`, `payments`, `reviews`, `notifications`, `complaints`, `user_verifications`, `maintenance_records`, `audit_logs`.
- **Concurrency-safe double-booking prevention**:
  - `btree_gist` extension + `bookings_no_overlap` exclusion constraint (`EXCLUDE USING gist (equipment_id WITH =, tstzrange(start_at, end_at, '[)') WITH &&) WHERE (status IN ('pending', 'confirmed'))`).
  - `public.create_booking(...)` `SECURITY DEFINER` RPC locks the equipment row (`FOR UPDATE`), verifies farmer role, equipment approval/availability, blackout windows, calculates authoritative hourly/daily totals, inserts booking with `expires_at = now() + interval '24 hours'`, and inserts notifications for both parties. Execution is revoked from `anon`/`authenticated` and granted only to `service_role`.
- **Database Triggers & Security Helpers**:
  - `handle_new_user()` creates `profiles` on `auth.users` signup while locking self-registration roles to `'farmer'` or `'owner'`.
  - `protect_profile_privileged_fields()`, `protect_equipment_approval_fields()`, `validate_booking_status_transition()`, `protect_notification_fields()`, `validate_review_booking()`.
  - `owner_public_profiles` view exposing `id, name, profile_image, is_verified, created_at` without exposing `email` or `phone`.
- **Storage & Realtime**:
  - `equipment-images` (public read, 5 MB, JPEG/PNG/WebP) and `verification-documents` (private, 10 MB, JPEG/PNG/PDF) with folder-scoped `storage.objects` policies.
  - `notifications` and `bookings` added to `supabase_realtime` publication when present.

### 2. Express Backend (`backend/`)
- **Supabase Integration** (`backend/config/supabase.js`): Dual-client setup (`supabasePublic` with publishable/anon key for JWT verification/auth; `supabaseAdmin` with secret/service-role key for RPCs and privileged writes).
- **Auth & RBAC Middleware**: `authenticate` + `optionalAuthenticate` (`backend/middleware/authenticate.js`), `authorize(...roles)` (`backend/middleware/authorize.js`), and sliding-window `createRateLimiter` (`backend/middleware/rateLimit.js`) on `/api/auth/login` and `/api/auth/register`.
- **Equipment & Images** (`backend/controllers/equipmentController.js`, `backend/routes/equipmentRoutes.js`):
  - Supports `rental_type` (`hourly`, `daily`, `both` — normalized from Flutter labels) and conditional price validation (`price_per_hour > 0` and/or `price_per_day > 0`).
  - Supports direct `image_path` (from Flutter Storage upload) and `multer.memoryStorage()` fallback (5 MB limit, JPEG/PNG/WebP filter) uploading to `equipment-images`.
  - Enriches listings with `owner_public_profiles`, `equipment_images`, and review aggregates.
- **Bookings, Reviews, Notifications**:
  - `bookingController.js` calls `create_booking` RPC, maps `23P01` to HTTP `409`, reveals `owner_phone` on `GET /api/bookings/my` only when `status` is `'confirmed'` or `'completed'`, and attaches `latest_payment` on `GET /api/bookings/owner`.
  - `reviewController.js` enforces completed booking ownership and handles `23505` duplicate booking reviews (`409`).
  - `notificationController.js` supports listing, unread filtering, single read, and mark-all-read.
- **Direct 0% Commission QR Payments** (`backend/controllers/paymentController.js`, `backend/routes/paymentRoutes.js`):
  - Owner CRUD (`GET/PUT /api/payments/owner-details`) with method-specific validation (`esewa`, `khalti`, `fonepay`, `bank`).
  - Dynamic booking QR payload (`GET /api/payments/booking/:bookingId/qr`) with `commission_amount: 0`.
  - Farmer submission (`POST /api/payments/booking/:bookingId/submit`) and owner confirmation/rejection (`PUT /api/payments/:paymentId/confirm`).
- **Admin API** (`backend/controllers/adminController.js`, `backend/routes/adminRoutes.js`):
  - `GET /api/admin/dashboard`, `GET /api/admin/users`, `PUT /api/admin/users/:id/status`, `GET /api/admin/equipment`, `PUT /api/admin/equipment/:id/approve`, `PUT /api/admin/equipment/:id/reject`, `GET /api/admin/bookings`, `GET /api/admin/payments`, `GET /api/admin/reports`, `PUT /api/admin/reports/:id/status` with `audit_logs` writes.

### 3. Flutter Application (`flutter_app/lib/`)
- Migrated from `SharedPreferences` + integer IDs + MySQL HTTP auth to `supabase_flutter` + UUID `String` IDs + `AppConfig` (`--dart-define`).
- Direct image upload to Supabase Storage `equipment-images` in `ApiService` (`uploadBinary` via `XFile.readAsBytes()`).
- Hourly and daily booking interval selection with price estimation and `try/catch` error handling in `equipment_details_screen.dart`.
- Owner payment details editor + live QR preview (`owner_payment_details_screen.dart`), farmer QR payment screen (`booking_qr_payment_screen.dart`), and owner payment confirm/reject cards (`owner_bookings_screen.dart`).
- Realtime notification listener (`notificationsStream()`) with polling fallback in `notification_screen.dart`.
- Updated `AndroidManifest.xml` (`INTERNET`, `usesCleartextTraffic="true"`, `UCropActivity`) and `ios/Runner/Info.plist` (location, camera, photo library descriptions).

---

## D. Incomplete Work

1. **Supabase Live Execution & Environment Setup**:
   - `backend/.env` does not have `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, or `SUPABASE_SECRET_KEY`.
   - `database/agrishare_supabase_initial_migration.sql` has not been executed in Supabase SQL Editor.
2. **Flutter Build, Dependency Resolution & Web Cropping**:
   - `flutter pub get` has not been run since adding `supabase_flutter: ^2.9.0` and `qr_flutter: ^4.1.0` (`flutter_app/pubspec.lock` is stale).
   - `flutter_app/android/local.properties` still contains Windows paths (`C:\Users\USER\AppData\Local\Android\sdk`, `C:\src\flutter`).
   - `owner_dashboard_screen.dart` uses `ImageCropper` with `WebUiSettings`, but `flutter_app/web/index.html` lacks `cropperjs` JS/CSS includes.
3. **Admin Module (Backend-Only)**:
   - Backend `/api/admin/*` routes exist, but there is **no Admin dashboard or moderation UI** in `flutter_app/`. Currently `main.dart` and `login_screen.dart` route `'admin'` users into `OwnerShell`.
4. **Booking Expiration Lifecycle**:
   - `bookings.expires_at` is populated (`now() + 24 hours`), and an index `idx_bookings_expires_at` exists, **but no cron job / `pg_cron` / backend sweeper expires stale `pending` bookings**.
5. **Payment Workflow Refinements**:
   - QR generation outputs an internal AgriShare JSON payload (`buildAgriShareQrPayload`), not a NepalQR / EMVCo / provider-native scannable QR string.
   - `owner_bookings_screen.dart` rejects payments without prompting for a `reason`, and `submitBookingPayment` does not block duplicate submissions while `status = 'submitted'`.
6. **Partially Wired Discovery & Notification UX**:
   - `home_screen.dart` uses generic icons (`equipmentIconBox`) instead of uploaded `EquipmentVisual` photos.
   - `find_equipment_screen.dart` only uses keyword `search`, ignoring `province`, `district`, `municipality`, and `type` query filters supported by `ApiService.equipment(...)`.
   - `notification_screen.dart` does not mark notifications as read when tapped and lacks a "Mark all read" button.

---

## E. Missing Features

1. **Flutter Admin Dashboard & Moderation UI**: No screens to approve/reject pending equipment, manage users/verifications, review complaints, view platform stats, or inspect `audit_logs`.
2. **Admin Endpoints for Reviews & User Verifications**:
   - No `DELETE /api/admin/reviews/:id` route/controller (despite `reviews_delete_admin` RLS policy).
   - No `PUT /api/admin/verifications/:id` endpoint to approve/reject `user_verifications` and set `profiles.is_verified = true`.
3. **Interactive Map Discovery UI**: `flutter_map` and `latlong2` are in `pubspec.yaml`, and `equipment` stores `latitude`/`longitude`, but no map screen or marker picker exists in `flutter_app/lib/`.
4. **Equipment Availability Calendar UI & API**: `equipment_availability` table exists and `create_booking` checks it, but neither Express nor Flutter has endpoints/UI for owners to block dates or farmers to view booked/blocked slots on a calendar.
5. **Complaints / Disputes API & UI**: `complaints` table exists and `adminController` reads it, but farmers/owners have no `POST /api/complaints` or `GET /api/complaints/my` endpoints or Flutter screens.
6. **User Verification Document Upload API & UI**: `verification-documents` bucket and `user_verifications` table exist, but no backend endpoints or Flutter upload screens exist.
7. **Equipment Maintenance Records API & UI**: `maintenance_records` table exists with RLS, but no backend endpoints or Flutter UI exist.
8. **Push Notifications (FCM)**: Blueprint includes Firebase Cloud Messaging for background/closed-app alerts; not implemented.
9. **Password Reset / Forgot Password Flow**: `LoginScreen` has no forgot-password / Supabase reset flow.
10. **Flutter Integration & Live API Tests**: No live Supabase tests, no Flutter widget/integration tests beyond the unauthenticated launch smoke test.

---

## F. Bugs and Technical Problems

### Critical / High

1. **New Owner Equipment Invisible Until Admin Approval — With No Admin UI** (`backend/controllers/equipmentController.js:345`, `backend/controllers/equipmentController.js:227`, `flutter_app/lib/main.dart:64-66`)
   - Owners create listings with `listing_status = 'pending'`. `GET /api/equipment` only returns `listing_status = 'approved'`. Because there is no Admin UI in `flutter_app/` (`admin` routes to `OwnerShell`), owners cannot get listings approved through the app.
2. **Expired Pending Bookings Block Equipment Indefinitely** (`database/agrishare_supabase_initial_migration.sql:196-199`, `:800`, `:813`)
   - `bookings_no_overlap` blocks `WHERE (status IN ('pending', 'confirmed'))`, and `create_booking` sets `expires_at = now() + interval '24 hours'`. Nothing transitions expired `pending` rows to `'cancelled'`, so unconfirmed expired bookings permanently block those time slots.
3. **Duplicate Payment Submissions & Notification Spam** (`backend/controllers/paymentController.js:372-415`)
   - `submitBookingPayment` checks `existingPayment.status !== 'completed'` (`line 381`). If a farmer taps `"I HAVE PAID"` repeatedly while `status === 'submitted'`, the server updates the row and inserts another `"Payment Confirmation Needed"` notification every time. It should reject with `409` if `existingPayment.status === 'submitted'`.
4. **QR Payment Allowed on Unconfirmed (`pending`) Bookings** (`backend/controllers/paymentController.js:212`, `:323`; `flutter_app/lib/screens/my_bookings_screen.dart:491`)
   - Both backend and UI allow generating QR and submitting payment while `booking.status === 'pending'` (before the owner confirms equipment availability).
5. **QR Payload Format Not Wallet-Scannable** (`backend/controllers/paymentController.js:27-53`)
   - `buildAgriShareQrPayload` encodes custom JSON (`{"app":"AgriShare",...}`). Nepali wallet apps (eSewa, Khalti, Fonepay, banking apps) expect provider-specific or EMVCo/NepalQR strings; scanning this JSON in a wallet app will not initiate payment directly—farmers must copy account IDs manually.
6. **Dashboard Booking Card Field Name Mismatch** (`flutter_app/lib/screens/owner_dashboard_screen.dart:2059-2075`)
   - `_bookingRequestsSection` reads `booking['booking_date']` and `booking['start_time']`/`booking['end_time']`, whereas `bookingController.js:256-267` returns `start_at`, `end_at`, `start_date`, `end_date`. As a result, owner dashboard booking cards show `"Date not provided"` and `"Daily booking"` instead of actual intervals.

### Medium / Low

7. **Orphaned Storage Uploads on Failed Equipment Creation** (`flutter_app/lib/services/api_service.dart:475-490`)
   - `addEquipment` uploads the image to `equipment-images/<owner_uuid>/draft-<ts>/...` *before* `POST /api/equipment` validates fields. If the API call fails (`400`/`403`/`500`), the uploaded file remains orphaned in Storage. Also, `contentType: 'image/jpeg'` (`line 456`) is hardcoded even if PNG/WebP is picked.
8. **Missing Magic-Byte Image Verification** (`backend/routes/equipmentRoutes.js:21-33`)
   - Multer checks `file.mimetype` and extension, which can be spoofed in HTTP headers; inspecting file magic bytes before uploading to Storage would harden uploads.
9. **Owner `findEquipment` & `home_screen` Filter Gaps** (`flutter_app/lib/screens/home_screen.dart:175-183`, `flutter_app/lib/screens/find_equipment_screen.dart:33-45`, `backend/controllers/equipmentController.js:250-254`)
   - `HomeScreen.openCategory` passes `initialSearch: category` (`'Tiller'`, `'Tractor'`, etc.), which relies on `ilike` rather than exact `type` filtering, and `owner_name` is no longer included in `GET /api/equipment` search.
10. **Notification Read State Not Updated on Tap** (`flutter_app/lib/screens/notification_screen.dart:463-467`)
    - Tapping a notification opens the popup without calling `ApiService.markNotificationRead(id)` or displaying unread styling (`is_read`).
11. **Missing `cropperjs` Scripts in Web Build** (`flutter_app/lib/screens/owner_dashboard_screen.dart:143-163`, `flutter_app/web/index.html`)
    - `image_cropper` on Flutter Web requires `cropperjs` CSS/JS in `web/index.html`.
12. **Stale Legacy Artifacts & Docs**
    - `database/agriculture_equipment.sql` (old MySQL schema), `README_FIRST.txt` (still documents SQLyog + MySQL), `backend/uploads/` (empty legacy folder), and unused `flutter_map`/`latlong2`/`url_launcher` dependencies in `pubspec.yaml`.
13. **Android Release Signing & Local Properties**
    - `flutter_app/android/app/build.gradle.kts:31` uses debug signing for release builds; `flutter_app/android/local.properties` points to Windows SDK paths.

---

## G. Database and API Mapping

### Database Tables ↔ Backend Endpoints ↔ Flutter Screens

| Database Table / View | Express Endpoints | Flutter Screens / Services |
|---|---|---|
| `auth.users` & `profiles` | `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/auth/me`, `GET/PUT /api/admin/users*` | `ApiService` (`Supabase Auth` + `profiles`), `login_screen.dart`, `register_screen.dart`, `profile_screen.dart`, `main.dart` (`_AuthGate`) |
| `owner_public_profiles` (View) | Joined in `GET /api/equipment`, `GET /api/equipment/:id`, `GET /api/equipment/owner/mine` | `home_screen.dart`, `find_equipment_screen.dart`, `equipment_details_screen.dart` |
| `equipment` & `equipment_images` | `GET /api/equipment`, `GET /api/equipment/:id`, `GET /api/equipment/owner/mine`, `POST /api/equipment`, `PUT /api/equipment/:id`, `DELETE /api/equipment/:id`, `GET/PUT /api/admin/equipment*` | `home_screen.dart`, `find_equipment_screen.dart`, `equipment_details_screen.dart`, `owner_dashboard_screen.dart`, `owner_equipment_screen.dart`, `equipment_visual.dart`, `ApiService` (Storage upload) |
| `equipment_availability` | Checked in `create_booking` RPC (`POST /api/bookings`) | **No backend CRUD endpoints or Flutter UI** |
| `bookings` | `POST /api/bookings`, `GET /api/bookings/my`, `GET /api/bookings/owner`, `PUT /api/bookings/:id/status`, `GET /api/admin/bookings` | `equipment_details_screen.dart`, `my_bookings_screen.dart`, `owner_bookings_screen.dart`, `owner_dashboard_screen.dart` |
| `owner_payment_accounts` | `GET /api/payments/owner-details`, `PUT /api/payments/owner-details`, read in `GET /api/payments/booking/:bookingId/qr` | `owner_payment_details_screen.dart`, `booking_qr_payment_screen.dart`, `owner_dashboard_screen.dart`, `owner_bookings_screen.dart`, `profile_screen.dart` |
| `payments` | `GET /api/payments/booking/:bookingId/qr`, `POST /api/payments/booking/:bookingId/submit`, `PUT /api/payments/:paymentId/confirm`, `GET /api/payments/my`, `GET /api/admin/payments` | `booking_qr_payment_screen.dart`, `my_bookings_screen.dart`, `owner_bookings_screen.dart` |
| `reviews` | `GET /api/reviews/equipment/:equipmentId`, `POST /api/reviews` | `equipment_details_screen.dart`, `my_bookings_screen.dart`, `owner_equipment_screen.dart`, `owner_dashboard_screen.dart` |
| `notifications` | `GET /api/notifications`, `GET /api/notifications/unread`, `PUT /api/notifications/:id/read`, `PUT /api/notifications/read-all` | `farmer_shell.dart`, `owner_shell.dart`, `notification_screen.dart` (also Supabase Realtime stream) |
| `complaints` | `GET /api/admin/reports`, `PUT /api/admin/reports/:id/status` | **No Farmer/Owner/Admin Flutter UI** |
| `user_verifications` | `GET /api/admin/reports` (read-only) | **No Upload/Approval API or Flutter UI** |
| `maintenance_records` | *None* | **No Backend API or Flutter UI** |
| `audit_logs` | Written in `adminController.js` | **No Read API or Admin Flutter UI** |

---

## H. Remaining Development Roadmap

### 1. Critical Fixes
- **[Critical]** Set up live Supabase project, execute `database/agrishare_supabase_initial_migration.sql`, and configure `backend/.env` with `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `SUPABASE_SECRET_KEY`.
- **[Critical]** Run `flutter pub get`, `flutter analyze`, and `flutter test` on your Flutter machine; update `android/local.properties` to your local SDK paths.
- **[Critical]** Prevent duplicate `submitted` payment requests in `paymentController.js` (`409` if already `submitted`) and decide whether payment is restricted to `confirmed` bookings only.
- **[Critical]** Fix `_bookingRequestsSection` date/time keys in `owner_dashboard_screen.dart` (`start_date`/`end_date`/`start_at`/`end_at`).

### 2. Backend Development
- **[High]** Add automatic expiration handling for stale `pending` bookings (`expires_at < now()` via `pg_cron` or scheduled backend cleanup) so abandoned requests do not block calendar slots.
- **[High]** Add admin endpoints for deleting/moderating reviews (`DELETE /api/admin/reviews/:id`), reviewing `user_verifications` (`PUT /api/admin/verifications/:id`), and viewing `audit_logs` (`GET /api/admin/audit-logs`).
- **[High]** Add endpoints for `complaints` (`POST /api/complaints`, `GET /api/complaints/my`), `equipment_availability` (`GET/POST/DELETE /api/equipment/:id/availability`), and `user_verifications` (`POST /api/verifications`).
- **[Medium]** Add `maintenance_records` endpoints and optional `owner_name` search support in `GET /api/equipment`.

### 3. Database & Security
- **[Critical]** Run live RLS verification tests for all 3 roles (`farmer`, `owner`, `admin`) and `anon` (confirming denied operations fail as expected).
- **[High]** Add image magic-byte validation on `POST/PUT /api/equipment` multipart uploads and clean up draft Storage objects if equipment creation fails.
- **[Medium]** Add a helper SQL function or trigger to cascade-mark `profiles.is_verified = true` when a `user_verifications` record is approved.
- **[Low]** Archive or remove legacy `database/agriculture_equipment.sql` and update `README_FIRST.txt` for Supabase setup.

### 4. Flutter Development
- **[Critical]** Build the **Admin Dashboard UI** (approve/reject pending equipment listings so owner listings appear in farmer search, manage users, resolve complaints, verify owners).
- **[High]** Implement **Interactive Map Discovery** using `flutter_map` + `latlong2` + `geolocator` and add province/district/municipality filters to `find_equipment_screen.dart`.
- **[High]** Add **Equipment Availability Calendar UI** (show booked/blocked intervals on `equipment_details_screen.dart` and owner blackout management).
- **[High]** Add **Complaints Submission UI** (from booking details) and **Owner Verification Upload UI** (uploading to private `verification-documents` bucket).
- **[Medium]** Update `notification_screen.dart` to mark notifications read on tap, add "Mark all read", and show unread badges on `NavigationBar`.
- **[Medium]** Show equipment photos in `home_screen.dart` cards and add `cropperjs` scripts to `web/index.html` if Flutter Web cropping is needed.

### 5. Payment Integration
- **[High]** Clarify and clearly label the QR model in UI/docs: current QR is an **AgriShare JSON payload** paired with **manual farmer submission and manual owner confirmation** (0% commission, not gateway-verified).
- **[Medium]** Support NepalQR / EMVCo or provider-compatible QR string formatting where supported by eSewa/Khalti/Fonepay, and optionally add receipt image upload to a private bucket if owners need screenshot proof.
- **[Low]** Add rejection reason dialog in `owner_bookings_screen.dart` when owner clicks `REJECT` on a submitted payment.

### 6. Testing
- **[Critical]** Run end-to-end tests against a live Supabase project: registration, login, equipment upload + approval, concurrent double-booking attempt (`409`), QR generation, payment submit + confirm, and completed-booking review.
- **[High]** Add Flutter widget & integration tests for login/register, booking screen, QR payment screen, and owner dashboard.
- **[High]** Test Android APK on a physical device and emulator (GPS permissions, camera/gallery cropper, cleartext/HTTPS API calls).

### 7. Final Deployment
- **[High]** Deploy Express API behind HTTPS, configure production `CORS` origins and `APP_BASE_URL`, remove `usesCleartextTraffic="true"` for release Android builds, and configure release keystore signing in `android/app/build.gradle.kts`.
- **[Medium]** Enable automated Supabase database backups and review production logging.

---

## I. Recommended Next Step

**Execute and verify `database/agrishare_supabase_initial_migration.sql` on a live Supabase project, populate `backend/.env`, and run `flutter pub get` + `flutter analyze` on your Flutter environment.**

Everything else—testing live Auth, RLS, Storage uploads, `create_booking` concurrency protection, and the 0% commission QR payment flow—depends on connecting the migrated code to a real Supabase instance and verifying the Flutter client compiles cleanly. Immediately after that connection test passes, fix the duplicate payment submission guard (`paymentController.js:381`) and build the **Admin approval UI** so newly added equipment can be approved inside the app.
