AGRICULTURE EQUIPMENT SHARING APP
================================
Stack: Flutter + Node.js/Express + MySQL.

DATABASE:
1. Open SQLyog.
2. Open database/agriculture_equipment.sql.
3. Execute the complete script.

BACKEND:
cd backend
npm install
Copy .env.example to .env and set your MySQL password if needed.
npm run dev

FLUTTER:
Open flutter_app as the Flutter project.
flutter pub get
flutter run -d chrome

Android emulator: in lib/services/api_service.dart change localhost to:
http://10.0.2.2:5000/api

Real phone: use your PC IPv4 address instead and keep both devices on same Wi-Fi.

DEMO:
Farmer: ram@gmail.com / 123456
Owner: owner@gmail.com / 123456

Design: simple green agriculture theme, icons, bottom navigation, search,
equipment cards, booking, notifications, reviews, owner management.
Google Maps/location and Khalti payment are left for a later phase.