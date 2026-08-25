import 'dart:convert';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../api_config.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'login_signup.dart';
import 'book_now_screen.dart';
import 'my_bookings_screen.dart';
import 'live_tracking_screen.dart';
import 'package:fix_karlo/Screens/notification_screen.dart';
import 'technician_details_screen.dart'; 
import 'chat_list_screen.dart';
import '../Utils/rating_utils.dart';
import 'customer_profile_screen.dart';
import 'create_job_post_screen.dart' as fix_karlo_create_job;
import 'customer_my_posts_screen.dart' as fix_karlo_my_posts;
import 'package:firebase_messaging/firebase_messaging.dart';

class HomeScreen extends StatefulWidget {
  final bool isGuest; 

  const HomeScreen({super.key, this.isGuest = false});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      CustomerHomeContent(isGuest: widget.isGuest),
      const MyBookingsScreen(),
      ChatListScreen(),
      CustomerProfileScreen(),
    ];
  }

  void _onItemTapped(int index) {
    if (widget.isGuest && index > 0) {
       _showGuestRestrictedDialog();
       return;
    }
    setState(() => _selectedIndex = index);
  }

  void _showGuestRestrictedDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white, 
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Join Fix Karlo to\nView Details", 
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black, fontSize: 22, fontWeight: FontWeight.bold)
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                     Navigator.pop(context);
                     Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                        (route) => false,
                     );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D6BFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                  ),
                  child: const Text("Sign Up / Login", style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Later", style: TextStyle(color: Colors.grey)),
              )
            ],
          ),
        ),
      ),
    );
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
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: "My Jobs"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Chat"),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),
    ));
  }
}

class CustomerHomeContent extends StatefulWidget {
  final bool isGuest;
  const CustomerHomeContent({super.key, required this.isGuest});

  @override
  State<CustomerHomeContent> createState() => _CustomerHomeContentState();
}

class _CustomerHomeContentState extends State<CustomerHomeContent> {
  List<dynamic> _technicians = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  
  String _selectedCategory = 'All';
  double _minRating = 0;
  double _maxPrice = 20000;
  String _sortBy = 'relevance';
  final List<String> _categories = ['All', 'Screen', 'Battery', 'Camera', 'Charging Port', 'Speaker', 'Motherboard', 'Software'];
  
  List<dynamic> _activeBookings = [];
  bool _isFetchingActive = true;
  IO.Socket? _homeSocket;

  @override
  void initState() {
    super.initState();
    _fetchTechnicians();
    _fetchActiveBookings();
    _initHomeSocket();
    if (!widget.isGuest) {
      _updateFCMToken();
    }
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

  void _initHomeSocket() {
     _homeSocket = IO.io('${ApiConfig.baseUrl}', <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': true,
        'forceNew': true,
     });

     _homeSocket!.on('location_update', (data) {
        
        if (mounted && data != null) {
          setState(() {
            for (var booking in _activeBookings) {
              if (booking['_id'] == data['bookingId']) {
                booking['techId']['currentLocation'] = {
                  'lat': data['lat'],
                  'lng': data['lng']
                };
                break;
              }
            }
          });
        }
     });

     _homeSocket!.on('booking_completed', (data) {
        if (mounted && data != null) {
          RatingUtils.showRatingDialog(
            context: context,
            bookingId: data['bookingId'],
            revieweeId: data['techId'],
            revieweeName: 'Technician',
          );
          _fetchActiveBookings(); 
        }
     });

     
     _homeSocket!.onConnect((_) {
        for (var booking in _activeBookings) {
          _homeSocket!.emit('join_room', booking['_id']);
        }
     });
  }

  @override
  void dispose() {
    _homeSocket?.disconnect();
    _homeSocket?.dispose();
    super.dispose();
  }

  Future<void> _fetchActiveBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    if (token == null) return;
    
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings/customer'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final List all = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _activeBookings = all.where((b) => b['status'] == 'Active' || b['status'] == 'On Way').toList();
            _isFetchingActive = false;
          });
          
          if (_homeSocket != null && _homeSocket!.connected) {
            for (var booking in _activeBookings) {
              _homeSocket!.emit('join_room', booking['_id']);
            }
          }
        }
      }
    } catch (e) {
       if (mounted) setState(() => _isFetchingActive = false);
    }
  }

  Future<void> _fetchTechnicians({String? query}) async {
    setState(() => _isLoading = true);
    try {
      String url = '${ApiConfig.baseUrl}/api/technician/verified?';
      if (query != null && query.isNotEmpty) url += 'search=$query&';
      url += 'category=$_selectedCategory&minRating=$_minRating&maxPrice=$_maxPrice&sort=$_sortBy';
      
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        if (mounted) {
            setState(() {
              _technicians = jsonDecode(response.body);
              _isLoading = false;
            });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _logout() async {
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
        print("Logout API error: $e");
      }
    }
    await prefs.clear();
    if (mounted) {
       Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false
       );
    }
  }

  void _showGuestRestrictedDialog() {
     showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white, 
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Join Fix Karlo to\nView Details", 
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black, fontSize: 22, fontWeight: FontWeight.bold)
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                     Navigator.pop(context);
                     Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                        (route) => false,
                     );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D6BFF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                  ),
                  child: const Text("Sign Up / Login", style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Later", style: TextStyle(color: Colors.grey)),
              )
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = const Color(0xFFF5F5F5);
    final cardColor = Colors.white;
    final primaryColor = const Color(0xFF0D6BFF);

    return Scaffold(
      backgroundColor: bgColor,
      floatingActionButton: widget.isGuest ? null : FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const fix_karlo_create_job.CreateJobPostScreen()));
        },
        backgroundColor: const Color(0xFF0D6BFF),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Post a Job", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
             const Icon(Icons.settings, color: Color(0xFF0D6BFF)), 
             const SizedBox(width: 8),
             const Text("Fix Karlo", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
           if (!widget.isGuest) ...[
             IconButton(icon: const Icon(Icons.podcasts, color: Colors.blue), onPressed: () {
                 Navigator.push(context, MaterialPageRoute(builder: (_) => const fix_karlo_my_posts.CustomerMyPostsScreen()));
             }),
             IconButton(icon: const Icon(Icons.notifications_none, color: Colors.black), onPressed: () {
                 Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationScreen()));
             })
           ],
           IconButton(
             icon: Icon(widget.isGuest ? Icons.login : Icons.logout, color: widget.isGuest ? const Color(0xFF0D6BFF) : Colors.red),
             onPressed: _logout
           ),
           const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             TextField(
               controller: _searchController,
               onSubmitted: (val) => _fetchTechnicians(query: val),
               style: const TextStyle(color: Colors.black),
               decoration: InputDecoration(
                 hintText: "What needs fixing today?",
                 hintStyle: TextStyle(color: Colors.grey[600]),
                 prefixIcon: Icon(Icons.search, color: Colors.grey[600]),
                 filled: true,
                 fillColor: Colors.white,
                 border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
               ),
             ),
             const SizedBox(height: 12),
             
             
             if (_activeBookings.isNotEmpty)
               _buildActiveJobsCarousel(),
               
             const SizedBox(height: 12),
             
             SingleChildScrollView(
               scrollDirection: Axis.horizontal,
               child: Row(
                 crossAxisAlignment: CrossAxisAlignment.center,
                 children: [
                   _buildDropdownFilter(
                       "Category",
                       _selectedCategory,
                       _categories,
                       (val) { setState(() => _selectedCategory = val!); _fetchTechnicians(query: _searchController.text); }
                   ),
                   const SizedBox(width: 8),
                   _buildToggleButton("Pro Services (4+ Stars)", _minRating == 4, (val) {
                       setState(() => _minRating = val ? 4 : 0);
                       _fetchTechnicians(query: _searchController.text);
                   }),
                   const SizedBox(width: 8),
                   _buildBudgetFilter(),
                 ],
               ),
             ),
             const SizedBox(height: 16),
             Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                   Text("${_technicians.length} results", style: TextStyle(color: Colors.grey[700], fontSize: 13, fontWeight: FontWeight.w500)),
                   const Spacer(),
                   Text("Sort by: ", style: TextStyle(color: Colors.grey[700], fontSize: 13, fontWeight: FontWeight.normal)),
                   DropdownButtonHideUnderline(
                     child: DropdownButton<String>(
                       isDense: true,
                       value: _sortBy,
                       icon: const Icon(Icons.keyboard_arrow_down, size: 16, color: Colors.black),
                       style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                       onChanged: (String? newValue) {
                         if (newValue != null) {
                           setState(() => _sortBy = newValue);
                           _fetchTechnicians(query: _searchController.text);
                         }
                       },
                       items: const [
                         DropdownMenuItem(value: 'relevance', child: Text('Relevance')),
                         DropdownMenuItem(value: 'best_rated', child: Text('Best Rated')),
                         DropdownMenuItem(value: 'price_low', child: Text('Price: Low to High')),
                         DropdownMenuItem(value: 'price_high', child: Text('Price: High to Low')),
                         DropdownMenuItem(value: 'newest', child: Text('Newest Arrivals')),
                       ],
                     ),
                   ),
                ],
             ),
             const SizedBox(height: 16),
             Expanded(
               child: _isLoading 
                ? ListView.builder(
                    itemCount: 5,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemBuilder: (context, index) => Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: Row(
                          children: [
                            const CircleAvatar(radius: 30, backgroundColor: Colors.white),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(width: 120, height: 16, color: Colors.white),
                                  const SizedBox(height: 8),
                                  Container(width: double.infinity, height: 12, color: Colors.white),
                                  const SizedBox(height: 6),
                                  Container(width: 80, height: 12, color: Colors.white),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(width: 80, height: 36, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
                          ],
                        ),
                      ),
                    ),
                  )
                : _technicians.isEmpty 
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[400])
                            .animate(onPlay: (controller) => controller.repeat(reverse: true))
                            .scaleXY(end: 1.1, duration: 1.seconds, curve: Curves.easeInOut),
                          const SizedBox(height: 16),
                          Text("No technicians found", style: TextStyle(color: Colors.grey[600], fontSize: 18, fontWeight: FontWeight.bold))
                            .animate().fadeIn(duration: 600.ms).slideY(begin: 0.3),
                        ],
                      ),
                    )
                  : ListView.builder(
                    itemCount: _technicians.length,
                    itemBuilder: (context, index) {
                      final tech = _technicians[index];
                      final bioOrSkill = (tech['bio'] != null && tech['bio'].toString().trim().isNotEmpty) 
                          ? tech['bio'] 
                          : "Certified Technician with ${tech['experience'] ?? '2'} Years of experience";

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]
                        ),
                        child: Row(
                          children: [
                             Hero(
                               tag: 'tech_profile_${tech['_id']}',
                               child: CircleAvatar(
                                 radius: 30,
                                 backgroundImage: tech['selfieWithDateUrl'] != null 
                                   ? NetworkImage(ApiConfig.getImageUrl(tech['selfieWithDateUrl'])) 
                                   : null,
                                 child: tech['selfieWithDateUrl'] == null ? const Icon(Icons.person) : null,
                               ),
                             ),
                             const SizedBox(width: 12),
                             Expanded(
                               child: Column(
                                 crossAxisAlignment: CrossAxisAlignment.start,
                                 children: [
                                   Text(tech['name'] ?? "Unknown", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                                   const SizedBox(height: 4),
                                   Text(bioOrSkill, 
                                     maxLines: 1, overflow: TextOverflow.ellipsis,
                                     style: TextStyle(color: Colors.grey[600], fontSize: 13, fontStyle: FontStyle.italic)
                                   ),
                                   const SizedBox(height: 6),
                                   Row(
                                     children: List.generate(5, (i) => Icon(
                                       Icons.star, 
                                       size: 14, 
                                       color: i < (tech['averageRating'] ?? 0) ? Colors.amber : Colors.grey[400])
                                     ),
                                   )
                                 ],
                               ),
                             ),
                             ElevatedButton(
                               onPressed: () {
                                 if (widget.isGuest) {
                                   _showGuestRestrictedDialog();
                                 } else {
                                   Navigator.push(context, MaterialPageRoute(builder: (_) => TechnicianDetailsScreen(technician: tech)));
                                 }
                               },
                               style: ElevatedButton.styleFrom(
                                 backgroundColor: primaryColor,
                                 shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                 padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                               ),
                               child: Text(widget.isGuest ? "View Profile" : "Book Now", style: const TextStyle(fontSize: 12)),
                             )
                          ],
                        ),
                      );
                    },
                  ),
             )
          ],
        ),
      ),
    );
  }

  Widget _buildActiveJobsCarousel() {
    return SizedBox(
      height: 180,
      child: PageView.builder(
        itemCount: _activeBookings.length,
        itemBuilder: (context, index) {
          final booking = _activeBookings[index];
          final tech = booking['techId'] ?? {};
          final dest = booking['destinationLocation'] ?? {'lat': 0.0, 'lng': 0.0};
          final techLoc = tech['currentLocation'];
          
          double distance = -1;
          if (techLoc != null && techLoc['lat'] != null) {
             final dc = const Distance();
             distance = dc.as(LengthUnit.Meter, 
                LatLng(techLoc['lat'], techLoc['lng']), 
                LatLng(dest['lat'], dest['lng'])
             );
          }
          final status = (booking['status'] ?? "").toString();
          
          Color statusColor = status == 'On Way' ? Colors.green : const Color(0xFF0D6BFF);
          String statusMsg = status == 'On Way' ? "Technician is On Way" : "Service Scheduled";
          IconData statusIcon = status == 'On Way' ? Icons.motorcycle : Icons.calendar_today;

          if (status == 'On Way' && distance > 0) {
             if (distance < 50) {
                statusMsg = "Technician is here!";
                statusColor = Colors.green;
             } else if (distance < 500) {
                statusMsg = "Technician is around corner";
                statusColor = Colors.orange;
             }
          }
          
          bool showMap = status == 'On Way';

          return Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(tech['name'] ?? "Technician", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(booking['deviceModel'] ?? "Repair", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 12, color: statusColor),
                            const SizedBox(width: 4),
                            Text(statusMsg, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (status == 'On Way')
                        ElevatedButton(
                          onPressed: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTrackingScreen(
                                  bookingId: booking['_id'],
                                  technicianName: tech['name'] ?? 'Technician',
                                  destinationLocation: dest,
                                  initialTechLocation: techLoc,
                                  status: status, 
                            )));
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6BFF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          child: const Text("Track Live", style: TextStyle(fontSize: 12)),
                        )
                    ],
                  ),
                ),
                if (showMap)
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.grey[100]),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter: techLoc != null ? LatLng(techLoc['lat'], techLoc['lng']) : LatLng(dest['lat'], dest['lng']),
                          initialZoom: 14.0,
                          interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png', 
                            subdomains: const ['a','b','c','d'],
                            retinaMode: RetinaMode.isHighDensity(context),
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(point: LatLng(dest['lat'], dest['lng']), child: const Icon(Icons.location_on, color: Colors.red, size: 20)),
                              if (techLoc != null && status == 'On Way')
                                Marker(point: LatLng(techLoc['lat'], techLoc['lng']), child: const Icon(Icons.motorcycle, color: Colors.blue, size: 20)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                else
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.blue.withOpacity(0.05)),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.access_time_filled, color: Color(0xFF0D6BFF), size: 30),
                        SizedBox(height: 4),
                        Text("Scheduled", style: TextStyle(fontSize: 10, color: Color(0xFF0D6BFF), fontWeight: FontWeight.bold))
                      ],
                    ),
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  String _getPrimarySkill(dynamic tech) {
     if (tech['skills'] != null && (tech['skills'] as List).isNotEmpty) {
       return tech['skills'][0]['name'];
     }
     return "Technician";
  }

  Widget _buildDropdownFilter(String title, String currentValue, List<String> options, Function(String?) onChanged) {
     return Container(
         padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
         decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey[300]!)),
         child: DropdownButtonHideUnderline(
           child: DropdownButton<String>(
             isDense: true,
             value: currentValue,
             icon: const Icon(Icons.keyboard_arrow_down, size: 18),
             style: const TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.w500),
             onChanged: onChanged,
             items: options.map<DropdownMenuItem<String>>((String value) {
               return DropdownMenuItem<String>(value: value, child: Text(value == 'All' ? title : value));
             }).toList(),
           ),
         ),
     );
  }

  Widget _buildToggleButton(String label, bool isSelected, Function(bool) onToggle) {
    return GestureDetector(
       onTap: () => onToggle(!isSelected),
       child: Container(
           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
           decoration: BoxDecoration(
               color: isSelected ? const Color(0xFFE8F0FE) : Colors.white, 
               borderRadius: BorderRadius.circular(8), 
               border: Border.all(color: isSelected ? Colors.blue : Colors.grey[300]!)
           ),
           child: Text(label, style: TextStyle(color: isSelected ? Colors.blue : Colors.black, fontSize: 14, fontWeight: FontWeight.w500)),
       )
    );
  }

  Widget _buildBudgetFilter() {
     return GestureDetector(
       onTap: () {
          showModalBottomSheet(context: context, builder: (BuildContext context) {
               return StatefulBuilder(
                 builder: (BuildContext context, StateSetter setModalState) {
                   return Container(
                     padding: const EdgeInsets.all(24),
                     height: 200,
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         const Text("Max Budget", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                         const SizedBox(height: 16),
                         Slider(
                           value: _maxPrice,
                           min: 500,
                           max: 20000,
                           divisions: 39,
                           label: _maxPrice.round().toString(),
                           onChanged: (double value) {
                             setModalState(() => _maxPrice = value);
                           },
                           onChangeEnd: (double value) {
                             setState(() => _maxPrice = value);
                             _fetchTechnicians(query: _searchController.text);
                             Navigator.pop(context);
                           },
                         )
                       ],
                     )
                   );
                 }
               );
            });
       },
       child: Container(
           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
           decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey[300]!)),
           child: const Row(
              children: [
                 Text("Budget ", style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.w500)),
                 Icon(Icons.keyboard_arrow_down, size: 18, color: Colors.black),
              ],
           )
       )
     );
  }
}
