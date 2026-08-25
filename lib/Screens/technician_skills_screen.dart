import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'dart:convert';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';

class TechnicianSkillsScreen extends StatefulWidget {
  const TechnicianSkillsScreen({super.key});

  @override
  State<TechnicianSkillsScreen> createState() => _TechnicianSkillsScreenState();
}

class _TechnicianSkillsScreenState extends State<TechnicianSkillsScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  List<Map<String, dynamic>> _skills = [];
  
  final TextEditingController _skillPriceController = TextEditingController();
  final List<String> _categories = ['Screen', 'Battery', 'Camera', 'Charging Port', 'Speaker', 'Motherboard', 'Software'];
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _fetchSkills();
  }

  Future<void> _fetchSkills() async {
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
            if (data['skills'] != null) {
              _skills = List<Map<String, dynamic>>.from(
                data['skills'].map((s) => {
                  'name': s['name'] ?? s.toString(), 
                  'price': s['price'] ?? 0
                })
              );
            }
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSkills() async {
    setState(() => _isSaving = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    try {
      
      
      
      
      
      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/api/technician/profile'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'skills': _skills,
        }),
      );

      if (response.statusCode == 200) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Skills updated!')));
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to update.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _addSkill() {
    final name = _selectedCategory;
    final price = int.tryParse(_skillPriceController.text.trim()) ?? 0;

    if (name != null && name.isNotEmpty) {
      if (_skills.any((s) => s['name'] == name)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Skill already added!')));
        return;
      }
      setState(() {
        _skills.add({'name': name, 'price': price});
        _selectedCategory = null;
        _skillPriceController.clear();
      });
      _saveSkills(); 
      
      
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Manage Skills')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2, 
                          child: Container(
                             padding: const EdgeInsets.symmetric(horizontal: 12),
                             decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(10)),
                             child: DropdownButtonHideUnderline(
                               child: DropdownButton<String>(
                                 hint: const Text("Select Part"),
                                 value: _selectedCategory,
                                 isExpanded: true,
                                 items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                                 onChanged: (val) => setState(() => _selectedCategory = val),
                               ),
                             )
                          )
                        ),
                       const SizedBox(width: 8),
                       Expanded(flex: 1, child: CustomTextField(controller: _skillPriceController, hintText: 'Price', keyboardType: TextInputType.number)),
                       IconButton(icon: const Icon(Icons.add_circle, color: kPrimaryColor, size: 32), onPressed: _addSkill),
                     ],
                   ),
                   const SizedBox(height: 20),
                   Expanded(
                     child: _skills.isEmpty 
                     ? const Center(child: Text("No skills added yet.", style: TextStyle(color: Colors.grey)))
                     : ListView.builder(
                        itemCount: _skills.length,
                        itemBuilder: (context, index) {
                          final skill = _skills[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(skill['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Rs. ${skill['price']}'),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  setState(() => _skills.removeAt(index));
                                },
                              ),
                            ),
                          );
                        },
                     ),
                   ),
                   const SizedBox(height: 16),
                   SizedBox(
                     width: double.infinity,
                     child: ElevatedButton(
                       onPressed: _isSaving ? null : _saveSkills,
                        style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimaryColor, 
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                      ),
                       child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("Save & Update", style: TextStyle(fontSize: 16, color: Colors.white)),
                     ),
                   )
                ],
              ),
            ),
      ),
    );
  }
}

