import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'login_signup.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String? token; 
  final String? email; 
  const VerifyEmailScreen({super.key, this.token, this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  String _message = "Enter verification code";
  bool _isError = false;
  bool _isLoading = false;
  bool _showInput = false;
  final TextEditingController _codeController = TextEditingController();

  Future<void> _resendCode() async {
      if (widget.email == null) return;
      setState(() => _isLoading = true);
      try {
          final response = await http.post(
             Uri.parse('https://fix-karlo-backend.onrender.com/api/auth/resend-verification'),
             headers: {'Content-Type': 'application/json'},
             body: jsonEncode({'email': widget.email})
          );
          if (response.statusCode == 200) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Verification code resent! Check your email."), backgroundColor: Colors.green));
          } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: ${jsonDecode(response.body)['message']}"), backgroundColor: Colors.red));
          }
      } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to connect to server."), backgroundColor: Colors.red));
      }
      setState(() => _isLoading = false);
  }

  
  @override
  void initState() {
    super.initState();
    if (widget.token != null) {
      _verifyEmailToken(widget.token!);
    }
  }

  Future<void> _verifyEmailToken(String token) async {
    setState(() {
         _isLoading = true;
         _message = "Verifying...";
    });

    try {
      final response = await http.get(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/auth/verify/$token'),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          _message = data['message'];
          _isError = false;
          _isLoading = false;
        });
        Timer(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const LoginScreen()),
              (route) => false,
            );
          }
        });
      } else {
        setState(() {
          _message = data['message'];
          _isError = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _message = "Error: Could not connect to the server.";
        _isError = true;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
      if (widget.token != null) {
          
           return Scaffold(
              appBar: AppBar(title: const Text("Verify Email")),
              body: Center(
                 child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                       if (_isLoading) const CircularProgressIndicator(),
                       const SizedBox(height: 20),
                       Text(_message, textAlign: TextAlign.center, style: TextStyle(color: _isError ? Colors.red : Colors.black, fontSize: 16)),
                    ]
                 )
              )
           );
      }

      return Scaffold(
          appBar: AppBar(title: const Text("Verify Email")),
          body: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      const Icon(Icons.mark_email_read_outlined, size: 80, color: Colors.blue),
                      const SizedBox(height: 24),
                      Text(
                         _showInput ? "Enter Verification Code" : "Check Your Email",
                         textAlign: TextAlign.center,
                         style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)
                      ),
                      const SizedBox(height: 12),
                      Text(
                         _showInput 
                           ? "Please enter the 6-digit code sent to your email." 
                           : "We have sent a verification link to your email.\nPlease check your inbox and click the link to verify.",
                         textAlign: TextAlign.center,
                         style: TextStyle(fontSize: 15, color: Colors.grey[600])
                      ),
                      
                      const SizedBox(height: 32),
                      
                      if (_showInput) ...[
                          if (_isLoading) const Center(child: CircularProgressIndicator()) else ...[
                            TextField(
                                controller: _codeController,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 24, letterSpacing: 8),
                                maxLength: 6,
                                decoration: const InputDecoration(
                                    hintText: "000000",
                                    border: OutlineInputBorder(),
                                    counterText: ""
                                ),
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton(
                                onPressed: () {
                                    if (_codeController.text.isNotEmpty) {
                                        _verifyEmailToken(_codeController.text);
                                    }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D6BFF),
                                  padding: const EdgeInsets.symmetric(vertical: 16)
                                ),
                                child: const Text("Verify Code"),
                            ),
                            const SizedBox(height: 16),
                            TextButton(
                                onPressed: () => setState(() => _showInput = false),
                                child: const Text("Back to Instructions")
                            )
                          ]
                      ] else ...[
                          const SizedBox(height: 24),
                          OutlinedButton.icon(
                              onPressed: () => setState(() => _showInput = true),
                              icon: const Icon(Icons.keyboard),
                              label: const Text("Enter Code Manually"),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                side: const BorderSide(color: Color(0xFF0D6BFF))
                              ),
                          ),
                          const SizedBox(height: 12),
                          if (widget.email != null)
                            TextButton(
                                onPressed: _isLoading ? null : _resendCode,
                                child: const Text("Resend Email", style: TextStyle(color: Colors.grey))
                            )
                      ]
                  ]
              )
          )
      );
  }
}
