import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'package:geolocator/geolocator.dart';

class JobBoardScreen extends StatefulWidget {
  const JobBoardScreen({super.key});

  @override
  State<JobBoardScreen> createState() => _JobBoardScreenState();
}

class _JobBoardScreenState extends State<JobBoardScreen> {
  List<dynamic> _openJobs = [];
  bool _isLoading = true;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _fetchOpenJobs();
  }

  Future<void> _fetchOpenJobs() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    final uid = prefs.getString('userId');

    try {
      String url = '${ApiConfig.baseUrl}/api/jobs/open';
      try {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
          Position position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
          url += '?lat=${position.latitude}&lng=${position.longitude}';
        }
      } catch (e) {
        
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _openJobs = jsonDecode(response.body);
            _userId = uid;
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

  void _showBidDialog(dynamic job) {
    final amountController = TextEditingController();
    final messageController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("Place Bid for ${job['title']}", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "Your Bid Amount (Rs.)", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: messageController,
              decoration: const InputDecoration(labelText: "Message to Customer (Optional)", border: OutlineInputBorder()),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              child: const Text("Submit Bid"),
              onPressed: () async {
                final bidAmount = double.tryParse(amountController.text);
                if (bidAmount == null || bidAmount <= 0) {
                   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enter a valid amount")));
                   return;
                }
                Navigator.pop(ctx);
                await _submitBid(job['_id'], bidAmount, messageController.text);
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _submitBid(String jobId, double amount, String message) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/jobs/$jobId/bids'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({"bidAmount": amount, "message": message}),
      );

      if (response.statusCode == 200) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bid placed successfully!')));
        _fetchOpenJobs();
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to place bid: ${response.body}')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(title: const Text('Global Job Board'), centerTitle: true),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _openJobs.isEmpty 
          ? const Center(child: Text("No open jobs available right now. Check back later!"))
          : RefreshIndicator(
              onRefresh: _fetchOpenJobs,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _openJobs.length,
                itemBuilder: (context, index) {
                  final job = _openJobs[index];
                  final customer = job['customerId'];
                  
                  final dateRaw = DateTime.parse(job['scheduledDate']);
                  final dateStr = "${dateRaw.month}/${dateRaw.day}/${dateRaw.year} ${dateRaw.hour}:${dateRaw.minute.toString().padLeft(2, '0')}";
                  final createdRaw = DateTime.parse(job['createdAt']);
                  final createdStr = "${createdRaw.month}/${createdRaw.day}";

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(job['category'], style: TextStyle(color: Colors.blue[600], fontWeight: FontWeight.bold, fontSize: 13)),
                              Text(createdStr, style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(job['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                          const SizedBox(height: 8),
                          Text(job['description'], style: TextStyle(color: Colors.grey[700])),
                          const SizedBox(height: 12),
                          const Divider(),
                          const SizedBox(height: 12),
                          Row(children: [const Icon(Icons.phone_android, size: 16, color: Colors.grey), const SizedBox(width: 8), Text(job['deviceModel'])]),
                          const SizedBox(height: 6),
                          Row(children: [const Icon(Icons.calendar_today, size: 16, color: Colors.grey), const SizedBox(width: 8), Text(dateStr)]),
                          const SizedBox(height: 6),
                          Row(children: [const Icon(Icons.location_on, size: 16, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(job['address']))]),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("Customer Budget", style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  Text("Rs. ${job['budget']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                ],
                              ),
                              Builder(
                                builder: (context) {
                                  bool hasBid = false;
                                  if (job['bids'] != null && _userId != null) {
                                      hasBid = (job['bids'] as List).any((b) => b['techId'] == _userId || (b['techId'] is Map && b['techId']['_id'] == _userId));
                                  }
                                  
                                  return ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                       backgroundColor: hasBid ? Colors.white : const Color(0xFF0D6BFF),
                                       foregroundColor: hasBid ? const Color(0xFF0D6BFF) : Colors.white,
                                       side: hasBid ? const BorderSide(color: Color(0xFF0D6BFF)) : null,
                                    ),
                                    onPressed: () => _showBidDialog(job),
                                    child: Text(hasBid ? "Revise Bid" : "Place Bid"),
                                  );
                                }
                              )
                            ],
                          )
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

