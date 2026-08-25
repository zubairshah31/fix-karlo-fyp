import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';
import 'location_picker_screen.dart';
import '../api_config.dart';

class CreateJobPostScreen extends StatefulWidget {
  const CreateJobPostScreen({super.key});

  @override
  State<CreateJobPostScreen> createState() => _CreateJobPostScreenState();
}

class _CreateJobPostScreenState extends State<CreateJobPostScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _deviceModelController = TextEditingController();
  final _addressController = TextEditingController();
  final _budgetController = TextEditingController();
  
  String _selectedCategory = 'Screen';
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  
  bool _isLoading = false;
  double? _pickedLat;
  double? _pickedLng;

  final List<String> _categories = [
    'Screen', 'Battery', 'Camera', 'Charging Port', 'Speaker', 'Motherboard', 'Software', 'Other'
  ];

  Future<void> _submitJob() async {
    if (_titleController.text.trim().isEmpty || 
        _descriptionController.text.trim().isEmpty ||
        _deviceModelController.text.trim().isEmpty ||
        _addressController.text.trim().isEmpty ||
        _selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all required fields.')));
      return;
    }

    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    final scheduledDate = DateTime(
      _selectedDate!.year, _selectedDate!.month, _selectedDate!.day,
      _selectedTime!.hour, _selectedTime!.minute,
    ).toIso8601String();

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/jobs'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({
          'title': _titleController.text.trim(),
          'description': _descriptionController.text.trim(),
          'category': _selectedCategory,
          'deviceModel': _deviceModelController.text.trim(),
          'address': _addressController.text.trim(),
          'scheduledDate': scheduledDate,
          'budget': double.tryParse(_budgetController.text) ?? 0,
          'lat': _pickedLat,
          'lng': _pickedLng,
        }),
      );

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Job posted to the public board!')));
          Navigator.pop(context);
        }
      } else {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: ${response.body}')));
      }
    } catch (e) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
       if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post a Job Request')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text("Broadcast your issue to all local technicians.", style: TextStyle(color: Colors.grey, fontSize: 16)),
            const SizedBox(height: 24),
            
            CustomTextField(controller: _titleController, hintText: 'Job Title (e.g., iPhone 13 Screen Repair)', prefixIcon: Icons.title),
            const SizedBox(height: 16),
            
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: InputDecoration(
                filled: true,
                fillColor: kFieldBackgroundColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                prefixIcon: const Icon(Icons.build_circle),
              ),
              items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => setState(() => _selectedCategory = val!),
            ),
            const SizedBox(height: 16),

            CustomTextField(controller: _deviceModelController, hintText: 'Device Model (e.g., iPhone 13 Pro)', prefixIcon: Icons.phone_android),
            const SizedBox(height: 16),
            
            CustomTextField(controller: _descriptionController, hintText: 'Describe the issue...', prefixIcon: Icons.description),
            const SizedBox(height: 16),

            CustomTextField(
              controller: _addressController, 
              hintText: 'Your Address', 
              prefixIcon: Icons.location_on,
              suffixIcon: IconButton(
                icon: const Icon(Icons.map_outlined, color: Colors.blue),
                onPressed: () async {
                  final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const LocationPickerScreen()));
                  if (result != null) {
                    setState(() {
                      _addressController.text = result['address'];
                      _pickedLat = result['lat'];
                      _pickedLng = result['lng'];
                    });
                  }
                },
              ),
            ),
            const SizedBox(height: 16),

            CustomTextField(
                controller: _budgetController, 
                hintText: 'Your Budget (Optional)', 
                prefixIcon: Icons.monetization_on,
                keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 30)));
                      if (picked != null) setState(() => _selectedDate = picked);
                    },
                    icon: const Icon(Icons.calendar_today),
                    label: Text(_selectedDate != null ? "${_selectedDate!.month}/${_selectedDate!.day}/${_selectedDate!.year}" : 'Select Date'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                      if (picked != null) setState(() => _selectedTime = picked);
                    },
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedTime != null ? _selectedTime!.format(context) : 'Select Time'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isLoading ? null : _submitJob,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D6BFF), padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Post Job Directly', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            )
          ],
        ),
      ),
    );
  }
}

