import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'chat_screen.dart';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'book_now_screen.dart';
import '../api_config.dart';

class TechnicianDetailsScreen extends StatefulWidget {
  final dynamic technician;
  const TechnicianDetailsScreen({super.key, required this.technician});

  @override
  State<TechnicianDetailsScreen> createState() => _TechnicianDetailsScreenState();
}

class _TechnicianDetailsScreenState extends State<TechnicianDetailsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _reviews = [];
  bool _isLoadingReviews = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchReviews();
  }

  Future<void> _fetchReviews() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/reviews/technician/${widget.technician['_id']}'),
      );

      if (response.statusCode == 200) {
        if (mounted) {
           setState(() {
             _reviews = jsonDecode(response.body);
             _isLoadingReviews = false;
           });
        }
      } else {
        if (mounted) setState(() => _isLoadingReviews = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingReviews = false);
    }
  }

  Future<void> _startDiscussion(dynamic tech) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    final userId = prefs.getString('userId');

    if (token == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please login to message technicians")));
      return;
    }

    try {
      showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
      
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'techId': tech['_id'],
          'deviceModel': 'Inquiry',
          'issueDescription': 'Preliminary Discussion',
          'scheduledDate': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
          'address': 'Chat Discussion',
          'price': 0, 
          'selectedService': {
            'name': 'Discussion',
            'price': 0
          }
        }),
      );

      if (!mounted) return;
      Navigator.pop(context); 

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final booking = data['booking'];
        Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(
          bookingId: booking['_id'],
          currentUserId: userId,
          otherUserName: tech['name'],
          otherUserId: tech['_id'],
          isTechnician: false,
        )));
      } else {
        final err = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err['message'] ?? "Failed to start chat")));
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = const Color(0xFFF9F9F9);
    final cardColor = Colors.white;
    final primaryColor = const Color(0xFF0D6BFF);
    final tech = widget.technician;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.white, 
        elevation: 0, 
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          Hero(
            tag: 'tech_profile_${tech['_id']}',
            child: CircleAvatar(
               radius: 50,
               backgroundImage: tech['selfieWithDateUrl'] != null 
                  ? NetworkImage(ApiConfig.getImageUrl(tech['selfieWithDateUrl'])) 
                  : null,
               child: tech['selfieWithDateUrl'] == null ? const Icon(Icons.person, size: 50) : null,
            ),
          ),
          const SizedBox(height: 16),
          Text(tech['name'] ?? "Unknown", style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
               const Icon(Icons.star, color: Colors.amber, size: 20),
               const SizedBox(width: 4),
               Text("${tech['averageRating']?.toStringAsFixed(1) ?? '0.0'}", style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
               const SizedBox(width: 4),
               Text("(${tech['totalReviews'] ?? 0} reviews)", style: TextStyle(color: Colors.grey[600], fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Text("Certified Technician with ${tech['experience'] ?? 'N/A'} of experience", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
          
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _startDiscussion(tech),
                icon: const Icon(Icons.chat_outlined, size: 18),
                label: const Text("Message to Discuss"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12)),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: Colors.white, 
                borderRadius: BorderRadius.circular(8), 
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)]
              ),
              labelColor: primaryColor,
              unselectedLabelColor: Colors.grey,
              tabs: const [
                Tab(height: 32, text: "Services"),
                Tab(height: 32, text: "Reviews"),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildServicesTab(tech, cardColor, primaryColor),
                _buildReviewsTab(cardColor),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildServicesTab(dynamic tech, Color cardColor, Color btnColor) {
    List<dynamic> skills = tech['skills'] ?? [];
    if (skills.isEmpty) return const Center(child: Text("No services listed", style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: skills.length,
      itemBuilder: (context, index) {
        final skill = skills[index];
        final rating = double.tryParse(skill['averageRating']?.toString() ?? "0") ?? 0.0;
        final count = skill['reviewCount'] ?? 0;
        
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0,2))]),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: Colors.grey[200], child: const Icon(Icons.phone_android, color: Colors.black54)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(skill['name'], style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                         Row(children: List.generate(5, (i) => Icon(Icons.star, size: 12, color: i < rating ? Colors.amber : Colors.grey[300]))), 
                         const SizedBox(width: 4),
                         Text("($count)", style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text("Rs. ${skill['price']}", style: TextStyle(color: Colors.grey[700], fontSize: 13)),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () {
                   Navigator.push(context, MaterialPageRoute(builder: (_) => BookNowScreen(technician: tech, skill: skill)));
                },
                style: ElevatedButton.styleFrom(backgroundColor: btnColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: const Text("Book Now", style: TextStyle(fontSize: 12)),
              )
            ],
          ),
        );
      },
    );
  }

  Widget _buildReviewsTab(Color cardColor) {
     if (_isLoadingReviews) return const Center(child: CircularProgressIndicator());
     if (_reviews.isEmpty) return const Center(child: Text("No reviews yet", style: TextStyle(color: Colors.grey)));

     return ListView.builder(
       padding: const EdgeInsets.all(16),
       itemCount: _reviews.length,
       itemBuilder: (context, index) {
         final r = _reviews[index];
         return Container(
           margin: const EdgeInsets.only(bottom: 16),
           padding: const EdgeInsets.all(16),
           decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)]),
           child: Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Row(
                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
                 children: [
                   Text(r['customer']?['name'] ?? "User", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                   Row(children: List.generate(5, (i) => Icon(Icons.star, size: 14, color: i < (r['rating'] ?? 0) ? Colors.amber : Colors.grey[300])))
                 ],
               ),
               const SizedBox(height: 8),
               Text(r['comment'] ?? "", style: TextStyle(color: Colors.grey[800])),
             ],
           ),
         );
       },
     );
  }
}

