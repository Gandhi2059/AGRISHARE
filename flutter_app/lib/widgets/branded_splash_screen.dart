import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Restrained Krishi Sathi (कृषि साथी) splash screen on Forest Green canvas
/// with a subtle Golden Harvest rule — inspired by Nepal's hills & harvests.
class BrandedSplashScreen extends StatelessWidget {
  const BrandedSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.primaryGreen,
      body: SafeArea(
        child: Column(
          children: [
            const ColoredBox(
              color: Brand.accentOrange,
              child: SizedBox(height: 3, width: double.infinity),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Brand.warmBackground,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Brand.accentOrange.withValues(alpha: 0.4)),
                        ),
                        child: Image.asset(
                          Brand.logoTransparent,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.agriculture_rounded,
                            size: 56,
                            color: Brand.primaryGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        Brand.nepaliName,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Brand.white,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        Brand.appName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Brand.accentOrange,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        Brand.nepaliTagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFFEAF5EA),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        Brand.englishTagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFCDE2CD),
                        ),
                      ),
                      const SizedBox(height: 28),
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Brand.accentOrange,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
