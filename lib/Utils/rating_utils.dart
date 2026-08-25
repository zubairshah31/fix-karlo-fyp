import 'dart:convert';
import '../api_config.dart';
import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';

class RatingUtils {
  static void showRatingDialog({
    required BuildContext context,
    required String bookingId,
    required String revieweeId,
    required String revieweeName,
    VoidCallback? onReviewSubmitted,
  }) {
    int rating = 5;
    final commentController = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false, 
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text('Rate $revieweeName', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("How was your experience?", style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) => IconButton(
                    icon: Icon(
                      index < rating ? Icons.star : Icons.star_border, 
                      color: Colors.amber, 
                      size: 36
                    ),
                    onPressed: () => setState(() => rating = index + 1),
                  )),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: commentController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Write a quick comment...',
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context), 
                child: const Text('Maybe Later', style: TextStyle(color: Colors.grey))
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _submitReview(context, bookingId, revieweeId, rating, commentController.text, onReviewSubmitted);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D6BFF),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text('Submit Review', style: TextStyle(color: Colors.white)),
              ),
            ],
            actionsAlignment: MainAxisAlignment.center,
          );
        },
      ),
    );
  }

  static Future<void> _submitReview(
    BuildContext context, 
    String bookingId, 
    String revieweeId, 
    int rating, 
    String comment,
    VoidCallback? onReviewSubmitted
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/reviews'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'bookingId': bookingId,
          'revieweeId': revieweeId,
          'rating': rating,
          'comment': comment
        }),
      );

      if (response.statusCode == 201) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Review Submitted! Thank you.")),
          );
          if (onReviewSubmitted != null) {
            onReviewSubmitted();
          }
        }
      } else {
        final body = jsonDecode(response.body);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(body['message'] ?? "Failed to submit review")),
          );
        }
      }
    } catch (e) {
      print("Review Submission Error: $e");
    }
  }
}

