import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'dart:convert';
import '../api_config.dart';
import 'package:image_picker/image_picker.dart';
import '../api_config.dart';
import 'package:http_parser/http_parser.dart';
import '../api_config.dart';
import 'dart:typed_data';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';
import 'login_signup.dart';
import '../api_config.dart';

class TechnicianProfileScreen extends StatefulWidget {
  const TechnicianProfileScreen({super.key});

  @override
  State<TechnicianProfileScreen> createState() => _TechnicianProfileScreenState();
}

class _TechnicianProfileScreenState extends State<TechnicianProfileScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _experienceController = TextEditingController();
  final _serviceChargesController = TextEditingController();
  final _bioController = TextEditingController();
  
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isAvailable = true;
  String? _profileImageUrl;
  
  XFile? _pickedFile;
  Uint8List? _webImageBytes;
  
  List<String> _availableTimeSlots = [];
  final List<String> _allSlots = ['09:00 AM', '12:00 PM', '03:00 PM', '06:00 PM'];
  
  int _imageCacheBuster = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    if (token == null) return;

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/auth/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _nameController.text = data['name'] ?? '';
            _emailController.text = data['email'] ?? '';
            _phoneController.text = data['phone'] ?? '';
            _experienceController.text = data['experience'] ?? '';
            _serviceChargesController.text = (data['serviceCharges'] ?? 0).toString();
            _bioController.text = data['bio'] ?? '';
            _isAvailable = data['isAvailable'] ?? true;
            _profileImageUrl = data['selfieWithDateUrl'];
            if (data['availableTimeSlots'] != null) {
               _availableTimeSlots = List<String>.from(data['availableTimeSlots']);
            }
            _imageCacheBuster = DateTime.now().millisecondsSinceEpoch;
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

  void _pickImage() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take a Photo'),
              onTap: () async {
                Navigator.pop(context);
                final picker = ImagePicker();
                final pickedFile = await picker.pickImage(source: ImageSource.camera);
                if (pickedFile != null) {
                  final bytes = await pickedFile.readAsBytes();
                  setState(() {
                    _pickedFile = pickedFile;
                    _webImageBytes = bytes;
                  });
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () async {
                Navigator.pop(context);
                final picker = ImagePicker();
                final pickedFile = await picker.pickImage(source: ImageSource.gallery);
                if (pickedFile != null) {
                  final bytes = await pickedFile.readAsBytes();
                  setState(() {
                    _pickedFile = pickedFile;
                    _webImageBytes = bytes;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      var request = http.MultipartRequest('PUT', Uri.parse('${ApiConfig.baseUrl}/api/technician/profile'));
      request.headers['Authorization'] = 'Bearer $token';

      request.fields['name'] = _nameController.text;
      request.fields['email'] = _emailController.text;
      request.fields['phone'] = _phoneController.text;
      request.fields['experience'] = _experienceController.text;
      request.fields['serviceCharges'] = _serviceChargesController.text;
      request.fields['bio'] = _bioController.text;
      request.fields['isAvailable'] = _isAvailable.toString();
      request.fields['availableTimeSlots'] = jsonEncode(_availableTimeSlots);

      if (_pickedFile != null && _webImageBytes != null) {
        request.files.add(http.MultipartFile.fromBytes(
          'profilePicture',
          _webImageBytes!,
          filename: _pickedFile!.name,
        ));
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully!')));
            _fetchProfile(); 
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to update profile.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                   Center(
                     child: Stack(
                       children: [
                         CircleAvatar(
                           radius: 50,
                           backgroundColor: Colors.grey[200],
                           backgroundImage: _webImageBytes != null 
                              ? MemoryImage(_webImageBytes!) 
                              : (_profileImageUrl != null ? NetworkImage("${ApiConfig.getImageUrl(_profileImageUrl)}?v=$_imageCacheBuster") as ImageProvider : null),
                           child: (_webImageBytes == null && _profileImageUrl == null) ? const Icon(Icons.person, size: 50, color: Colors.grey) : null,
                         ),
                         Positioned(
                           bottom: 0,
                           right: 0,
                           child: InkWell(
                             onTap: _pickImage,
                             child: const CircleAvatar(
                               radius: 18,
                               backgroundColor: kPrimaryColor,
                               child: Icon(Icons.camera_alt, color: Colors.white, size: 18),
                             ),
                           ),
                         )
                       ],
                     ),
                   ),
                   const SizedBox(height: 24),
                   
                   CustomTextField(controller: _nameController, hintText: 'Name', prefixIcon: Icons.person),
                   const SizedBox(height: 12),
                   CustomTextField(controller: _emailController, hintText: 'Email', prefixIcon: Icons.email),
                   const SizedBox(height: 12),
                   CustomTextField(controller: _phoneController, hintText: 'Phone', prefixIcon: Icons.phone),
                   const SizedBox(height: 12),
                   CustomTextField(controller: _experienceController, hintText: 'Experience (e.g., 5 Years)', prefixIcon: Icons.work),
                   const SizedBox(height: 12),
                   CustomTextField(controller: _bioController, hintText: 'Bio (e.g., Expert iPhone Screen Repair Tech)', prefixIcon: Icons.info_outline),
                   const SizedBox(height: 12),
                   CustomTextField(
                       controller: _serviceChargesController, 
                       hintText: 'Base Service Charge', 
                       keyboardType: TextInputType.number,
                       prefixIcon: null, 
                       suffixIcon: Padding(padding: const EdgeInsets.all(12), child: Text("Rs.", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[600])))
                   ),
                   const SizedBox(height: 20),
                   
                   SwitchListTile(
                     title: const Text('Available for Work'),
                     value: _isAvailable,
                     onChanged: (val) => setState(() => _isAvailable = val),
                   ),
                   const SizedBox(height: 12),
                   Row(
                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
                     children: [
                       const Text("Available Time Slots", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                       TextButton.icon(
                         onPressed: () async {
                           final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                           if (picked != null) {
                             if (!mounted) return;
                             final formattedTime = picked.format(context);
                             if (!_availableTimeSlots.contains(formattedTime)) {
                               setState(() => _availableTimeSlots.add(formattedTime));
                             }
                           }
                         },
                         icon: const Icon(Icons.add),
                         label: const Text("Add Time"),
                       )
                     ],
                   ),
                   const SizedBox(height: 8),
                   _availableTimeSlots.isEmpty 
                    ? const Text("No time slots added. You will not be bookable.", style: TextStyle(color: Colors.red, fontSize: 12))
                    : Wrap(
                        spacing: 8.0,
                        children: _availableTimeSlots.map((slot) {
                          return Chip(
                            label: Text(slot),
                            deleteIcon: const Icon(Icons.cancel, size: 18),
                            onDeleted: () {
                              setState(() {
                                _availableTimeSlots.remove(slot);
                              });
                            },
                          );
                        }).toList(),
                      ),
                   const Divider(),
                   ElevatedButton(
                     onPressed: _isSaving ? null : _saveProfile,
                     style: ElevatedButton.styleFrom(
                       backgroundColor: kPrimaryColor, 
                       padding: const EdgeInsets.symmetric(vertical: 16)
                     ),
                     child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text('Save Changes', style: TextStyle(fontSize: 18)),
                   ),
                   const SizedBox(height: 24),
                   SizedBox(
                     width: double.infinity,
                     child: OutlinedButton.icon(
                       onPressed: _logout,
                       icon: const Icon(Icons.logout, color: Colors.red),
                       label: const Text("Logout", style: TextStyle(color: Colors.red)),
                       style: OutlinedButton.styleFrom(
                         side: const BorderSide(color: Colors.red),
                         padding: const EdgeInsets.symmetric(vertical: 16),
                       ),
                     ),
                   ),
                   const SizedBox(height: 30),
                ],
              ),
            ),
    );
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
}
