# Krishi Sathi (`कृषि साथी`) — Agriculture Equipment Sharing App

> **सँगै कृषि, सँगै समृद्धि।**  
> *Your Farm. Your Machinery. Our Community.*

**Krishi Sathi (`कृषि साथी`)** (also known as **AgriShare**) is a full-stack agricultural equipment-sharing platform designed for Nepal. It connects small- and medium-scale **farmers** who need affordable seasonal access to modern agricultural machinery (tractors, power tillers, threshers, harvesters, seeders, irrigation pumps, etc.) with **equipment owners** who want to rent out idle machinery—supported by a **mobile app** (Flutter) and a **web & mobile admin dashboard**.

---

## Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [Technology Stack](#technology-stack)
- [Project Workflow](#project-workflow)
- [System Architecture & UML Diagrams](#system-architecture--uml-diagrams)
- [Project Structure](#project-structure)
- [Database Schema (Supabase PostgreSQL)](#database-schema-supabase-postgresql)
- [REST API Overview](#rest-api-overview)
- [Getting Started (Local Setup)](#getting-started-local-setup)
- [Testing](#testing)
- [Current Limitations](#current-limitations)
- [Future Enhancements](#future-enhancements)

---

## Overview

Agriculture is a major source of livelihood in Nepal, yet purchasing and maintaining modern farm machinery individually is expensive for smallholder farmers—especially when equipment is only needed seasonally. At the same time, privately owned machinery often sits idle.

Krishi Sathi bridges this gap by providing a centralized digital platform for:
- **Equipment discovery & filtering** (by name, type, price, availability, province, district, municipality, and map coordinates)
- **Booking & availability management** (with conflict prevention and automatic expiry of overdue pending requests)
- **Direct peer-to-peer QR payments** (eSewa, Khalti, Fonepay, Bank) with payment-reference submission and manual owner confirmation (0% platform commission)
- **Trust & platform governance** (owner document verification, ratings & reviews, complaints, maintenance records, and admin moderation with audit logs)

---

## Key Features

### Farmers
- Register, log in, log out, and manage profile (role-based JWT auth via Supabase)
- Search and filter equipment by keyword, type, rental price (`min_price` / `max_price`), availability, and Nepal administrative location (`province`, `district`, `municipality`)
- Discover nearby equipment on an interactive map (`flutter_map`, `geolocator`, `latlong2`)
- View equipment details, gallery images, pricing (hourly/daily), and availability windows
- Pick farm/delivery location on the map and submit booking requests
- View and cancel bookings; track booking & payment status
- View owner's direct payment QR details and submit transaction reference
- Receive in-app notifications for booking and payment updates
- Submit ratings & reviews and raise complaints when needed

### Equipment Owners
- Register, log in, manage profile, and upload verification documents
- Add, edit, delete, and manage equipment listings and image galleries
- Manage equipment availability / blackout periods
- Log and track equipment maintenance records
- View booking requests (including the farmer's shared farm location)
- Accept (`confirmed`), reject/cancel (`cancelled`), or mark bookings as `completed`
- Configure direct payout details (`eSewa`, `Khalti`, `Fonepay`, or `Bank`) and manually confirm submitted payment references (`paid`)
- Receive in-app notifications and submit complaints

### Administrators (Mobile App `AdminShell` + Web Dashboard `/admin/`)
- View dashboard summary metrics and audit logs
- Manage user account status (`active` / `suspended` / etc.)
- Approve or reject submitted equipment listings
- Review owner verification documents (via signed URLs) and update verification status
- View all bookings and payments
- Moderate reviews (view / delete)
- Review and update complaint/report statuses

---

## Technology Stack

| Layer | Technologies |
| --- | --- |
| **Mobile Frontend** | Flutter, Dart, Material 3 (`Poppins` & `NotoSansDevanagari` bundled fonts) |
| **Maps & Location** | `flutter_map`, `latlong2`, `geolocator`, OpenStreetMap tiles |
| **Media & QR** | `image_picker`, `image_cropper`, `file_picker`, `qr_flutter`, `url_launcher` |
| **Web Admin Dashboard** | HTML, CSS, Vanilla JavaScript (served statically from Express at `/admin/`) |
| **Backend API** | Node.js, Express.js, CORS, Multer, dotenv |
| **Database** | Supabase (PostgreSQL with UUID PKs, Row-Level Security, and GIST overlap exclusion) |
| **Authentication** | Supabase Auth (JWT access/refresh tokens verified server-side) |
| **File Storage** | Supabase Storage (equipment images & verification documents with signed URLs) |
| **Testing & Tooling** | Node.js Test Runner (`node --test`), `flutter test`, `flutter analyze`, Postman, Git/GitHub |
| **Deployment Config** | Render (`render.yaml`) for Express API, Supabase Cloud for DB/Auth/Storage |

---

## Project Workflow

1. **Authentication & Role Setup:** Users register or log in through the Flutter app using Supabase Auth (JWT). Role-based dashboards open for **Farmer**, **Equipment Owner**, or **Admin**.
2. **Listing & Approval:** Owners upload verification documents, add equipment (pricing, images, location), manage availability, and record maintenance. Admins verify owners and approve/reject listings.
3. **Discovery & Booking:** Farmers search, filter, or browse equipment on the map, select dates and their farm location, and submit a booking request (`pending`). The backend validates availability, stores it in PostgreSQL, and sends an in-app notification.
4. **Owner Decision:** Owners review the booking request and farm location, then accept (`confirmed`) or reject (`cancelled`). Overdue pending bookings are automatically expired by `bookingExpiryWorker`.
5. **Direct QR Payment:** Farmers view the owner's QR/payment details, pay externally (eSewa, Khalti, Fonepay, or Bank), and submit the transaction reference. Owners verify and manually confirm (`paid`).
6. **Completion & Feedback:** Owners mark completed rentals (`completed`). Farmers submit ratings and reviews; users can file complaints; admins oversee the platform and audit logs.

---

## System Architecture & UML Diagrams

### Figure 2.1 — Use Case Diagram
![Use Case Diagram — Krishi Sathi System](docs/diagrams/use-case-diagram.jpg)

### Figure 2.3 — Class Diagram
![Class Diagram — Krishi Sathi System](docs/diagrams/class-diagram.jpg)

### Figure 2.4 — Object Diagram
![Object Diagram — Krishi Sathi System](docs/diagrams/object-diagram.jpg)

### Figure 2.5 — State Diagram (Booking & Payment Lifecycle)
![State Diagram — Booking & Payment Lifecycle](docs/diagrams/state-diagram.png)

### Figure 2.6 — Sequence Diagram (Booking & QR Payment Flow)
![Sequence Diagram — Booking & QR Payment Flow](docs/diagrams/sequence-diagram.png)

### Figure 2.7 — Activity Diagram (Equipment Booking & Rental Process)
![Activity Diagram — Equipment Booking & Rental Process](docs/diagrams/activity-diagram.png)

### Figure 2.8 — Component Diagram (System Architecture)
![Component Diagram — Krishi Sathi System Architecture](docs/diagrams/component-diagram.png)

### Figure 2.9 — Deployment Diagram
![Deployment Diagram — Krishi Sathi System](docs/diagrams/deployment-diagram.png)

---

## Project Structure

```text
Agriculture_Equipment_Sharing/
├── backend/                     # Node.js + Express.js REST API & Web Admin
│   ├── config/                  # Supabase client configuration
│   ├── controllers/             # Route handlers (auth, equipment, bookings, payments, etc.)
│   ├── middleware/              # JWT authentication & role authorization middleware
│   ├── public/admin/            # Static Web Admin Dashboard (/admin/)
│   ├── routes/                  # Express API route definitions
│   ├── services/                # Background worker (bookingExpiryWorker.js)
│   ├── tests/                   # Backend unit/integration tests
│   ├── utils/                   # Validation and helper utilities
│   ├── package.json
│   └── server.js                # Express app entry point
├── flutter_app/                 # Flutter mobile application (Krishi Sathi)
│   ├── assets/                  # Branding logos/icons & offline Poppins/Devanagari fonts
│   ├── lib/
│   │   ├── config/              # App & Supabase config
│   │   ├── screens/             # Farmer, Owner, Admin, Map, QR Payment, Maintenance screens
│   │   ├── services/            # API & Supabase service layer
│   │   ├── theme/               # Krishi Sathi brand tokens & Material 3 theme
│   │   ├── utils/               # Helpers
│   │   └── widgets/             # Reusable UI widgets & branded splash screen
│   └── pubspec.yaml
├── supabase/
│   ├── config.toml
│   └── migrations/              # PostgreSQL schema, RLS, GIST constraints & location tables
├── docs/
│   ├── diagrams/                # UML diagrams (Use Case, Class, Object, State, Sequence, etc.)
│   └── screenshots/             # App screenshots
├── render.yaml                  # Render deployment blueprint
└── README.md
```

---

## Database Schema (Supabase PostgreSQL)

All primary keys use `UUID`. Defined across `supabase/migrations/`:

| Table | Purpose |
| --- | --- |
| `profiles` | User profile & role (`farmer`, `owner`, `admin`), status, verification flag (1:1 with `auth.users`) |
| `equipment` | Equipment listings, type, hourly/daily pricing, Nepal location fields, coordinates, listing status |
| `equipment_images` | Equipment gallery image storage paths and primary image flag |
| `equipment_availability` | Owner-managed availability / blackout time windows |
| `bookings` | Rental bookings with PostgreSQL GIST non-overlap constraint, status, payment status & expiry |
| `booking_locations` | Farmer-selected farm/delivery coordinates and address per booking |
| `owner_payment_accounts` | Direct owner payout settings (`esewa`, `khalti`, `fonepay`, `bank`) |
| `payments` | Submitted payment references and manual owner confirmation status |
| `reviews` | Farmer ratings and comments |
| `notifications` | In-app notifications for users |
| `complaints` | User-submitted complaints/disputes and admin resolution status |
| `user_verifications` | Owner verification document submissions and review statuses |
| `maintenance_records` | Equipment maintenance/service logs |
| `audit_logs` | Administrative action audit trail |

---

## REST API Overview

Base URL: `http://localhost:5000` (health check at `GET /`, database check at `GET /test-db`).

| Prefix | Description |
| --- | --- |
| `/api/auth` | Registration, login/session handling, and user profile management |
| `/api/equipment` | Equipment CRUD, search/filtering, gallery management, availability windows |
| `/api/bookings` | Booking requests, farm locations, cancellation, owner accept/reject/complete |
| `/api/payments` | Owner payout config, direct QR generation, reference submission, manual confirmation |
| `/api/reviews` | Ratings and reviews |
| `/api/notifications` | In-app notifications (`get`, unread, mark read / mark all read) |
| `/api/complaints` | Complaint submission and tracking |
| `/api/verifications` | Owner verification document upload and status |
| `/api/maintenance` | Equipment maintenance record CRUD |
| `/api/admin` | Dashboard stats, users, equipment approval, bookings, payments, reviews, reports, verifications, audit logs |
| `/admin/` | Responsive Web Admin Dashboard |

---

## Getting Started (Local Setup)

### Prerequisites
- **Node.js** (v18+ recommended) and **npm**
- **Flutter SDK** (Dart `>=3.0.0 <4.0.0`)
- A **Supabase** project (with migrations from `supabase/migrations/` applied)

### 1. Backend Setup

```bash
cd backend
npm install
cp .env.example .env
```

Fill in `backend/.env` with your own credentials (never commit `.env`):
```env
PORT=5000
HOST=0.0.0.0
SUPABASE_URL=your_supabase_project_url
SUPABASE_PUBLISHABLE_KEY=your_supabase_publishable_key
SUPABASE_SECRET_KEY=your_supabase_secret_key
CORS_ORIGIN=http://localhost:5000
```

Start the backend server:
```bash
npm run dev   # development (nodemon)
# or
npm start     # production
```

The API will run at `http://localhost:5000` and the **Web Admin Dashboard** will be available at `http://localhost:5000/admin/`.

### 2. Flutter App Setup

```bash
cd flutter_app
flutter pub get
flutter run
```

Ensure `flutter_app/lib/config/app_config.dart` points to your backend API URL and Supabase project configuration.

### 3. Granting Admin Access

After registering an account in the app, run the following in the **Supabase SQL Editor**:
```sql
UPDATE public.profiles
SET role = 'admin', status = 'active', is_verified = TRUE
WHERE email = 'your-email@example.com';
```

---

## Testing

```bash
# Backend automated tests
cd backend && npm test

# Flutter static analysis & tests
cd flutter_app && flutter analyze && flutter test
```

---

## Current Limitations

- **No integrated payment gateway:** Farmers submit payment references externally and equipment owners confirm payments manually (no automatic payment verification).
- **In-app notifications only:** Real-time mobile push notifications (e.g., FCM) are not yet integrated.
- **Online-only:** An active internet connection is required to access backend APIs, Supabase services, and map tiles.
- **No automated logistics:** Equipment transportation/delivery coordination is not automated within the app.
- **Owner-dependent accuracy:** Equipment pricing, descriptions, and availability depend on timely updates by equipment owners.

---

## Future Enhancements

- Integrated payment gateway webhooks (eSewa / Khalti / Fonepay) for automatic verification
- Firebase Cloud Messaging (FCM) push notifications
- Equipment delivery and transportation coordination
- Smart search and personalized equipment recommendations
- Full Nepali/local-language UI localization
- Additional security hardening and performance scaling

---

*Built with Flutter, Node.js, Express.js, and Supabase for farmers and equipment owners across Nepal.*

---

© 2026 **Gandhi Raj Giri**. All rights reserved.

- **Website:** [gandhiraj.com.np](https://www.gandhiraj.com.np/)
- **LinkedIn:** [linkedin.com/in/gandhi-raj-giri-469472209](https://www.linkedin.com/in/gandhi-raj-giri-469472209/)
