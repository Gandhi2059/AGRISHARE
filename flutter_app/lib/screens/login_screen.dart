import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/brand.dart';
import 'admin_shell.dart';
import 'register_screen.dart';
import 'farmer_shell.dart';
import 'owner_shell.dart';


// =========================================================
// LOGIN SCREEN
// =========================================================

class LoginScreen extends StatefulWidget {
    const LoginScreen({
        super.key
    });

    @override
    State<LoginScreen> createState() =>
        _LoginScreenState();
}


// =========================================================
// LOGIN SCREEN STATE
// =========================================================

class _LoginScreenState extends State<LoginScreen> {

    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    bool isLoading = false;
    bool hidePassword = true;


    // =====================================================
    // LOGIN FUNCTION
    // =====================================================

    Future<void> login() async {

        if (
            emailController.text.isEmpty ||
            passwordController.text.isEmpty
        ) {
            return;
        }

        setState(() {
            isLoading = true;
        });


        try {

            final result = await ApiService.login(
                emailController.text.trim(),
                passwordController.text,
            );


            if (!mounted) {
                return;
            }


            // Login successful
            if (result['message'] == 'Login successful') {

                final role = result['user']['role']?.toString();

                Navigator.pushReplacement(
                    context,

                    MaterialPageRoute(
                        builder: (_) =>
                            role == 'admin'
                                ? const AdminShell()
                                : role == 'owner'
                                    ? const OwnerShell()
                                    : const FarmerShell(),
                    ),
                );

            } else {

                // Login failed
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            result['message'] ??
                                'Login failed',
                        ),
                    ),
                );
            }

        } catch (error) {

            if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            'Connection error: $error'
                        ),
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

            body: Center(

                child: SingleChildScrollView(

                    padding: const EdgeInsets.all(24),

                    child: ConstrainedBox(

                        constraints: const BoxConstraints(
                            maxWidth: 430,
                        ),

                        child: Card(

                            child: Padding(
                                padding: const EdgeInsets.all(24),

                                child: Column(
                                    children: [

                                        // =================================
                                        // APP LOGO
                                        // =================================

                                        Container(
                                            width: 96,
                                            height: 96,
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                                color: Brand.softGreen,
                                                borderRadius: BorderRadius.circular(24),
                                                border: Border.all(
                                                    color: Brand.borderColor,
                                                ),
                                            ),
                                            child: Image.asset(
                                                Brand.logoTransparent,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) => const Icon(
                                                    Icons.agriculture_rounded,
                                                    size: 48,
                                                    color: Brand.primaryGreen,
                                                ),
                                            ),
                                        ),

                                        const SizedBox(height: 14),


                                        // =================================
                                        // APP TITLE & TAGLINES
                                        // =================================

                                        const Text(
                                            Brand.nepaliName,
                                            style: TextStyle(
                                                fontSize: 28,
                                                fontWeight: FontWeight.w700,
                                                color: Brand.primaryGreen,
                                                height: 1.25,
                                            ),
                                        ),
                                        const SizedBox(height: 2),
                                        const Text(
                                            Brand.appName,
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: Brand.earthBrown,
                                                letterSpacing: 0.4,
                                            ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                            Brand.nepaliTagline,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                fontSize: 13,
                                                color: Brand.secondaryGreen,
                                                fontWeight: FontWeight.w500,
                                            ),
                                        ),
                                        const Text(
                                            Brand.englishTagline,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                fontSize: 11.5,
                                                color: Brand.textSecondary,
                                            ),
                                        ),

                                        const SizedBox(height: 22),


                                        // =================================
                                        // EMAIL FIELD
                                        // =================================

                                        TextField(
                                            controller:
                                                emailController,

                                            decoration:
                                                const InputDecoration(
                                                labelText: 'Email',

                                                prefixIcon: Icon(
                                                    Icons.email
                                                ),
                                            ),
                                        ),

                                        const SizedBox(height: 12),


                                        // =================================
                                        // PASSWORD FIELD
                                        // =================================

                                        TextField(
                                            controller:
                                                passwordController,

                                            obscureText:
                                                hidePassword,

                                            decoration:
                                                InputDecoration(
                                                labelText:
                                                    'Password',

                                                prefixIcon:
                                                    const Icon(
                                                    Icons.lock
                                                ),

                                                suffixIcon:
                                                    IconButton(
                                                    icon: const Icon(
                                                        Icons.visibility
                                                    ),

                                                    onPressed: () {
                                                        setState(() {
                                                            hidePassword =
                                                                !hidePassword;
                                                        });
                                                    },
                                                ),
                                            ),
                                        ),

                                        const SizedBox(height: 18),


                                        // =================================
                                        // LOGIN BUTTON
                                        // =================================

                                        SizedBox(
                                            width:
                                                double.infinity,

                                            height: 50,

                                            child: ElevatedButton(
                                                onPressed:
                                                    isLoading
                                                        ? null
                                                        : login,

                                                child: isLoading
                                                    ? const SizedBox(
                                                        width: 22,
                                                        height: 22,

                                                        child:
                                                            CircularProgressIndicator(),
                                                    )
                                                    : const Text(
                                                        'LOGIN'
                                                    ),
                                            ),
                                        ),


                                        // =================================
                                        // REGISTER BUTTON
                                        // =================================

                                        TextButton(
                                            onPressed: () {

                                                Navigator.push(
                                                    context,

                                                    MaterialPageRoute(
                                                        builder: (_) =>
                                                            const RegisterScreen(),
                                                    ),
                                                );
                                            },

                                            child: const Text(
                                                'Create an account'
                                            ),
                                        ),

                                        TextButton(
                                            onPressed: () async {
                                                final messenger = ScaffoldMessenger.of(context);
                                                final email = emailController.text.trim();
                                                if (email.isEmpty) {
                                                    messenger.showSnackBar(
                                                        const SnackBar(
                                                            content: Text('Enter your email above first'),
                                                        ),
                                                    );
                                                    return;
                                                }
                                                try {
                                                    await ApiService.resetPassword(email);
                                                    if (!mounted) return;
                                                    messenger.showSnackBar(
                                                        const SnackBar(
                                                            content: Text('Password reset email sent if account exists.'),
                                                        ),
                                                    );
                                                } catch (e) {
                                                    if (!mounted) return;
                                                    messenger.showSnackBar(
                                                        SnackBar(content: Text('Reset failed: $e')),
                                                    );
                                                }
                                            },
                                            child: const Text('Forgot password?'),
                                        ),
                                    ],
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        );
    }


    // =====================================================
    // DISPOSE
    // =====================================================

    @override
    void dispose() {

        emailController.dispose();
        passwordController.dispose();

        super.dispose();
    }
}