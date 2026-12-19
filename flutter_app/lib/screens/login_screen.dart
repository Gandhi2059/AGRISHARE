import 'package:flutter/material.dart';

import '../services/api_service.dart';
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
                            role == 'owner' || role == 'admin'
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
                                        // APP ICON
                                        // =================================

                                        const CircleAvatar(
                                            radius: 42,

                                            child: Icon(
                                                Icons.agriculture,
                                                size: 44,
                                            ),
                                        ),

                                        const SizedBox(height: 15),


                                        // =================================
                                        // APP TITLE
                                        // =================================

                                        const Text(
                                            'Agriculture Equipment',

                                            style: TextStyle(
                                                fontSize: 25,
                                                fontWeight:
                                                    FontWeight.bold,
                                            ),
                                        ),

                                        const SizedBox(height: 25),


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