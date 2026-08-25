import 'dart:convert';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'common_widgets.dart';
import 'login_signup.dart';
import 'technician_profile_screen.dart';
import 'technician_skills_screen.dart';
import 'job_board_screen.dart';
import 'chat_screen.dart';
import 'chat_list_screen.dart';
import 'package:fix_karlo/Screens/notification_screen.dart';
import '../services/location_service.dart';
import '../Utils/rating_utils.dart';

class JobRequestsScreen extends StatefulWidget {
  const JobRequestsScreen({super.key});

  @override
  State<JobRequestsScreen> createState() => _JobRequestsScreenState();
}

class _JobRequestsScreenState extends State<JobRequestsScreen> {
  int _selectedIndex = 0;
  
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      _TechnicianDashboard(onNavigateToJobBoard: () => _onItemTapped(1)),
      const JobBoardScreen(),
      const TechnicianSkillsScreen(),
      const ChatListScreen(),
      const TechnicianProfileScreen(),
    ];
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
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0D6BFF),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.radar), label: "Job Feed"),
          BottomNavigationBarItem(icon: Icon(Icons.construction), label: "Skills"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Chat"),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),
    ));
  }
}

class _TechnicianDashboard extends StatefulWidget {
  final VoidCallback onNavigateToJobBoard;
  const _TechnicianDashboard({required this.onNavigateToJobBoard});

  @override
  State<_TechnicianDashboard> createState() => _TechnicianDashboardState();
}

class _TechnicianDashboardState extends State<_TechnicianDashboard> {
  List<dynamic> _bookings = [];
  bool _isLoading = true;
  bool _isOnline = true;
  int _completedJobsCount = 0;
  double _totalEarnings = 0;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _fetchBookings();
  }

  Future<void> _fetchBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    setState(() => _userId = prefs.getString('userId'));

    try {
       final profileRes = await http.get(Uri.parse('${ApiConfig.baseUrl}/api/auth/me'), headers: {'Authorization': 'Bearer $token'});
       if (profileRes.statusCode == 200) {
           final profile = jsonDecode(profileRes.body);
           if (mounted) setState(() => _isOnline = profile['isAvailable'] ?? true);
       }
    } catch (_) {}

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings/technician'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          final List<dynamic> data = jsonDecode(response.body);
          setState(() {
            _bookings = data;
            _isLoading = false;
            _calculateStats();
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _calculateStats() {
    _completedJobsCount = _bookings.where((b) => b['status'] == 'Completed').length;
    _totalEarnings = _bookings
        .where((b) => b['status'] == 'Completed')
        .fold(0, (sum, b) => sum + (double.tryParse(b['price']?.toString() ?? '0') ?? 0));
  }
  
  Future<void> _toggleOnlineStatus(bool val) async {
    setState(() => _isOnline = val);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
        await http.put(
            Uri.parse('${ApiConfig.baseUrl}/api/technician/profile'),
            headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
            body: jsonEncode({'isAvailable': val})
        );
    } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to update status: $e")));
        
        setState(() => _isOnline = !val); 
    }
  }

  Future<void> _updateStatus(String bookingId, String status) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      await http.patch(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings/$bookingId/status'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({'status': status}),
      );
      _fetchBookings();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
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
              decoration: const InputDecoration(labelText: 'Reason (e.g. Fake Job, Unresponsive)'),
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
            child: const Text('Submit Dispute', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('refreshToken');
    if (token != null) {
      try {
        await http.post(
          Uri.parse('${ApiConfig.baseUrl}/api/auth/logout'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refreshToken': token}),
        );
      } catch (e) {
        print("Logout error: $e");
      }
    }
    await prefs.clear();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final newRequests = _bookings.where((b) => b['status'] == 'Pending').toList();
    final ongoingJobs = _bookings.where((b) => ['Active', 'On Way'].contains(b['status'])).toList();
    final pastJobs = _bookings.where((b) => ['Completed', 'Rejected', 'Cancelled'].contains(b['status'])).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Row(
          children: [
             const Icon(Icons.settings, color: Color(0xFF0D6BFF)), 
             const SizedBox(width: 8),
             const Text("Fix Karlo", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          Switch(
            value: _isOnline, 
            onChanged: _toggleOnlineStatus,
            activeColor: Colors.green
          ),
          Center(
             child: Padding(
               padding: const EdgeInsets.only(right: 8.0),
               child: Text(_isOnline ? "Online" : "Offline", style: TextStyle(color: _isOnline ? Colors.green : Colors.grey, fontWeight: FontWeight.bold)),
             )
          ),
          IconButton(icon: const Icon(Icons.notifications_none, color: Colors.black), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen()))),
          IconButton(icon: const Icon(Icons.logout, color: Colors.red), onPressed: _logout),
        ],
      ),
      body: _isLoading 
        ? ListView.builder(
            itemCount: 4,
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, index) => Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                height: 120,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: _fetchBookings,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                   Expanded(child: _buildStatCard("Earnings", "Rs. ${_totalEarnings.toStringAsFixed(0)}")),
                   const SizedBox(width: 16),
                   Expanded(child: _buildStatCard("Jobs Done", "$_completedJobsCount")),
                ]),
                const SizedBox(height: 24),

                Container(
                   padding: const EdgeInsets.all(20),
                   decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF0D6BFF), Color(0xFF0043A8)]),
                      borderRadius: BorderRadius.circular(16),
                   ),
                   child: Row(
                      children: [
                         const Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                               Text("Find Open Jobs", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                               SizedBox(height: 4),
                               Text("Place bids on jobs posted by customers near you.", style: TextStyle(color: Colors.white70)),
                            ],
                         )),
                         const SizedBox(width: 16),
                         ElevatedButton(
                            onPressed: widget.onNavigateToJobBoard, 
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0D6BFF)),
                            child: const Text("View Feed")
                         )
                      ]
                   )
                ),
                const SizedBox(height: 24),
                
                
                const Text("New Job Requests", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                if (newRequests.isEmpty) Row(children: [
                  Icon(Icons.inbox_outlined, color: Colors.grey[400], size: 20).animate(onPlay: (c) => c.repeat(reverse: true)).slideY(begin: 0, end: -0.2, duration: 800.ms),
                  const SizedBox(width: 8),
                  const Text("No new requests", style: TextStyle(color: Colors.grey)),
                ]).animate().fadeIn(),
                ...newRequests.map((b) => _buildJobCard(b, true)),

                const SizedBox(height: 24),
                const Text("Ongoing Jobs", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                if (ongoingJobs.isEmpty) Row(children: [
                  Icon(Icons.handyman_outlined, color: Colors.grey[400], size: 20).animate(onPlay: (c) => c.repeat(reverse: true)).shimmer(duration: 1.seconds),
                  const SizedBox(width: 8),
                  const Text("No ongoing jobs", style: TextStyle(color: Colors.grey)),
                ]).animate().fadeIn(),
                ...ongoingJobs.map((b) => _buildJobCard(b, false)),
                
                const SizedBox(height: 24),
                const Text("Past Jobs", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                 if (pastJobs.isEmpty) Row(children: [
                  Icon(Icons.history, color: Colors.grey[400], size: 20),
                  const SizedBox(width: 8),
                  const Text("No past jobs", style: TextStyle(color: Colors.grey)),
                ]).animate().fadeIn(),
                ...pastJobs.map((b) => _buildJobCard(b, false, isHistory: true)),
              ],
            ),
          )
    );
  }

  Widget _buildStatCard(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        ],
      ),
    );
  }

  Widget _buildJobCard(dynamic booking, bool isRequest, {bool isHistory = false}) {
    final customer = booking['customerId'] ?? {};
    final name = customer['name'] ?? 'Unknown Customer';
    final service = booking['selectedService']?['name'] ?? 'Service';
    final price = booking['price'] ?? '0';
    final status = booking['status'];

    return Container(
       margin: const EdgeInsets.only(bottom: 12),
       padding: const EdgeInsets.all(16),
       decoration: BoxDecoration(
         color: isHistory ? Colors.grey[50] : Colors.white, 
         borderRadius: BorderRadius.circular(16),
         border: Border.all(color: Colors.grey[200]!),
         boxShadow: isHistory ? [] : [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0,2))]
       ),
       child: InkWell(
         onTap: () => _showJobDetail(context, booking, isRequest),
         child: Row(
           children: [
             CircleAvatar(
                 backgroundImage: customer['profilePicUrl'] != null ? NetworkImage(ApiConfig.getImageUrl(customer['profilePicUrl'])) : null,
                 backgroundColor: isHistory ? Colors.grey : const Color(0xFF0D6BFF),
                 child: customer['profilePicUrl'] == null ? Text(name.isNotEmpty ? name[0] : 'C', style: const TextStyle(color: Colors.white)) : null),
             const SizedBox(width: 12),
             Expanded(
               child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   Text(name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isHistory ? Colors.grey[700] : Colors.black)),
                   Text(service, style: const TextStyle(color: Colors.grey)),
                 ],
               ),
             ),
             Column(
               crossAxisAlignment: CrossAxisAlignment.end,
               children: [
                 Text('Rs. $price', style: TextStyle(color: isHistory ? Colors.grey : const Color(0xFF0D6BFF), fontWeight: FontWeight.bold)),
                 Text(status, style: const TextStyle(fontSize: 12, color: Colors.grey)),
               ],
             )
           ],
         ),
       ),
    );
  }


  void _showJobDetail(BuildContext context, dynamic booking, bool isRequest) {
    final customer = booking['customerId'] ?? {};
    final scheduledDate = DateTime.tryParse(booking['scheduledDate'] ?? '');
    final dateStr = scheduledDate != null ? "${scheduledDate.day}/${scheduledDate.month}/${scheduledDate.year} ${scheduledDate.hour}:${scheduledDate.minute.toString().padLeft(2,'0')}" : "N/A";
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.85,
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isRequest ? "New Request" : "Job Details", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
            ListTile(
              leading: CircleAvatar(
                  backgroundImage: customer['profilePicUrl'] != null ? NetworkImage(ApiConfig.getImageUrl(customer['profilePicUrl'])) : null,
                  child: customer['profilePicUrl'] == null ? Text(customer['name']?[0] ?? 'C') : null
              ),
              title: Text(customer['name'] ?? 'Customer'),
              subtitle: Row(
                 mainAxisSize: MainAxisSize.min,
                 children: [
                    const Icon(Icons.star, size: 14, color: Colors.amber),
                    const SizedBox(width: 4),
                    Text("${customer['averageRating']?.toStringAsFixed(1) ?? '0.0'}/5", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                 ],
              ),
              contentPadding: EdgeInsets.zero,
            ),
            const Divider(),
             _detailRow(Icons.calendar_today, "Date & Time", dateStr),
             _detailRow(Icons.monetization_on, "Price", "Rs. ${booking['price']}"),
             _detailRow(Icons.location_on, "Location", booking['address'] ?? "Unknown"),
             _detailRow(Icons.note, "Description", booking['issueDescription'] ?? "None"),
             _detailRow(Icons.phone_android, "Device", booking['deviceModel'] ?? "General"),
             _detailRow(Icons.payment, "Payment Method", (booking['paymentMethod'] == 'Payfast' || booking['paymentMethod'] == 'Card') ? "Card" : (booking['paymentMethod'] ?? "Cash")),
             const SizedBox(height: 24),
             if (isRequest)
               Row(children: [
                 Expanded(child: ElevatedButton(
                   onPressed: () { Navigator.pop(ctx); _updateStatus(booking['_id'], 'Rejected'); },
                   style: ElevatedButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 16)),
                   child: const Text("Decline"),
                 )),
                 const SizedBox(width: 16),
                 Expanded(child: ElevatedButton(
                   onPressed: () { Navigator.pop(ctx); _updateStatus(booking['_id'], 'Active'); },
                   style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6BFF), padding: const EdgeInsets.symmetric(vertical: 16)),
                   child: const Text("Accept"),
                 )),
               ])
              else if (booking['status'] == 'Active' || booking['status'] == 'On Way')
                Column(children: [
                    if (booking['status'] == 'Active')
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                              Navigator.pop(ctx);
                              
                              await _updateStatus(booking['_id'], 'On Way');
                              
                              if (_userId != null) {
                                await LocationSharingManager().startSharing(booking['_id'], _userId!);
                              }
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Journey Started! Customer notified.")));
                          },
                          icon: const Icon(Icons.bike_scooter),
                          label: const Text("Start Journey"),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(vertical: 16)),
                        ),
                      ),
                    if (booking['status'] == 'Active') const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: ElevatedButton(
                      onPressed: () {
                          if (_userId != null) {
                            Navigator.pop(ctx);
                            Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
                              bookingId: booking['_id'],
                              currentUserId: _userId!,
                              otherUserId: booking['customerId']['_id'],
                              otherUserName: booking['customerId']['name'],
                              isTechnician: true,
                            )));
                          }
                      },
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                      child: const Text("Chat with Customer"),
                    )),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () { Navigator.pop(ctx); _updateStatus(booking['_id'], 'Cancelled'); },
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 16)),
                            child: const Text("Cancel Job"),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async { 
                               Navigator.pop(ctx); 
                               await _updateStatus(booking['_id'], 'Completed'); 
                               
                               LocationSharingManager().stopSharing();
                               if (mounted) {
                                  RatingUtils.showRatingDialog(
                                    context: context,
                                    bookingId: booking['_id'],
                                    revieweeId: booking['customerId']['_id'],
                                    revieweeName: booking['customerId']['name'] ?? 'Customer',
                                    onReviewSubmitted: () => setState(() => _fetchBookings()),
                                  );
                               }
                            },
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(vertical: 16)),
                            child: const Text("Mark Completed"),
                          ),
                        )
                      ],
                    )
                ])
              else if (booking['status'] == 'Completed')
                   if (booking['hasReviewed'] == true)
                      const Center(child: Padding(padding: EdgeInsets.all(16), child: Text("Review Submitted ✅", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))))
                   else
                    SizedBox(width: double.infinity, child: ElevatedButton(
                    onPressed: () { 
                       Navigator.pop(ctx); 
                       _showRateCustomerDialog(context, booking);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6BFF), padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: const Text("Rate Customer"),
                    )),
                    if (booking['status'] == 'Active' || booking['status'] == 'On Way' || booking['status'] == 'Completed') ...[
                      const SizedBox(height: 16),
                      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _showDisputeDialog(booking['_id']); }, icon: const Icon(Icons.gavel, color: Colors.red), label: const Text("Raise Dispute", style: TextStyle(color: Colors.red)), style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), padding: const EdgeInsets.symmetric(vertical: 16))))
                    ]
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(children: [Icon(icon, color: Colors.grey), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)), Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))]))]),
    );
  }

  void _showRateCustomerDialog(BuildContext context, dynamic booking) {
    int rating = 5;
    final commentController = TextEditingController();
    
    showDialog(context: context, builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text("Rate Customer"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("How was your experience with this customer?"),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) => IconButton(
                icon: Icon(index < rating ? Icons.star : Icons.star_border, color: Colors.amber, size: 32),
                onPressed: () => setState(() => rating = index + 1),
              )),
            ),
            TextField(
              controller: commentController,
              decoration: const InputDecoration(hintText: "Review (optional)"),
            )
          ],
        ),
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(onPressed: () { 
             Navigator.pop(ctx);
             _submitReview(booking['_id'], booking['customerId']['_id'], rating, commentController.text);
          }, child: const Text("Submit"))
        ],
      )
    ));
  }
  
  Future<void> _submitReview(String bookingId, String customerId, int rating, String comment) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/reviews'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({
          'bookingId': bookingId,
          'revieweeId': customerId,
          'rating': rating,
          'comment': comment
        })
      );
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Review Submitted!")));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to submit review")));
    }
  }
}
