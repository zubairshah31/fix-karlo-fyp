import 'dart:async';
import '../api_config.dart';
import 'dart:convert';
import '../api_config.dart';
import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import '../api_config.dart';
import 'package:app_links/app_links.dart';
import '../api_config.dart';

import 'login_signup.dart';
import '../api_config.dart';
import 'home_screen.dart';
import '../api_config.dart';
import 'reset_password_screen.dart';
import '../api_config.dart';
import 'verify_email_screen.dart';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';
import 'technician_verification_screen.dart';
import '../api_config.dart';
import 'pending_review_screen.dart';
import '../api_config.dart';
import 'job_requests_screen.dart';
import '../api_config.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _checkAuthAndLinks();
  }

  Future<void> _checkAuthAndLinks() async {
    final prefs = await SharedPreferences.getInstance();
    String? accessToken;

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        bool linkHandled = _handleLink(initialUri);
        if (linkHandled) return;
      }
    } on Exception {}

    accessToken = prefs.getString('accessToken');

    if (accessToken == null) {
      _navigateTo(const HomeScreen(isGuest: true));
      return;
    }

    bool isTokenExpired = JwtDecoder.isExpired(accessToken);

    if (isTokenExpired) {
      final refreshToken = prefs.getString('refreshToken');
      if (refreshToken == null) {
        _navigateTo(const HomeScreen(isGuest: true));
        return;
      }

      try {
        final response = await http.post(
          Uri.parse('${ApiConfig.baseUrl}/api/auth/refresh-token'),
          headers: <String, String>{
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode(<String, String>{'token': refreshToken}),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          accessToken = data['token'];
          await prefs.setString('accessToken', accessToken!);
        } else {
          await prefs.clear();
          _navigateTo(const HomeScreen(isGuest: true));
          return;
        }
      } catch (e) {
        _navigateTo(const HomeScreen(isGuest: true));
        return;
      }
    }

    final Map<String, dynamic> decodedToken = JwtDecoder.decode(accessToken);
    final String userRole = decodedToken['role'];

    final String? userStatus = prefs.getString('userStatus');

    if (userRole == 'technician') {
      if (userStatus == 'pending_verification') {
        _navigateTo(const TechnicianVerificationScreen());
      } else if (userStatus == 'pending_admin_review') {
        _navigateTo(const PendingReviewScreen());
      } else if (userStatus == 'active') {
        _navigateTo(const JobRequestsScreen());
      } else {
        await prefs.clear();
        _navigateTo(const HomeScreen(isGuest: true));
      }
    } else {
      _navigateTo(const HomeScreen());
    }
  }

  void _navigateTo(Widget screen) {
    if (mounted) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (context) => screen));
    }
  }

  bool _handleLink(Uri uri) {
    if (uri.scheme == 'fixkarlo' && uri.pathSegments.isNotEmpty) {
      final token = uri.pathSegments.first;
      if (token.isEmpty) return false;

      if (uri.host == 'reset-password') {
        _navigateTo(ResetPasswordScreen(token: token));
        return true;
      } else if (uri.host == 'verify-email') {
        _navigateTo(VerifyEmailScreen(token: token));
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(child: CircularProgressIndicator(color: kPrimaryColor)),
    );
  }
}

