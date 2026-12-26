import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'screens/admin_shell.dart';
import 'screens/farmer_shell.dart';
import 'screens/login_screen.dart';
import 'screens/owner_shell.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';
import 'theme/brand.dart';
import 'widgets/branded_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    );
  }

  runApp(
    const AgricultureEquipmentApp(),
  );
}

class AgricultureEquipmentApp extends StatelessWidget {
  const AgricultureEquipmentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: Brand.fullName,
      theme: AppTheme.theme,
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late Future<Widget> _initialScreen;

  @override
  void initState() {
    super.initState();
    _initialScreen = _resolveInitialScreen();
  }

  Future<Widget> _resolveInitialScreen() async {
    if (!ApiService.isSupabaseReady) {
      return const LoginScreen();
    }

    final restored = await ApiService.restoreSession();
    if (!restored) {
      return const LoginScreen();
    }

    if (ApiService.role == 'admin') {
      return const AdminShell();
    }
    return ApiService.role == 'owner'
        ? const OwnerShell()
        : const FarmerShell();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _initialScreen,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const BrandedSplashScreen();
        }

        return snapshot.data ?? const LoginScreen();
      },
    );
  }
}
