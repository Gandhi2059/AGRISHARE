# Krishi Sathi (`कृषि साथी`) — Farmer Farm Location Sharing Report

**Date:** 2026-12-26
**Repository:** `/home/dhruva/Desktop/Agriculture_Equipment_Sharing`
**Map Provider:** **OpenStreetMap** via existing `flutter_map: ^8.3.2`, `latlong2: ^0.10.1`, `geolocator: ^14.1.2`, and `url_launcher: ^6.3.2` (**zero new packages, zero API keys or secrets required**).
**Remote Supabase Status:** No reset, no data deletion, **migration NOT pushed** (awaiting explicit approval).

---

## 1. Architecture & Privacy Design

- **Dedicated Table (`public.booking_locations`)** — 1:1 with `bookings` (`booking_id UNIQUE REFERENCES bookings(id) ON DELETE CASCADE`) so farmer farm coordinates never touch or leak through public `equipment` endpoints.
- **Explicit Consent:** Both backend (`bookingLocationController.js`) and database CHECK (`consent_given = TRUE`) require explicit farmer consent before storing coordinates.
- **No Background Tracking:** Only foreground, single-shot `Geolocator.getCurrentPosition()` triggered explicitly when the farmer taps **Use Current GPS**. Zero continuous/background listeners.
- **Strict Authorization (Backend + RLS):**
  - `GET /api/bookings/:id/location` — Only booking's farmer, booked equipment's owner, or admin (`401`/`403` otherwise).
  - `PUT /api/bookings/:id/location` — Only booking's farmer, **and only while `booking.status === 'pending'`** (`400` after confirmation/completion).
  - `DELETE /api/bookings/:id/location` — Only booking's farmer (revoke anytime) or admin (`403` for owners/others).
- **Retention & Cleanup:** Sets `retention_until` to **30 days after booking end date**; migration includes `purge_expired_booking_locations()` SECURITY DEFINER RPC (service-role only) for scheduled purging.
- **Minimal Logging:** Backend controller never logs latitude/longitude coordinates.
- **Pending Table Guard:** Until the migration is approved and applied, the API safely returns HTTP `503` with a clear message instead of crashing or mocking data.

---

## 2. Files Created / Updated

- **SQL Migration (NOT pushed):** `supabase/migrations/20261226120000_booking_farm_locations.sql`
- **Backend API:**
  - `backend/controllers/bookingLocationController.js` (`GET`/`PUT`/`DELETE`, validation, RBAC, 6-decimal rounding, retention timestamp)
  - `backend/routes/bookingRoutes.js` (wired `/:id/location` routes)
  - `backend/tests/farmLocation.test.js` (2 test suites, 15+ assertions)
- **Flutter UI:**
  - `flutter_app/lib/services/api_service.dart` (`getBookingLocation`, `saveBookingLocation`, `deleteBookingLocation`)
  - `flutter_app/lib/screens/farm_location_picker_screen.dart` (OpenStreetMap pin tap, single-shot foreground GPS with graceful denial message, Province/District/Municipality/Ward 1–35/Landmark form, live preview card, explicit consent checkbox)
  - `flutter_app/lib/screens/booking_location_viewer_screen.dart` (OpenStreetMap marker, address, coordinates, source, retention date, **Open Directions** button via `geo:` / OSM fallback, farmer Update/Remove controls)
  - `flutter_app/lib/screens/equipment_details_screen.dart` (optional **Share Farm Location** attachment during booking)
  - `flutter_app/lib/screens/my_bookings_screen.dart` (**Farm Location** button to view/edit/remove)
  - `flutter_app/lib/screens/owner_bookings_screen.dart` (**View Shared Farm Location** button)

---

## 3. Verification Results

| Test / Check | Result | Details |
|---|---|---|
| `node --check` on new/changed backend files | **PASS** | Clean syntax |
| `npm --prefix backend test` | **PASS (14 / 14)** | Includes `validateFarmLocationPayload` + full Express RBAC/privacy/lifecycle integration test |
| Consent missing (`consent_given: false`) | **PASS** | Rejected (`400`) |
| Invalid coordinates (`lat > 90`, `lng < -180`) | **PASS** | Rejected (`400`) |
| Invalid ward (`40`) & invalid source (`background_tracker`) | **PASS** | Rejected (`400`) |
| Unauthenticated / Farmer B / Owner B (cross-owner) | **PASS** | `401` / `403` / `403` |
| Booked equipment owner (`owner-a`) view | **PASS** | `200` with address & coordinates |
| Public `GET /api/equipment` privacy check | **PASS** | `latitude` and `longitude` absent (`undefined`) |
| Owner overwrite / delete rejection | **PASS** | `403` / `403` |
| Farmer update while `pending` → blocked after `confirmed` | **PASS** | `200` → `400` |
| Farmer delete / revoke location | **PASS** | `200`; subsequent GET returns `location: null` |
| `flutter analyze --no-fatal-infos` | **PASS (0 errors, 0 warnings)** | `34 info` (Flutter 3.47+ `material_ui` deprecation only) |
| `flutter test` | **PASS (6 / 6)** | All unit & widget tests passed |
| `flutter build apk --debug` | **PASS** | Rebuilt `app-debug.apk` in `11.3s` |
| Live Supabase table push & physical GPS denial/grant UI test | **BLOCKED / PENDING** | Awaits explicit approval to push `20261226120000_booking_farm_locations.sql` and manual tap test on Android device |

---

## 4. Pending Migration Preview (Approval Required)

File: `supabase/migrations/20261226120000_booking_farm_locations.sql`
- Creates **one new table** `public.booking_locations` (plus indexes, `updated_at` trigger, RLS policies, and `purge_expired_booking_locations()` RPC).
- **Zero existing tables modified, zero data deleted, zero resets.**
- Confirm explicitly if you want me to apply it to Supabase project `jupdxjdjwnbaweuftsig` (or run it in Supabase SQL Editor).
