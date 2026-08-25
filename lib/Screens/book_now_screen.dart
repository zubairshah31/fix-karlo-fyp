import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'dart:convert';
import '../api_config.dart';
import 'my_bookings_screen.dart';
import '../api_config.dart';
import 'payment_webview_screen.dart';
import '../api_config.dart';
import 'location_picker_screen.dart';
import '../api_config.dart';

class BookNowScreen extends StatefulWidget {
  final dynamic technician;
  final dynamic skill; 

  const BookNowScreen({super.key, required this.technician, this.skill});

  @override
  State<BookNowScreen> createState() => _BookNowScreenState();
}

class _BookNowScreenState extends State<BookNowScreen> {
  bool _isLoading = false;
  final _addressController = TextEditingController();
  final _problemController = TextEditingController();
  final _deviceController = TextEditingController();
  DateTime? _selectedDate;
  String? _selectedAvailabilityTime;
  String _selectedPaymentMethod = "Cash";
  double? _pickedLat;
  double? _pickedLng;

  @override
  void initState() {
    super.initState();
    if (widget.skill != null) {
      _problemController.text = widget.skill['name'];
    } else {
        _problemController.text = "General Service";
    }
  }

  Future<void> _confirmBooking() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');

    if (token == null) {
       setState(() => _isLoading = false);
       return;
    }
    
    final priceStr = widget.skill?['price']?.toString() ?? widget.technician['serviceCharges']?.toString() ?? "0";
    final price = double.tryParse(priceStr) ?? 0;

    if (price <= 0) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid Amount: Price must be greater than 0.')));
       setState(() => _isLoading = false);
       return;
    }

    if (_selectedAvailabilityTime == null) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an available time.')));
       setState(() => _isLoading = false);
       return;
    }

    Map<String, dynamic> bookingData = {
          'techId': widget.technician['_id'],
          'selectedService': { 
             'name': widget.skill?['name'] ?? "General Service",
             'price': price
          },
          'issueDescription': _problemController.text,
          'deviceModel': _deviceController.text.isNotEmpty ? _deviceController.text : "Standard Device",
          'scheduledDate': _combineDateTime(_selectedDate, _selectedAvailabilityTime).toIso8601String(),
          'address': _addressController.text.isEmpty ? "Current Location" : _addressController.text,
          'price': price,
          'paymentMethod': _selectedPaymentMethod,
          'lat': _pickedLat,
          'lng': _pickedLng,
    };

    
    

    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/bookings'),
        headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
        },
        body: jsonEncode(bookingData),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
         if (mounted) {
             ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking Confirmed!')));
             Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const MyBookingsScreen()), (r) => r.isFirst);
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

  DateTime _combineDateTime(DateTime? date, String? timeOption) {
    final d = date ?? DateTime.now();
    int h = 9;
    int m = 0;
    if (timeOption != null) {
       final matches = RegExp(r'(\d+):(\d+)\s*(AM|PM)').firstMatch(timeOption);
       if (matches != null) {
           h = int.parse(matches.group(1)!);
           m = int.parse(matches.group(2)!);
           final amPm = matches.group(3);
           if (amPm == 'PM' && h < 12) h += 12;
           if (amPm == 'AM' && h == 12) h = 0;
       }
    }
    return DateTime(d.year, d.month, d.day, h, m);
  }

  @override
  Widget build(BuildContext context) {
    
    final bgColor = const Color(0xFFF9F9F9);
    final cardColor = Colors.white;
    final primaryColor = const Color(0xFF0D6BFF);
    
    final tech = widget.technician;
    final skillName = widget.skill?['name'] ?? "General Service";
    final priceStr = widget.skill?['price']?.toString() ?? widget.technician['serviceCharges']?.toString() ?? "0";
    final price = double.tryParse(priceStr) ?? 0;
    
    
    final total = price;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text("Booking Details", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
             
             Container(
               padding: const EdgeInsets.all(16),
               decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
               child: Row(
                 children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundImage: tech['selfieWithDateUrl'] != null 
                        ? NetworkImage(ApiConfig.getImageUrl(tech['selfieWithDateUrl'])) 
                        : null,
                       child: tech['selfieWithDateUrl'] == null ? const Icon(Icons.person) : null,
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tech['name'] ?? "Technician", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16)),
                        Text(skillName, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                        const SizedBox(height: 4),
                        Row(children: List.generate(5, (i) => Icon(Icons.star, size: 14, color: i < (tech['averageRating'] ?? 0) ? Colors.amber : Colors.grey[400]))),
                      ],
                    )
                 ],
               ),
             ),
             
             const SizedBox(height: 24),
             
             
             
             Container(
               padding: const EdgeInsets.all(16),
               decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)),
               child: Column(
                 children: [
                    ListTile(
                      leading: const Icon(Icons.calendar_today, color: Colors.blue),
                      title: Text(_selectedDate == null ? "Select Date" : "${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}"),
                      onTap: () async {
                         final picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                         if (picked != null) setState(() => _selectedDate = picked);
                      }
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.access_time, color: Colors.blue),
                      title: const Text("Select Available Time"),
                      trailing: DropdownButton<String>(
                        value: _selectedAvailabilityTime,
                        hint: const Text("Time Slot", style: TextStyle(fontSize: 14)),
                        items: (tech['availableTimeSlots'] != null && (tech['availableTimeSlots'] as List).isNotEmpty)
                           ? (tech['availableTimeSlots'] as List).map((slot) {
                               return DropdownMenuItem<String>(
                                 value: slot.toString(),
                                 child: Text(slot.toString()),
                               );
                             }).toList()
                           : null, 
                        onChanged: (tech['availableTimeSlots'] != null && (tech['availableTimeSlots'] as List).isNotEmpty)
                          ? (val) => setState(() => _selectedAvailabilityTime = val)
                          : null,
                        disabledHint: const Text("No slots available", style: TextStyle(color: Colors.red)),
                      ),
                    ),
                 ],
               ),
             ),

             const SizedBox(height: 24),
             
             Container(
               padding: const EdgeInsets.all(20),
               decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)), 
               child: Column(
                 children: [
                   _row("Service Price", "Rs. ${price.toStringAsFixed(0)}", false),
                   const Divider(height: 24),
                   _row("Total Payable", "Rs. ${total.toStringAsFixed(0)}", true),
                 ],
               ),
             ),

             const SizedBox(height: 24),

             
             Container(
               padding: const EdgeInsets.all(16),
               decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)),
               child: Column(
                 children: [
                    TextField(
                      controller: _deviceController,
                      decoration: const InputDecoration(
                        labelText: "Device Model (e.g. iPhone 13)",
                        border: InputBorder.none,
                        icon: Icon(Icons.phone_android, color: Colors.grey)
                      ),
                    ),
                    const Divider(),
                    TextField(
                      controller: _problemController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: "Issue Description",
                        hintText: "Describe the problem...",
                        border: InputBorder.none,
                        icon: Icon(Icons.description, color: Colors.grey)
                      ),
                    ),
                 ],
               ),
             ),

             const SizedBox(height: 24),
             
             
             Container(
               padding: const EdgeInsets.all(16),
               decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)),
               child: Column(
                 children: [
                    TextField(
                      controller: _addressController,
                      style: const TextStyle(color: Colors.black),
                      decoration: InputDecoration(
                        labelText: "Location",
                        labelStyle: const TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                        icon: const Icon(Icons.location_on, color: Colors.grey),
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
                        hintText: "Enter Address (Default: Current)",
                        hintStyle: const TextStyle(color: Colors.grey)
                      ),
                    ),
                   const Divider(color: Colors.grey),
                   Row(
                     children: [
                       const Icon(Icons.payment, color: Colors.grey),
                       const SizedBox(width: 16),
                       Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           const Text("Payment Method", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                           DropdownButton<String>(
                             value: _selectedPaymentMethod,
                             underline: const SizedBox(),
                             items: <String>['Cash', 'Card'].map((String value) {
                               return DropdownMenuItem<String>(
                                 value: value,
                                 child: Text(value, style: const TextStyle(fontSize: 14)),
                               );
                             }).toList(),
                             onChanged: (val) {
                               if (val != null) setState(() => _selectedPaymentMethod = val);
                             },
                           ),
                         ],
                       )
                     ],
                   )
                 ],
               ),
             ),
             
             const SizedBox(height: 32),
             
             SizedBox(
               width: double.infinity,
               child: ElevatedButton(
                 onPressed: (_isLoading || total <= 0 || (tech['availableTimeSlots'] == null || (tech['availableTimeSlots'] as List).isEmpty)) ? null : _confirmBooking,
                 style: ElevatedButton.styleFrom(
                   backgroundColor: (total <= 0) ? Colors.grey : primaryColor,
                   padding: const EdgeInsets.symmetric(vertical: 16),
                   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                 ),
                 child: _isLoading 
                   ? const CircularProgressIndicator(color: Colors.white) 
                   : Text((tech['availableTimeSlots'] == null || (tech['availableTimeSlots'] as List).isEmpty) ? "Not Available" : "Confirm Booking", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
               ),
             )
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String val, bool isBold) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        Text(val, style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }
}

