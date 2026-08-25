import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';

class CustomerMyPostsScreen extends StatefulWidget {
  const CustomerMyPostsScreen({super.key});

  @override
  State<CustomerMyPostsScreen> createState() => _CustomerMyPostsScreenState();
}

class _CustomerMyPostsScreenState extends State<CustomerMyPostsScreen> {
  List<dynamic> _myPosts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchMyPosts();
  }

  Future<void> _fetchMyPosts() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/jobs/my-posts'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _myPosts = jsonDecode(response.body);
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _acceptBid(String jobId, String bidId, String paymentMethod) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/jobs/$jobId/bids/$bidId/accept'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({'paymentMethod': paymentMethod}),
      );

      Navigator.pop(context); 

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(paymentMethod == 'Card' 
                ? 'Bid Accepted! Please go to My Bookings to pay online.' 
                : 'Bid Accepted! Job is now marked Active.'), 
              duration: const Duration(seconds: 4)
            )
          );
          _fetchMyPosts(); 
        }
      } else {
        final data = jsonDecode(response.body);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: ${data["message"]}')));
      }
    } catch (e) {
      Navigator.pop(context);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(title: const Text('My Broadcasts'), centerTitle: true),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _myPosts.isEmpty 
          ? const Center(child: Text("You haven't broadcasted any jobs yet.", style: TextStyle(fontSize: 16)))
          : RefreshIndicator(
              onRefresh: _fetchMyPosts,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _myPosts.length,
                itemBuilder: (context, index) {
                  final post = _myPosts[index];
                  final List bids = post['bids'] ?? [];
                  final isOpen = post['status'] == 'Open';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 1,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(post['category'], style: TextStyle(color: Colors.blue[600], fontWeight: FontWeight.bold, fontSize: 13)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isOpen ? Colors.green[100] : Colors.grey[300],
                                  borderRadius: BorderRadius.circular(8)
                                ),
                                child: Text(post['status'], style: TextStyle(color: isOpen ? Colors.green[800] : Colors.black54, fontWeight: FontWeight.bold, fontSize: 12)),
                              )
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(post['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                          const SizedBox(height: 4),
                          Text(post['description'], style: TextStyle(color: Colors.grey[700])),
                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 8),
                          
                          Row(
                             children: [
                               const Icon(Icons.gavel, size: 18, color: Colors.grey),
                               const SizedBox(width: 8),
                               Text("${bids.length} Bids Received", style: const TextStyle(fontWeight: FontWeight.bold)),
                             ],
                          ),
                          
                          if (bids.isNotEmpty) ...[
                             const SizedBox(height: 12),
                             ...bids.map((bid) {
                               final tech = bid['techId'] ?? {};
                               final rating = tech['averageRating']?.toStringAsFixed(1) ?? 'N/A';
                               final bool isAccepted = bid['status'] == 'Accepted';

                               return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                     border: Border.all(color: isAccepted ? Colors.green : Colors.grey.shade300, width: isAccepted ? 2 : 1),
                                     borderRadius: BorderRadius.circular(8),
                                     color: isAccepted ? Colors.green.shade50 : Colors.white
                                  ),
                                  child: Column(
                                     crossAxisAlignment: CrossAxisAlignment.start,
                                     children: [
                                        Row(
                                           children: [
                                              CircleAvatar(
                                                 radius: 16, 
                                                 backgroundImage: tech['profilePicUrl'] != null 
                                                     ? NetworkImage(ApiConfig.getImageUrl(tech['profilePicUrl'])) 
                                                     : null,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                   crossAxisAlignment: CrossAxisAlignment.start,
                                                   children: [
                                                      Text(tech['name'] ?? 'Technician', style: const TextStyle(fontWeight: FontWeight.bold)),
                                                      Row(
                                                         children: [
                                                            const Icon(Icons.star, size: 12, color: Colors.amber),
                                                            const SizedBox(width: 2),
                                                            Text(rating, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                                            const SizedBox(width: 8),
                                                            const Icon(Icons.work_history, size: 12, color: Colors.grey),
                                                            const SizedBox(width: 2),
                                                            Text(tech['experience'] ?? '', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                                         ],
                                                      )
                                                   ],
                                                ),
                                              ),
                                              Text("Rs. ${bid['bidAmount']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0D6BFF))),
                                           ],
                                        ),
                                        if (bid['message'] != null && bid['message'].toString().isNotEmpty) ...[
                                           const SizedBox(height: 8),
                                           Text('"${bid['message']}"', style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[700], fontSize: 13)),
                                        ],
                                        if (isOpen) ...[
                                           const SizedBox(height: 12),
                                           SizedBox(
                                              width: double.infinity,
                                              child: ElevatedButton(
                                                 onPressed: () {
                                                   showDialog(
                                                     context: context,
                                                     builder: (ctx) => AlertDialog(
                                                       title: const Text('Payment Method'),
                                                       content: const Text('How would you like to pay for this job?'),
                                                       actions: [
                                                         TextButton(
                                                           onPressed: () {
                                                             Navigator.pop(ctx);
                                                             _acceptBid(post['_id'], bid['_id'], 'Cash');
                                                           },
                                                           child: const Text('Cash'),
                                                         ),
                                                         ElevatedButton(
                                                           onPressed: () {
                                                             Navigator.pop(ctx);
                                                             _acceptBid(post['_id'], bid['_id'], 'Card');
                                                           },
                                                           style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                                                           child: const Text('Pay Online (Card)'),
                                                         ),
                                                       ],
                                                     ),
                                                   );
                                                 },
                                                 style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                                 child: const Text("Accept Offer"),
                                              ),
                                           )
                                        ] else if (isAccepted) ...[
                                            const SizedBox(height: 12),
                                            Row(
                                               mainAxisAlignment: MainAxisAlignment.center,
                                               children: const [
                                                  Icon(Icons.check_circle, color: Colors.green, size: 18),
                                                  SizedBox(width: 8),
                                                  Text("Winning Bidder", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
                                               ],
                                            )
                                        ]
                                     ],
                                  ),
                               );
                             }),
                          ]
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

