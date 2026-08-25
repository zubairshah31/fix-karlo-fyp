import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:flutter_map/flutter_map.dart';
import '../api_config.dart';
import 'package:latlong2/latlong.dart';
import '../api_config.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String bookingId;
  final String technicianName;
  final Map<String, dynamic> destinationLocation; 
  final Map<String, dynamic>? initialTechLocation; 
  final String? status;

  const LiveTrackingScreen({
    super.key,
    required this.bookingId,
    required this.technicianName,
    required this.destinationLocation,
    this.initialTechLocation,
    this.status,
  });

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  LatLng? _techPos;
  final MapController _mapController = MapController();
  IO.Socket? _socket;
  String _statusMsg = "Technician is on the way";
  Color _statusColor = Colors.blue;

  @override
  void initState() {
    super.initState();
    if (widget.initialTechLocation != null && 
        widget.initialTechLocation!['lat'] != null) {
      _techPos = LatLng(
        widget.initialTechLocation!['lat'], 
        widget.initialTechLocation!['lng']
      );
    }
    _initSocket();
  }

  void _initSocket() async {
    _socket = IO.io('${ApiConfig.baseUrl}', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
      'forceNew': true,
    });

    _socket!.onConnect((_) {
      print('Connected to Socket.io for tracking');
      _socket!.emit('join_room', widget.bookingId);
    });

    _socket!.on('location_update', (data) {
      if (mounted) {
        final newPos = LatLng(data['lat'], data['lng']);
        final destPos = LatLng(
          widget.destinationLocation['lat'] ?? 0.0, 
          widget.destinationLocation['lng'] ?? 0.0
        );

        final dc = const Distance();
        final distance = dc.as(LengthUnit.Meter, newPos, destPos);

        setState(() {
          _techPos = newPos;
          if (distance < 50) {
            _statusMsg = "Technician is here!";
            _statusColor = Colors.green;
          } else if (distance < 500) {
            _statusMsg = "Technician is around the corner";
            _statusColor = Colors.orange;
          } else {
            _statusMsg = "Technician is on the way";
            _statusColor = Colors.blue;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    if (_socket != null) {
      _socket!.off('location_update');
      _socket!.disconnect();
      _socket!.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destPos = LatLng(
      widget.destinationLocation['lat'] ?? 0.0, 
      widget.destinationLocation['lng'] ?? 0.0
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('Tracking ${widget.technicianName}'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _techPos ?? destPos,
              initialZoom: 15.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'com.fix_karlo.app',
                retinaMode: RetinaMode.isHighDensity(context),
              ),
              MarkerLayer(
                markers: [
                  
                  Marker(
                    point: destPos,
                    width: 50,
                    height: 50,
                    child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                  ),
                   
                  if (_techPos != null && widget.status == 'On Way')
                    Marker(
                      point: _techPos!,
                      width: 50,
                      height: 50,
                      child: const Icon(Icons.motorcycle, color: Colors.blue, size: 40),
                    ),
                ],
              ),
            ],
          ),
           if (widget.status == 'On Way')
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
              ),
              child: Row(
                children: [
                   Icon(Icons.info_outline, color: _statusColor),
                   const SizedBox(width: 12),
                   Text(_statusMsg, style: TextStyle(color: _statusColor, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_techPos != null) {
            _mapController.move(_techPos!, 15.0);
          } else {
            _mapController.move(destPos, 15.0);
          }
        },
        child: const Icon(Icons.my_location),
      ),
    );
  }
}

