import 'dart:convert';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'common_widgets.dart';
import 'chat_screen.dart';
import 'payment_webview_screen.dart';
import 'live_tracking_screen.dart';
import '../Utils/rating_utils.dart';
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _bookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchBookings();
  }

  Future<void> _fetchBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings/customer'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        setState(() {
          _bookings = jsonDecode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  


  Future<void> _initiatePayment(dynamic booking) async {
    final payfastUrl = '${ApiConfig.baseUrl}/api/payment/payfast-initiate?bookingId=${booking['_id']}&amount=${booking['price']}';

    try {
      await launchUrl(Uri.parse(payfastUrl), mode: LaunchMode.externalApplication);

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Payment Opened'),
            content: const Text('Please complete your payment securely in the browser. Once finished, click OK to refresh your bookings.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _fetchBookings();
                },
                child: const Text('OK'),
              )
            ],
          )
        );
      }
    } catch (e) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error launching payment: $e')));
    }
  }

  Future<void> _updateBookingStatus(String bookingId, String status) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      final response = await http.patch(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings/$bookingId/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'status': status}),
      );

      if (response.statusCode == 200) {
        setState(() {
           _fetchBookings();
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking Cancelled')));
      } else {
        print(response.body);
      }
    } catch (e) {
      print(e);
    }
  }

  

  Future<void> _showDisputeDialog(String bookingId) async {
    final reasonController = TextEditingController();
    final descController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open Dispute', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Reason (e.g. Unprofessional, Damaged Item)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descController,
              decoration: const InputDecoration(labelText: 'Detailed Description'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              if (reasonController.text.isEmpty || descController.text.isEmpty) return;
              final prefs = await SharedPreferences.getInstance();
              final token = prefs.getString('accessToken');
              try {
                final response = await http.post(
                  Uri.parse('${ApiConfig.baseUrl}/api/disputes'),
                  headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
                  body: jsonEncode({
                    'bookingId': bookingId,
                    'reason': reasonController.text,
                    'description': descController.text,
                  }),
                );
                if (response.statusCode == 201) {
                  Navigator.pop(context);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dispute Filed Successfully')));
                } else {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to file dispute')));
                }
              } catch (e) {
                print(e);
              }
            },
            child: const Text('Submit', style: TextStyle(color: Colors.white)),
          )
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final activeBookings = _bookings
        .where((b) => ['Pending', 'Awaiting Payment', 'Awaiting Final Payment', 'Active', 'On Way'].contains(b['status']))
        .toList();
    final historyBookings = _bookings
        .where((b) => ['Completed', 'Rejected'].contains(b['status']))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.black,
          tabs: const [
            Tab(text: 'Active'),
            Tab(text: 'History'),
          ],
        ),
      ),
      body: _isLoading 
          ? ListView.builder(
              itemCount: 4,
              padding: const EdgeInsets.all(8.0),
              itemBuilder: (context, index) => Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: Card(
                  margin: const EdgeInsets.all(8.0),
                  child: ListTile(
                    title: Container(height: 16, width: 150, color: Colors.white),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Container(height: 12, width: double.infinity, color: Colors.white),
                        const SizedBox(height: 4),
                        Container(height: 12, width: 100, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildList(activeBookings),
                _buildList(historyBookings, isHistory: true),
              ],
            ),
    );
  }

  Widget _buildList(List<dynamic> list, {bool isHistory = false}) {
    if (list.isEmpty) return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.calendar_today_outlined, size: 80, color: Colors.grey[400])
            .animate(onPlay: (controller) => controller.repeat(reverse: true))
            .scaleXY(end: 1.1, duration: 1.seconds, curve: Curves.easeInOut),
          const SizedBox(height: 16),
          Text('No bookings found.', style: TextStyle(color: Colors.grey[600], fontSize: 18, fontWeight: FontWeight.bold))
            .animate().fadeIn(duration: 600.ms).slideY(begin: 0.3),
        ],
      ),
    );
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (context, index) {
        final booking = list[index];
        final tech = booking['techId'] ?? {};
        return Card(
          margin: const EdgeInsets.all(8.0),
          child: ListTile(
            title: Text(booking['deviceModel']),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Technician: ${tech['name'] ?? 'Unknown'}'),
                Text('Date: ${booking['scheduledDate'].split('T')[0]}'),
                Text('Status: ${booking['status'] == 'Awaiting Payment' ? "Awaiting Customer Payment" : (booking['status'] == 'Awaiting Final Payment' ? "Awaiting Final Payment" : booking['status'])}'),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isHistory && ['Pending', 'Awaiting Payment', 'Awaiting Final Payment', 'Active', 'On Way'].contains(booking['status']))
                  TextButton(
                    onPressed: () => _updateBookingStatus(booking['_id'], 'Cancelled'),
                    child: Text(
                      booking['price'] == 0 ? 'End Discussion' : 'Cancel', 
                      style: const TextStyle(color: Colors.red)
                    ),
                  ),
                if (!isHistory && (booking['status'] == 'Awaiting Payment' || booking['status'] == 'Awaiting Final Payment'))
                  ElevatedButton(
                    onPressed: () => _initiatePayment(booking),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                    child: const Text('Pay Now', style: TextStyle(color: Colors.white)),
                  ),
                if (!isHistory && (booking['status'] == 'Active' || booking['status'] == 'On Way'))
                  IconButton(
                    icon: const Icon(Icons.chat, color: Colors.blue),
                    onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                         String? userId = prefs.getString('userId');
                         Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
                              bookingId: booking['_id'],
                              currentUserId: userId ?? 'unknown_cust',
                              otherUserName: tech['name'] ?? 'Technician',
                              otherUserId: tech['_id'],
                          )));
                    },
                  ),
                if (!isHistory && (booking['status'] == 'On Way') && booking['destinationLocation'] != null)
                  IconButton(
                    icon: const Icon(Icons.map, color: Colors.green),
                    onPressed: () {
                       Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTrackingScreen(
                          bookingId: booking['_id'],
                          technicianName: tech['name'] ?? 'Technician',
                          destinationLocation: booking['destinationLocation'],
                          initialTechLocation: tech['currentLocation'],
                          status: booking['status'],
                       )));
                    },
                  ),
                if (isHistory && booking['status'] == 'Completed' && booking['hasReviewed'] != true)
                  ElevatedButton(
                    onPressed: () => RatingUtils.showRatingDialog(
                      context: context, 
                      bookingId: booking['_id'], 
                      revieweeId: tech['_id'], 
                      revieweeName: tech['name'] ?? 'Technician',
                      onReviewSubmitted: () => setState(() => _fetchBookings()),
                    ),
                    child: const Text('Rate'),
                  ),
                if (isHistory)
                  TextButton(
                    onPressed: () => _showDisputeDialog(booking['_id']),
                    child: const Text('Report', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

