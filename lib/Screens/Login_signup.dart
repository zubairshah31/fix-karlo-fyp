import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_links/app_links.dart';

import 'reset_password_screen.dart';
import 'verify_email_screen.dart';
import 'two_factor_screen.dart';
import 'home_screen.dart';
import 'common_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  StreamSubscription<Uri>? _linkSubscription;
  final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _initWarmLinkListener();
  }

  Future<void> _initWarmLinkListener() async {
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleLink(uri);
    });
  }

  void _handleLink(Uri uri) {
    if (uri.scheme == 'fixkarlo' && uri.pathSegments.isNotEmpty) {
      final token = uri.pathSegments.first;
      if (token.isEmpty) return;

      if (uri.host == 'reset-password') {
        print("Warm Start: Navigating to ResetPasswordScreen");
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ResetPasswordScreen(token: token),
          ),
        );
      } else if (uri.host == 'verify-email') {
        print("Warm Start: Navigating to VerifyEmailScreen");
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => VerifyEmailScreen(token: token),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _loginUser() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showErrorSnackBar('Please enter both email and password.');
      return;
    }

    setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final trustedDeviceToken = prefs.getString('trustedDeviceToken');

    try {
      final response = await http.post(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/auth/signin'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, dynamic>{
          'email': email,
          'password': password,
          'trustedDeviceToken': trustedDeviceToken,
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (response.statusCode == 200) {
        await prefs.setString('accessToken', data['token']);

        if (data['refreshToken'] != null) {
          await prefs.setString('refreshToken', data['refreshToken']);
        }
        if (data['trustedDeviceToken'] != null) {
          await prefs.setString(
            'trustedDeviceToken',
            data['trustedDeviceToken'],
          );
        }
        await prefs.setString('userRole', data['user']['role']);
        await prefs.setString('userStatus', data['user']['status']);
        await prefs.setString('userName', data['user']['name']);
        await prefs.setString('userId', data['user']['userId']);
        navigateOnLogin(context, data['user']['role'], data['user']['status']);
      } else if (response.statusCode == 202) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => TwoFactorScreen(email: email),
          ),
        );
      } else {
        _showErrorSnackBar('Error: ${data['message']}');
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('Error connecting to server: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showManualVerificationDialog(BuildContext context) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Manual Verification'),
        content: TextField(
          controller: tokenController,
          decoration: const InputDecoration(
            hintText: 'Paste Verification Token',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (tokenController.text.isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => VerifyEmailScreen(token: tokenController.text.trim()),
                  ),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset(
                  'assets/Login logo.png',
                  height: 150,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.settings_suggest_rounded,
                      size: 60,
                      color: Colors.black87,
                    );
                  },
                ),
                const SizedBox(height: 24),

                CustomTextField(
                  controller: _emailController,
                  hintText: 'Email Address',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _passwordController,
                  hintText: 'Password',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(() => _obscurePassword = !_obscurePassword);
                    },
                  ),
                ),
                const SizedBox(height: 12),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ForgotPasswordScreen(),
                        ),
                      );
                    },
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(
                        color: kPrimaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: _isLoading ? null : _loginUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 5,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          'Log In',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
                const SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Don't have an account? ",
                      style: TextStyle(color: Colors.grey[700], fontSize: 15),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const SignUpScreen(),
                          ),
                        );
                      },
                      child: const Text(
                        'Sign Up',
                        style: TextStyle(
                          color: kPrimaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (context) => const HomeScreen(isGuest: true)),
                    );
                  },
                  child: const Text('Continue as Guest', style: TextStyle(color: Colors.grey)),
                ),
                const SizedBox(height: 20),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _cnicController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  UserRole _selectedRole = UserRole.technician;
  bool _isLoading = false;

  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _confirmPasswordError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _cnicController.dispose();
    super.dispose();
  }

  void _validateFields() {
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    setState(() {
      if (email.isNotEmpty && !email.contains('@')) {
        _emailError = 'Please enter a valid email address';
      } else {
        _emailError = null;
      }

      final phoneRegex = RegExp(r'^03\d{9}$');
      if (phone.isNotEmpty && !phoneRegex.hasMatch(phone)) {
        _phoneError = 'Must be 11 digits and start with 03';
      } else {
        _phoneError = null;
      }

      final passwordRegex = RegExp(
        r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z\d]).{8,}$',
      );
      if (password.isNotEmpty && !passwordRegex.hasMatch(password)) {
        _passwordError = '8+ chars, with letter, number, & special char';
      } else {
        _passwordError = null;
      }

      if (confirmPassword.isNotEmpty && password != confirmPassword) {
        _confirmPasswordError = "Passwords do not match";
      } else {
        _confirmPasswordError = null;
      }
    });
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _signUpUser() async {
    _validateFields();
    if (_emailError != null ||
        _phoneError != null ||
        _passwordError != null ||
        _confirmPasswordError != null) {
      _showErrorSnackBar('Please fix the errors in the form.');
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    final role = _selectedRole == UserRole.technician
        ? 'technician'
        : 'customer';

    if (name.isEmpty || email.isEmpty || phone.isEmpty || password.isEmpty) {
      _showErrorSnackBar('Please fill in all required fields.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/auth/signup'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{
          'name': name,
          'email': email,
          'phone': phone,
          'password': password,
          'role': role,
          'cnicNumber': _cnicController.text.trim(),
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (response.statusCode == 201) {
        Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (context) => VerifyEmailScreen(token: null, email: email),
            ),
        );
      } else {
        _showErrorSnackBar('Error: ${data['message']}');
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar(
        'Error connecting to server. Please check your network.',
      );
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showManualVerificationDialog(BuildContext context) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registration Successful'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
             const Text("Please check your email for a verification link.\n\nOr if you have a code, enter it below:"),
             const SizedBox(height: 16),
             TextField(
              controller: tokenController,
              decoration: const InputDecoration(
                hintText: 'Paste Verification Token',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (tokenController.text.isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => VerifyEmailScreen(token: tokenController.text.trim(), email: _emailController.text.trim()),
                  ),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext content) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.black87,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                const Text(
                  'Join Fix Karlo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 32),
                CustomTextField(
                  controller: _nameController,
                  hintText: 'Full Name',
                  keyboardType: TextInputType.name,
                  suffixIcon: Icon(
                    Icons.person_outline_rounded,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _emailController,
                  hintText: 'Email Address',
                  keyboardType: TextInputType.emailAddress,
                  onChanged: (value) => _validateFields(),
                  errorText: _emailError,
                  suffixIcon: Icon(
                    Icons.email_outlined,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _passwordController,
                  hintText: 'Password',
                  obscureText: _obscurePassword,
                  onChanged: (value) => _validateFields(),
                  errorText: _passwordError,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(() => _obscurePassword = !_obscurePassword);
                    },
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _confirmPasswordController,
                  hintText: 'Confirm Password',
                  obscureText: _obscureConfirmPassword,
                  onChanged: (value) => _validateFields(),
                  errorText: _confirmPasswordError,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(
                        () =>
                            _obscureConfirmPassword = !_obscureConfirmPassword,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _phoneController,
                  hintText: 'Phone (e.g., 03001234567)',
                  keyboardType: TextInputType.phone,
                  onChanged: (value) => _validateFields(),
                  errorText: _phoneError,
                  suffixIcon: Icon(
                    Icons.phone_outlined,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                        return SizeTransition(
                          sizeFactor: animation,
                          axisAlignment: -1.0,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                  child: _selectedRole == UserRole.technician
                      ? Padding(
                          key: const ValueKey('cnicField'),
                          padding: const EdgeInsets.only(bottom: 16.0),
                          child: CustomTextField(
                            controller: _cnicController,
                            hintText: 'CNIC (e.g., 42000-1234567-8)',
                            keyboardType: TextInputType.number,
                            suffixIcon: Icon(
                              Icons.credit_card_rounded,
                              color: Colors.grey[600],
                            ),
                          ),
                        )
                      : const SizedBox(key: ValueKey('noCnicField')),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Text(
                    'Your Role',
                    style: TextStyle(
                      color: Colors.grey[800],
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                RoleSelector(
                  selectedRole: _selectedRole,
                  onRoleSelected: (role) {
                    setState(() => _selectedRole = role);
                  },
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _isLoading ? null : _signUpUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 5,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          'Create Account',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Already have an account? ",
                      style: TextStyle(color: Colors.grey[700], fontSize: 15),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pop();
                      },
                      child: const Text(
                        'Log In',
                        style: TextStyle(
                          color: kPrimaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _isLoading = false;
  bool _emailSent = false;
  bool _showInput = false;

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _sendResetLink() async {
    String email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _showErrorSnackBar('Please enter a valid email address.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/auth/forgot-password'),
        headers: <String, String>{
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{'email': email}),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
            _emailSent = true; 
            _isLoading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reset link sent! Please check your email.'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        _showErrorSnackBar('Error: ${data['message']}');
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error connecting to server: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  void _verifyToken() {
       if (_tokenController.text.isNotEmpty) {
           Navigator.push(
               context,
               MaterialPageRoute(
                   builder: (context) => ResetPasswordScreen(token: _tokenController.text.trim()),
               ),
           );
       }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Forgot Password', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _emailSent ? _buildVerificationUI() : _buildEmailInputUI(),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailInputUI() {
      return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.lock_reset_rounded, size: 60, color: Colors.grey[700]),
            const SizedBox(height: 24),
            const Text('Reset Your Password', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)),
            const SizedBox(height: 16),
            Text('Enter the email associated with your account and we\'ll send an email with instructions to reset your password.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.grey[700])),
            const SizedBox(height: 32),
            CustomTextField(
              controller: _emailController,
              hintText: 'Email Address',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _sendResetLink,
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 5,
              ),
              child: _isLoading
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : const Text('Send Reset Link', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            ),
          ],
      );
  }

  Widget _buildVerificationUI() {
      return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
              const Icon(Icons.mark_email_read_outlined, size: 80, color: Colors.blue),
              const SizedBox(height: 24),
              Text(_showInput ? "Enter Reset Code" : "Check Your Email", textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(
                 _showInput 
                    ? "Please enter the reset code from your email."
                    : "Reset instructions sent to ${_emailController.text}.\nPlease check your inbox.",
                 textAlign: TextAlign.center,
                 style: TextStyle(fontSize: 15, color: Colors.grey[600])
              ),
              const SizedBox(height: 32),

              if (_showInput) ...[
                 TextField(
                    controller: _tokenController,
                    keyboardType: TextInputType.text, 
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, letterSpacing: 2),
                    decoration: const InputDecoration(hintText: "Enter Token", border: OutlineInputBorder()),
                 ),
                 const SizedBox(height: 24),
                 ElevatedButton(
                    onPressed: _verifyToken, 
                    
                    
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6BFF), padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: const Text("Verify Code"),
                 ),
                 const SizedBox(height: 16),
                 TextButton(onPressed: () => setState(() => _showInput = false), child: const Text("Back to Instructions"))
              ] else ...[
                 const SizedBox(height: 24),
                 OutlinedButton.icon(
                    onPressed: () => setState(() => _showInput = true),
                    icon: const Icon(Icons.keyboard),
                    label: const Text("Enter Reset Code Manually"),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), side: const BorderSide(color: Color(0xFF0D6BFF))),
                 ),
                 const SizedBox(height: 12),
                 TextButton(
                     onPressed: () => setState(() => _emailSent = false), 
                     child: const Text("Resend Email / Change Email", style: TextStyle(color: Colors.grey))
                 )
              ]
          ],
      );
  }
}
