# AgriShare – Agriculture Equipment Sharing Platform

Hybrid stack: **Flutter** + **Node.js / Express** + **Supabase** (PostgreSQL, Auth, Storage, Realtime).

## 1. Supabase Database Migrations

Project ref: `jupdxjdjwnbaweuftsig`

Migrations live in `supabase/migrations/`:
- `20261220000000_initial_schema.sql` (already applied)
- `20261220021500_payment_security_constraints.sql` (new — push to apply)
- `20261220023000_booking_expiry_and_security.sql` (new — push to apply)

Apply pending migrations:
```bash
supabase db push --dry-run
supabase db push
```

## 2. Backend Setup

```bash
cd backend
npm install
# Configure backend/.env using backend/.env.example
npm test
npm run dev
```

## 3. Flutter Setup

```bash
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter run \
  --dart-define=SUPABASE_URL=https://jupdxjdjwnbaweuftsig.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY \
  --dart-define=API_SERVER_URL=http://10.0.2.2:5000
```

- Web/Desktop: use `API_SERVER_URL=http://localhost:5000`
- Physical phone: use your computer's LAN IPv4 address.
- Never place `SUPABASE_SECRET_KEY` / `service_role` in Flutter.

## 4. Payment Model (0% Commission)

1. Owner configures payout details (`eSewa`, `Khalti`, `Fonepay`, or `Bank Transfer`).
2. Farmer books equipment; owner confirms the booking.
3. Once **confirmed**, AgriShare generates a manual payment QR reference JSON + displays copyable owner account details.
4. Farmer pays the owner directly (0% commission) and submits the transaction reference.
5. Owner confirms or rejects receipt. Duplicate submissions while `submitted` are rejected with HTTP `409`.
