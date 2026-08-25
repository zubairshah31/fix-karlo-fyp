import 'package:flutter/material.dart';
import 'job_requests_screen.dart';
import 'job_board_screen.dart';
import 'chat_list_screen.dart';
import 'technician_profile_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';

class TechnicianMainScreen extends StatefulWidget {
  final int initialTabIndex;
  const TechnicianMainScreen({super.key, this.initialTabIndex = 0});

  @override
  State<TechnicianMainScreen> createState() => _TechnicianMainScreenState();
}

class _TechnicianMainScreenState extends State<TechnicianMainScreen> {
  late int _selectedIndex;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTabIndex;
    _screens = [
      const JobRequestsScreen(),
      const JobBoardScreen(),
      ChatListScreen(),
      const TechnicianProfileScreen(),
    ];
    _updateFCMToken();
  }

  Future<void> _updateFCMToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        final prefs = await SharedPreferences.getInstance();
        final jwtToken = prefs.getString('accessToken');
        if (jwtToken != null) {
          await http.post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/update-fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $jwtToken',
            },
            body: jsonEncode({'fcmToken': token}),
          );
        }
      }
    } catch (e) {
      print("Failed to update FCM Token: $e");
    }
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvoked: (didPop) {
        if (didPop) return;
        setState(() {
          _selectedIndex = 0;
        });
      },
      child: Scaffold(
        body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF0D6BFF),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Dashboard"),
          BottomNavigationBarItem(icon: Icon(Icons.radar), label: "Job Feed"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Chat"),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),
    ));
  }
}


