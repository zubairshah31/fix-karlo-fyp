import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'job_requests_screen.dart';
import 'my_bookings_screen.dart';
import 'chat_list_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    if (token == null) return;

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/notifications'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        setState(() {
          _notifications = jsonDecode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      print(e);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(String id) async {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');

      await http.patch(
          Uri.parse('${ApiConfig.baseUrl}/api/notifications/$id/read'),
          headers: {'Authorization': 'Bearer $token'}
      );
      
      setState(() {
          final index = _notifications.indexWhere((n) => n['_id'] == id);
          if (index != -1) _notifications[index]['isRead'] = true;
      });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(child: Text('No notifications'))
              : ListView.builder(
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notif = _notifications[index];
                    final isRead = notif['isRead'] ?? false;

                    return Card(
                      color: isRead ? Colors.white : Colors.blue[50],
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: ListTile(
                        leading: Icon(
                            notif['type'] == 'booking_request' ? Icons.work 
                            : notif['type'] == 'chat' ? Icons.chat
                            : Icons.info,
                            color: Colors.blue
                        ),
                        title: Text(notif['title'] ?? 'Notification', style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold)),
                        subtitle: Text(notif['message'] ?? ''),
                        onTap: () async {
                          if (!isRead) _markAsRead(notif['_id']);
                          
                          final prefs = await SharedPreferences.getInstance();
                          final role = prefs.getString('userRole');
                          if (!context.mounted) return;
                          
                          if (notif['type'] == 'chat') {
                            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ChatListScreen()));
                            return;
                          }
                          
                          if (role == 'technician') {
                            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const JobRequestsScreen()));
                          } else {
                            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MyBookingsScreen()));
                          }
                        },
                        trailing: !isRead 
                            ? IconButton(
                                icon: const Icon(Icons.mark_email_read, color: Colors.green),
                                onPressed: () => _markAsRead(notif['_id']),
                                tooltip: 'Mark as read',
                              )
                            : null,
                      ),
                    );
                  },
                ),
    );
  }
}

