
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import 'admin_shell.dart';
import 'farmer_shell.dart';
import 'owner_shell.dart';

// =========================================================
// REGISTER SCREEN
// =========================================================

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final phoneController = TextEditingController();

  String role = 'farmer';
  bool isLoading = false;

  // Password visibility
  bool _obscurePassword = true;

  // =====================================================
  // REGISTER FUNCTION
  // =====================================================

  Future<void> register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final result = await ApiService.register(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text,
        role: role,
        phone: phoneController.text.trim(),
      );

      if (!mounted) return;

      if (result['message'] == 'User registered successfully') {
        if (result['requiresEmailVerification'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Account created! Please verify your email, then log in.',
              ),
            ),
          );
          Navigator.pop(context);
          return;
        }

        final user = result['user'];
        final userRole = user is Map ? user['role']?.toString() : role;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account created successfully!'),
          ),
        );

        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => userRole == 'admin'
                ? const AdminShell()
                : userRole == 'owner'
                    ? const OwnerShell()
                    : const FarmerShell(),
          ),
          (route) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'Registration failed',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $error'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =====================================================
  // BUILD UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create ${Brand.appName} Account'),
      ),

      body: Form(
        key: _formKey,

        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Brand.softGreen,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Brand.borderColor),
                  ),
                  child: Image.asset(
                    Brand.logoTransparent,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.agriculture_rounded,
                      color: Brand.primaryGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Brand.appName} • ${Brand.nepaliName}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Brand.primaryGreen,
                        ),
                      ),
                      Text(
                        Brand.nepaliTagline,
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // FULL NAME
            TextFormField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full Name',
              ),
              validator: (value) {
                final name = value?.trim() ?? '';

                if (name.isEmpty) {
                  return 'Please enter your full name';
                }

                if (name.length < 2 || name.length > 100) {
                  return 'Name must be between 2 and 100 characters';
                }

                final nameRegex = RegExp(
                  r"^[a-zA-Z\u0900-\u097F]+([ '\-][a-zA-Z\u0900-\u097F]+)*$",
                );

                if (!nameRegex.hasMatch(name)) {
                  return 'Name must contain letters only';
                }

                return null;
              },
            ),

            const SizedBox(height: 10),

            // EMAIL
            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
              ),
              validator: (value) {
                final email = value?.trim() ?? '';

                if (email.isEmpty) {
                  return 'Please enter your email';
                }

                final emailRegex = RegExp(
                  r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                );

                if (!emailRegex.hasMatch(email)) {
                  return 'Please enter a valid email address';
                }

                return null;
              },
            ),

            const SizedBox(height: 10),

            // PHONE
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Phone',
                counterText: '',
              ),
              validator: (value) {
                final phone = value?.trim() ?? '';

                if (phone.isEmpty) {
                  return 'Please enter your phone number';
                }

                if (!RegExp(r'^9[678]\d{8}$').hasMatch(phone)) {
                  return 'Enter a valid 10-digit Nepali mobile number';
                }

                return null;
              },
            ),

            const SizedBox(height: 10),

            // PASSWORD WITH SHOW / HIDE EYE ICON
            TextFormField(
              controller: passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText:
                    '8+ characters with uppercase, lowercase, number and symbol',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
              validator: (value) {
                final password = value ?? '';

                if (password.isEmpty) {
                  return 'Please enter your password';
                }

                final passwordRegex = RegExp(
                  r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9\s])\S{8,}$',
                );

                if (!passwordRegex.hasMatch(password)) {
                  return 'Use 8+ characters with A-Z, a-z, number and symbol';
                }

                return null;
              },
            ),

            const SizedBox(height: 10),

            // ROLE
            DropdownButtonFormField<String>(
              initialValue: role,
              items: const [
                DropdownMenuItem(
                  value: 'farmer',
                  child: Text('Farmer'),
                ),
                DropdownMenuItem(
                  value: 'owner',
                  child: Text('Equipment Owner'),
                ),
              ],
              onChanged: isLoading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          role = value;
                        });
                      }
                    },
              decoration: const InputDecoration(
                labelText: 'Register as',
              ),
            ),

            const SizedBox(height: 20),

            // REGISTER BUTTON
            ElevatedButton(
              onPressed: isLoading ? null : register,
              child: isLoading
                  ? const CircularProgressIndicator()
                  : const Text('REGISTER'),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // DISPOSE
  // =====================================================

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    phoneController.dispose();

    super.dispose();
  }
}
