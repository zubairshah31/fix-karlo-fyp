import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'my_bookings_screen.dart';
import '../api_config.dart';

class PaymentWebViewScreen extends StatefulWidget {
  final String htmlUrl;
  final Map<String, dynamic> bookingData;

  const PaymentWebViewScreen({super.key, required this.htmlUrl, required this.bookingData});

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _isProcessingSuccess = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
             setState(() { _isLoading = true; });
          },
          onPageFinished: (String url) async {
             setState(() { _isLoading = false; });
             
             if (url.contains('/api/payment/success')) {
                _handleSuccessReturn();
             } else if (url.contains('/api/payment/cancel')) {
                Navigator.pop(context, false); 
             }
          },
          onWebResourceError: (WebResourceError error) {},
        ),
      )
      ..loadHtmlString(widget.htmlUrl); 
  }

  Future<void> _handleSuccessReturn() async {
     if (_isProcessingSuccess) return;
     setState(() { _isProcessingSuccess = true; });

     if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment & Booking Confirmed!')));
         Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const MyBookingsScreen()), (r) => r.isFirst);
     }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Secure Card Payment", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Stack(
         children: [
            Column(
               children: [
                  Expanded(
                    child: WebViewWidget(controller: _controller),
                  )
               ]
            ),
            if (_isLoading || _isProcessingSuccess)
               const Center(child: CircularProgressIndicator())
         ],
      )
    );
  }
}

