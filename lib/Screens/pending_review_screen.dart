import 'dart:convert';
import '../api_config.dart';
import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';
import 'login_signup.dart';
import '../api_config.dart';

class PendingReviewScreen extends StatelessWidget {
  const PendingReviewScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    final refreshToken = prefs.getString('refreshToken');
    final trustedDeviceToken = prefs.getString('trustedDeviceToken');

    if (refreshToken != null) {
      try {
        await http.post(
          Uri.parse('${ApiConfig.baseUrl}/api/auth/logout'),
          headers: <String, String>{
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode(<String, String?>{
            'refreshToken': refreshToken,
            'trustedDeviceToken': trustedDeviceToken,
          }),
        );
      } catch (e) {}
    }

    await prefs.remove('accessToken');
    await prefs.remove('refreshToken');
    await prefs.remove('trustedDeviceToken');
    await prefs.remove('userStatus');

    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Application Pending'),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 80,
                color: kPrimaryColor,
              ),
              const SizedBox(height: 24),
              const Text(
                'Application Under Review',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Text(
                'Your documents have been submitted successfully. Our team will review your application, and you will be notified via email once it is approved.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey[700]),
              ),
              const SizedBox(height: 40),

              TextButton(
                onPressed: () => _logout(context),
                child: const Text(
                  'Log Out',
                  style: TextStyle(
                    color: kPrimaryColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

