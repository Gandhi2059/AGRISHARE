# AgriShare – Deployment Guide

## 1. Supabase Database Migrations

Project reference: `jupdxjdjwnbaweuftsig`

Migrations in `supabase/migrations/`:
1. `20261220000000_initial_schema.sql` — **Applied & Verified Live** (`14/14` tables/views, `2/2` buckets).
2. `20261220021500_payment_security_constraints.sql` — **Applied & Verified Live** (confirmed partial unique index rejects duplicate active payment with PostgreSQL `23505`).
3. `20261220023000_booking_expiry_and_security.sql` — **Applied & Verified Live** (confirmed `expire_stale_pending_bookings()` RPC exists and profile verification sync works).
4. `20261226000000_verification_webp_mime.sql` — **Created on disk, NOT applied yet** (adds `image/webp` to `verification-documents` Storage bucket `allowed_mime_types` to match backend & Flutter validation).

Apply the new pending migration once explicitly approved (requires Supabase CLI + DB password, or run in Supabase SQL Editor):
```bash
cd /home/dhruva/Desktop/Agriculture_Equipment_Sharing
supabase migration list
supabase db push --dry-run
supabase db push
```

> Do **not** modify already-applied migrations or reset the remote database.

## 2. Backend & Web Admin Dashboard Deployment

The Express backend serves both the REST API (`/api/*`) and the responsive Web Admin Dashboard (`/admin/`).

```bash
cd /home/dhruva/Desktop/Agriculture_Equipment_Sharing/backend
npm install --omit=dev
npm start
```

- Health check: `GET http://HOST:5000/`
- Database check: `GET http://HOST:5000/test-db`
- Web Admin Dashboard: `http://HOST:5000/admin/`

**Production recommendations:**
- Terminate TLS/HTTPS at a reverse proxy (Nginx, Caddy, Render, Railway, Fly.io, etc.).
- Restrict `CORS_ORIGIN` to your exact frontend origins.
- Schedule regular Supabase PostgreSQL backups from the Supabase Dashboard.
- Monitor `audit_logs` and backend logs for `expire_stale_pending_bookings` sweeps.

## 3. Admin Account Provisioning

Public registration strictly rejects `role = 'admin'` (both in Express `authController.js` and via the `handle_new_user()` PostgreSQL trigger).

To promote a trusted existing Supabase Auth user to admin:
1. Create the user normally in Supabase Auth (or register via the app).
2. In Supabase SQL Editor, run:
```sql
UPDATE public.profiles
SET role = 'admin', status = 'active', is_verified = TRUE
WHERE email = 'your-admin@example.com';
```

## 4. Flutter Android Build & Physical Device Installation (Garuda Linux)

```bash
export PATH="/home/dhruva/flutter/bin:/home/dhruva/Android/Sdk/platform-tools:$PATH"
export ANDROID_HOME=/home/dhruva/Android/Sdk

cd /home/dhruva/Desktop/Agriculture_Equipment_Sharing/flutter_app
flutter pub get
flutter analyze
flutter test

# Debug APK for connected physical phone on LAN (replace IP if changed)
set -a && . ../backend/.env && set +a
flutter build apk --debug \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=API_SERVER_URL=http://192.168.18.219:5000

# Install onto a connected Android device via ADB
adb devices -l
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n com.example.agriculture_equipment_app/.MainActivity
```

## 5. Android Release Preparation Checklist

- Replace debug signing in `flutter_app/android/app/build.gradle.kts` with a proper release keystore.
- Remove `android:usesCleartextTraffic="true"` from `flutter_app/android/app/src/main/AndroidManifest.xml` once production uses HTTPS.
- Upgrade Gradle/AGP/Kotlin when ready (Flutter 3.50.4 notes upcoming requirement for Gradle 9.5+, AGP 9.3.1+, Kotlin 2.4.20+).
- Keep `flutter config --jdk-dir=/home/dhruva/.local/jdks/temurin-17` when building on systems whose default JDK is 27.
