import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'chat_screen.dart';
import '../api_config.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> with SingleTickerProviderStateMixin {
  List<dynamic> _chats = [];
  bool _isLoading = true;
  String? _currentUserId;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchChats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return "";
    final date = DateTime.parse(timeStr).toLocal();
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return "Just now";
    
    
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
       final minuteStr = date.minute.toString().padLeft(2, '0');
       final hour = date.hour > 12 ? date.hour - 12 : date.hour;
       final ampm = date.hour >= 12 ? "PM" : "AM";
       return "$hour:$minuteStr $ampm";
    }

    
    final yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) {
       return "Yesterday";
    }

    
    if (diff.inDays < 7) {
       final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
       return days[date.weekday - 1];
    }

    
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return "${months[date.month - 1]} ${date.day}";
  }

  Future<void> _fetchChats() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    final userId = prefs.getString('userId');
    final role = prefs.getString('userRole'); 
    _currentUserId = userId;

    if (token == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final endpoint = role == 'technician' 
          ? '${ApiConfig.baseUrl}/api/bookings/technician' 
          : '${ApiConfig.baseUrl}/api/bookings/customer';

      final response = await http.get(
        Uri.parse(endpoint),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> bookings = jsonDecode(response.body);
        
        
        bookings.sort((a, b) {
          final aDate = DateTime.tryParse(a['lastMessageAt'] ?? a['updatedAt'] ?? a['createdAt'] ?? "") ?? DateTime(2000);
          final bDate = DateTime.tryParse(b['lastMessageAt'] ?? b['updatedAt'] ?? b['createdAt'] ?? "") ?? DateTime(2000);
          return bDate.compareTo(aDate); // Descending order (Latest on top)
        });

        final List<dynamic> filteredChats = [];

        for (var b in bookings) {
           final isTech = role == 'technician';
           final otherUser = isTech ? b['customerId'] : b['techId']; 
           final status = b['status'];
           
           if (otherUser != null) {
              filteredChats.add({
                 'userId': otherUser['_id'],
                 'name': otherUser['name'],
                 'photo': otherUser['profilePicUrl'] ?? otherUser['selfieWithDateUrl'],
                 'bookingId': b['_id'],
                 'service': b['selectedService']?['name'] ?? "Service",
                 'status': status,
                 'isTechnician': isTech,
                 'lastMessage': b['lastMessage'] ?? "No messages yet",
                 'lastMessageAt': b['lastMessageAt'] ?? b['updatedAt'],
              });
           }
        }
        
        if (mounted) {
           setState(() {
             _chats = filteredChats;
             _isLoading = false;
           });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildChatList(bool showCompleted) {
    final chats = _chats.where((c) {
       if (showCompleted) return c['status'] == 'Completed';
       return c['status'] != 'Completed' && c['status'] != 'Cancelled' && c['status'] != 'Rejected';
    }).toList();

    if (chats.isEmpty) {
      return Center(child: Text(showCompleted ? "No completed jobs" : "No active chats", style: const TextStyle(color: Colors.grey)));
    }

    return ListView.builder(
      itemCount: chats.length,
      itemBuilder: (context, index) {
        final chat = chats[index];
        final bool isPending = chat['status'] == 'Pending';

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: CircleAvatar(
            radius: 28,
            backgroundColor: Colors.blue[50],
            backgroundImage: chat['photo'] != null 
              ? NetworkImage(ApiConfig.getImageUrl(chat['photo']))
              : null,
            child: chat['photo'] == null ? const Icon(Icons.person, color: Colors.blue) : null,
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(chat['name'] ?? "User", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
              Text(_formatTime(chat['lastMessageAt']), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (chat['status'] == 'Pending' && (chat['lastMessageAt'] == null || chat['lastMessage'] == "No messages yet" || chat['service'] == "Discussion")) 
                          ? Colors.blue[50] 
                          : (isPending ? Colors.orange[50] : Colors.green[50]),
                      borderRadius: BorderRadius.circular(4)
                    ),
                    child: Text(
                      (chat['status'] == 'Pending' && chat['service'] == "Discussion") ? "Inquiry" : chat['status'], 
                      style: TextStyle(
                        color: (chat['status'] == 'Pending' && chat['service'] == "Discussion") ? Colors.blue[800] : (isPending ? Colors.orange[800] : Colors.green[800]), 
                        fontSize: 10, 
                        fontWeight: FontWeight.bold
                      )
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(chat['service'], style: const TextStyle(color: Colors.black87, fontSize: 13, fontWeight: FontWeight.w500))),
                ],
              ),
              const SizedBox(height: 4),
              Text(chat['lastMessage'], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
            ],
          ),
          onTap: () async {
            final prefs = await SharedPreferences.getInstance();
            final role = prefs.getString('userRole'); 
            
            Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
              bookingId: chat['bookingId'], 
              currentUserId: _currentUserId!, 
              otherUserName: chat['name'], 
              otherUserId: chat['userId'],
              isTechnician: role == 'technician',
            )));
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Messages", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF0D6BFF),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF0D6BFF),
          tabs: const [
            Tab(text: "Ongoing"),
            Tab(text: "Completed"),
          ],
        ),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _tabController,
            children: [
              RefreshIndicator(onRefresh: _fetchChats, child: _buildChatList(false)),
              RefreshIndicator(onRefresh: _fetchChats, child: _buildChatList(true)),
            ],
          ),
    );
  }
}

