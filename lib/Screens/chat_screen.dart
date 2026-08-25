import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'live_tracking_screen.dart';
import '../services/location_service.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatScreen extends StatefulWidget {
  final String bookingId;
  final String currentUserId; 
  final String otherUserName;
  final String otherUserId; 
  final bool isTechnician; 

  const ChatScreen({
    super.key,
    required this.bookingId,
    required this.currentUserId,
    required this.otherUserName,
    required this.otherUserId,
    this.isTechnician = false, 
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<dynamic> _messages = [];
  Map<String, dynamic>? _booking;
  bool _isLoading = true;
  final ImagePicker _picker = ImagePicker();
  IO.Socket? socket;

  @override
  void initState() {
    super.initState();
    _fetchData();
    _initSocket();
  }

  void _initSocket() {
    socket = IO.io('https://fix-karlo-backend.onrender.com', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
    });
    socket!.connect();
    socket!.onConnect((_) {
       socket!.emit('register', widget.currentUserId);
       socket!.emit('join_room', widget.bookingId);
    });

    socket!.on('receive_message', (data) {
      if (mounted) {
        setState(() {
          
          bool exists = _messages.any((m) => m['_id'] == data['_id'] || (m['status'] == 'sending' && m['text'] == data['text'] && m['senderId'] == data['senderId']));
          if (!exists) {
            _messages.add(data);
            
            _messages.removeWhere((m) => m['status'] == 'sending' && m['text'] == data['text']);
          } else {
             int idx = _messages.indexWhere((m) => m['status'] == 'sending' && m['text'] == data['text']);
             if (idx != -1) {
                _messages[idx] = data;
             }
          }
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    });

    socket!.on('offer_accepted', (data) {
       if (mounted) _fetchData(); 
    });
  }

  @override
  void dispose() {
    if (socket != null) {
      socket!.off('receive_message');
      socket!.off('offer_accepted');
      socket!.disconnect();
      socket!.dispose();
    }
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    
    _fetchBookingDetails();
    _fetchMessages().then((_) {
       if (mounted) setState(() => _isLoading = false);
    });
    
    
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _fetchBookingDetails() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      final response = await http.get(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/bookings/${widget.bookingId}'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
         if (mounted) setState(() => _booking = jsonDecode(response.body));
      }
    } catch (_) {}
  }

  Future<void> _fetchMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      final response = await http.get(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/chat/${widget.bookingId}'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
          if (mounted) {
              setState(() => _messages = jsonDecode(response.body));
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _scrollToBottom();
              });
          }
      }
    } catch (e) {
      print("Chat fetch error: $e");
    }
  }

  Future<void> _makePhoneCall() async {
    if (_booking == null) return;
    final otherParty = widget.isTechnician ? _booking!['customerId'] : _booking!['techId'];
    final phoneNumber = otherParty?['phone'];

    if (phoneNumber != null && phoneNumber.toString().isNotEmpty) {
      final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber.toString());
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      }
    }
  }

  void _scrollToBottom() {
    if (!mounted) return;
    if (_scrollController.hasClients) {
      _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  void _showLightbox(String url) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
        body: Center(
          child: InteractiveViewer(
             child: _buildImageWidget(url, height: null, fit: BoxFit.contain),
          ),
        ),
      ),
    ));
  }

  Widget _buildImageWidget(String url, {double? height, BoxFit fit = BoxFit.cover}) {
     if (url.startsWith('data:')) {
       try {
         return Image.memory(base64Decode(url.split(',')[1]), height: height, fit: fit);
       } catch (e) { return const Icon(Icons.broken_image, size: 50, color: Colors.grey); }
     } else if (url.startsWith('file')) {
       return Image.file(File(url.replaceFirst('file://', '')), height: height, fit: fit);
     } else {
       String fullUrl = url;
       if (url.isNotEmpty && !url.startsWith('http')) {
         fullUrl = 'https://fix-karlo-backend.onrender.com/' + url;
       }
       return Image.network(
         fullUrl, 
         height: height, 
         fit: fit, 
         errorBuilder: (c, e, s) => const Icon(Icons.broken_image, size: 50, color: Colors.grey)
       );
     }
  }

  Future<void> _sendMessage({String type = 'text', String? text, String? imageUrl, int? amount, String? proposedTime}) async {
    if ((text == null || text.trim().isEmpty) && imageUrl == null && amount == null) return;
    
    final msgData = {
      'bookingId': widget.bookingId,
      'senderId': widget.currentUserId,
      'receiverId': widget.otherUserId,
      'text': text ?? '',
      'type': type,
      'imageUrl': imageUrl,
      'amount': amount,
      'proposedTime': proposedTime,
      'timestamp': DateTime.now().toIso8601String(),
    };

    try {
      if (socket != null && socket!.connected) {
         socket!.emit('send_message', msgData);
         if (mounted) {
           setState(() {
             _messages.add({
               ...msgData,
               '_id': 'temp_${DateTime.now().millisecondsSinceEpoch}',
               'status': 'sending'
             });
           });
           _messageController.clear();
           WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
         }
      }
    } catch (e) {}
  }

  Future<void> _acceptCharge(String messageId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      final response = await http.patch(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/chat/$messageId/accept'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Charge accepted & Added to Total!")));
         _fetchMessages();
         if (socket != null && socket!.connected) {
             socket!.emit('offer_accepted', {'bookingId': widget.bookingId, 'messageId': messageId});
         }
      }
    } catch (e) {}
  }

  Future<void> _acceptTimeOffer(String messageId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      final response = await http.patch(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/chat/$messageId/accept_time'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("New Time Schedule Accepted!")));
         _fetchBookingDetails();
         _fetchMessages();
         if (socket != null && socket!.connected) {
             socket!.emit('offer_accepted', {'bookingId': widget.bookingId, 'messageId': messageId});
         }
      }
    } catch (e) {}
  }

  Future<void> _acceptProposal(String messageId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken');
    try {
      final response = await http.patch(
        Uri.parse('https://fix-karlo-backend.onrender.com/api/chat/$messageId/accept_proposal'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Proposal Accepted! Job is now Active.")));
         _fetchBookingDetails();
         _fetchMessages();
         if (socket != null && socket!.connected) {
             socket!.emit('offer_accepted', {'bookingId': widget.bookingId, 'messageId': messageId});
         }
      }
    } catch (e) {}
  }

  void _pickAndSendImage() {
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
                final XFile? image = await _picker.pickImage(source: ImageSource.camera);
                if (image == null) return;
                final bytes = await image.readAsBytes();
                final base64Image = base64Encode(bytes);
                final dataUrl = "data:image/${image.path.split('.').last};base64,$base64Image";
                _sendMessage(type: 'image', imageUrl: dataUrl);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () async {
                Navigator.pop(context);
                final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
                if (image == null) return;
                final bytes = await image.readAsBytes();
                final base64Image = base64Encode(bytes);
                final dataUrl = "data:image/${image.path.split('.').last};base64,$base64Image";
                _sendMessage(type: 'image', imageUrl: dataUrl);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddProposalDialog() async {
    final amountController = TextEditingController();
    final descController = TextEditingController();
    DateTime? selectedDateTime;
    final isInquiry = (_booking?['price'] ?? 0) == 0;

    String title = isInquiry ? "Send Official Proposal" : "Request Extra Charge";
    String descLabel = isInquiry ? "What needs fixing?" : "Description (e.g. New Part)";
    String btnLabel = isInquiry ? "Send Proposal" : "Send Request";

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: descController, decoration: InputDecoration(labelText: descLabel)),
                TextField(controller: amountController, decoration: const InputDecoration(labelText: "Amount (Rs.)"), keyboardType: TextInputType.number),
                if (isInquiry) ...[
                  const SizedBox(height: 16),
                  const Text("Suggested Appointment Time:", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 30)));
                      if (d == null) return;
                      final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                      if (t == null) return;
                      setDialogState(() { selectedDateTime = DateTime(d.year, d.month, d.day, t.hour, t.minute); });
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(selectedDateTime == null ? "Select Date & Time" : selectedDateTime.toString().substring(0,16)),
                  ),
                ]
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () {
                 final amount = int.tryParse(amountController.text);
                 if (amount == null || amount <= 0) return;
                 Navigator.pop(ctx);
                 _sendMessage(type: isInquiry ? 'proposal' : 'charge_request', text: descController.text, amount: amount, proposedTime: selectedDateTime?.toIso8601String());
              }, 
              child: Text(btnLabel)
            )
          ],
        ),
      ),
    );
  }

  void _showUpdateTimeDialog() async {
    final pickedDate = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 30)));
    if (pickedDate == null) return;
    final pickedTime = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (pickedTime == null) return;
    final d = DateTime(pickedDate.year, pickedDate.month, pickedDate.day, pickedTime.hour, pickedTime.minute);
    _sendMessage(type: 'time_offer', text: d.toIso8601String());
  }

  void _showActionMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Service Actions", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 20),
            ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFE3F2FD), child: Icon(Icons.image, color: Colors.blue)),
              title: const Text("Attach Image"),
              onTap: () { Navigator.pop(context); _pickAndSendImage(); },
            ),
            if (widget.isTechnician) ...[
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFFF1F8E9), child: Icon(Icons.attach_money, color: Colors.green)),
                title: Text((_booking?['price'] ?? 0) == 0 ? "Send Official Proposal" : "Request Extra Charge"),
                onTap: () { Navigator.pop(context); _showAddProposalDialog(); },
              ),
              ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFFFFF3E0), child: Icon(Icons.calendar_today, color: Colors.orange)),
                title: const Text("Reschedule / Offer Time"),
                onTap: () { Navigator.pop(context); _showUpdateTimeDialog(); },
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFF9F9F9);
    const primaryColor = Color(0xFF0D6BFF);
    const myBubbleColor = Color(0xFFE3F2FD); 
    const otherBubbleColor = Colors.white; 

    final serviceName = _booking?['selectedService']?['name'] ?? "Service";
    final dateStr = _booking?['scheduledDate'] != null 
        ? DateTime.parse(_booking!['scheduledDate']).toLocal().toString().substring(0,16) 
        : "Scheduled";

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(widget.otherUserName, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0.5,
        actions: [
          IconButton(icon: const Icon(Icons.call, color: Color(0xFF0D6BFF)), onPressed: _makePhoneCall),
          if (!widget.isTechnician && _booking != null && _booking!['status'] == 'On Way' && _booking!['destinationLocation'] != null)
            IconButton(
              icon: const Icon(Icons.map, color: Colors.blue),
              onPressed: () {
                 final tech = _booking!['techId'] ?? {};
                 Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTrackingScreen(
                    bookingId: widget.bookingId,
                    technicianName: tech['name'] ?? 'Technician',
                    destinationLocation: _booking!['destinationLocation'],
                    initialTechLocation: tech['currentLocation'],
                    status: _booking!['status'],
                 )));
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
           if (_isLoading && _messages.isEmpty) const LinearProgressIndicator(minHeight: 2, backgroundColor: Colors.transparent, valueColor: AlwaysStoppedAnimation<Color>(primaryColor)),
           if (_booking != null)
           Container(
             margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
             padding: const EdgeInsets.all(12),
             decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)]),
             child: Row(
               children: [
                 Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.phone_android, color: Colors.black54)),
                 const SizedBox(width: 12),
                 Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(serviceName, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), if ((_booking?['price'] ?? 0) > 0) Text(dateStr, style: const TextStyle(color: Colors.grey, fontSize: 12))])),
                 Container(
                   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                   decoration: BoxDecoration(color: (_booking?['price'] ?? 0) > 0 ? primaryColor : Colors.grey[400], borderRadius: BorderRadius.circular(20)),
                   child: Text((_booking?['price'] ?? 0) > 0 ? "Total: Rs. ${_booking?['price']}" : "Discussion Phase", style: const TextStyle(color: Colors.white, fontSize: 12)),
                 )
               ],
             ),
           ),
           Expanded(
             child: _messages.isEmpty && !_isLoading
               ? const Center(child: Text("No messages yet", style: TextStyle(color: Colors.grey)))
               : ListView.builder(
               controller: _scrollController,
               padding: const EdgeInsets.symmetric(horizontal: 16),
               itemCount: _messages.length,
               itemBuilder: (context, index) {
                   final msg = _messages[index];
                   final isMe = msg['senderId'] == widget.currentUserId;
                   Widget content;

                    if (msg['type'] == 'proposal') {
                       final proposedTime = msg['proposedTime'] != null ? DateTime.parse(msg['proposedTime']).toLocal().toString().substring(0, 16) : "TBD";
                       content = Column(
                         crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                         children: [
                           Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.blue[200]!)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(children: [Icon(Icons.work_history, color: Colors.blue), SizedBox(width: 8), Text("Official Proposal", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue))]),
                                  const Divider(),
                                  Text("Item: ${msg['text'] ?? "Repair Service"}", style: const TextStyle(fontWeight: FontWeight.w500)),
                                  const SizedBox(height: 4),
                                  Text("Price: Rs. ${msg['amount'] ?? '0'}", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.green)),
                                  const SizedBox(height: 4),
                                  Text("Time: $proposedTime", style: const TextStyle(fontSize: 13, color: Colors.black87)),
                                ],
                              ),
                           ),
                           if (msg['status'] != 'accepted' && msg['status'] != 'Accepted' && !isMe)
                              ElevatedButton(onPressed: () => _acceptProposal(msg['_id']), child: const Text("Accept & Schedule Now"))
                        ],
                       );
                    } else if (msg['type'] == 'charge_request') {
                      content = Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.receipt_long, size: 40, color: Colors.orange),
                          Text(msg['text'] ?? "", style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text("Requested: Rs.${msg['amount'] ?? '0'}", style: TextStyle(color: Colors.grey[700])),
                          if (msg['status'] != 'accepted' && msg['status'] != 'Accepted' && !isMe)
                             ElevatedButton(onPressed: () => _acceptCharge(msg['_id']), child: const Text("Accept Extra Charge"))
                        ],
                      );
                   } else if (msg['type'] == 'time_offer') {
                      final newTime = DateTime.parse(msg['text']).toLocal().toString().substring(0, 16);
                      content = Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.calendar_month, size: 40, color: Colors.blue),
                          const Text("Proposed New Time", style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(newTime, style: TextStyle(color: Colors.grey[700])),
                          if (msg['status'] != 'accepted' && msg['status'] != 'Accepted' && !isMe)
                             ElevatedButton(onPressed: () => _acceptTimeOffer(msg['_id']), child: const Text("Accept Time"))
                        ],
                      );
                   } else if (msg['type'] == 'image') {
                       final url = msg['imageUrl'] ?? "";
                       content = GestureDetector(
                         onTap: () => _showLightbox(url),
                         child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _buildImageWidget(url, height: 150)),
                       );
                   } else {
                      content = Text(msg['text'] ?? "", style: const TextStyle(color: Colors.black));
                   }

                   String timeLabel = "";
                   if (msg['timestamp'] != null) {
                      final date = DateTime.parse(msg['timestamp']).toLocal();
                      final hour = date.hour > 12 ? date.hour - 12 : date.hour;
                      final ampm = date.hour >= 12 ? "PM" : "AM";
                      timeLabel = "$hour:${date.minute.toString().padLeft(2, '0')} $ampm";
                   }

                   return Align(
                     alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                     child: Column(
                       crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                       children: [
                         Container(
                           margin: const EdgeInsets.only(bottom: 4),
                           padding: const EdgeInsets.all(12),
                           constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                           decoration: BoxDecoration(
                             color: isMe ? myBubbleColor : otherBubbleColor,
                             borderRadius: BorderRadius.only(
                               topLeft: const Radius.circular(12),
                               topRight: const Radius.circular(12),
                               bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
                               bottomRight: isMe ? Radius.zero : const Radius.circular(12),
                             )
                           ),
                           child: content,
                         ),
                         Text(timeLabel, style: TextStyle(color: Colors.grey[400], fontSize: 10)),
                         const SizedBox(height: 12),
                       ],
                     ),
                   );
                },
             ),
           ),
           Container(
             padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
             color: Colors.white,
             child: SafeArea(
               child: Row(
                 children: [
                   IconButton(icon: const Icon(Icons.add_circle_outline, color: primaryColor, size: 28), onPressed: _showActionMenu),
                   Expanded(
                     child: Container(
                       padding: const EdgeInsets.symmetric(horizontal: 16),
                       decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(24)),
                       child: TextField(controller: _messageController, decoration: const InputDecoration(isDense: true, hintText: "Type a message...", border: InputBorder.none)),
                     ),
                   ),
                   const SizedBox(width: 8),
                   IconButton(icon: const Icon(Icons.send, color: primaryColor), onPressed: () => _sendMessage(text: _messageController.text)),
                 ],
               ),
             ),
           )
        ],
      ),
    );
  }
}
