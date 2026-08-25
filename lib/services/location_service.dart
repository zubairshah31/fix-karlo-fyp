import 'dart:async';
import '../api_config.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:geolocator/geolocator.dart';
import '../api_config.dart';

class LocationSharingManager {
  static final LocationSharingManager _instance = LocationSharingManager._internal();
  factory LocationSharingManager() => _instance;
  LocationSharingManager._internal();

  IO.Socket? _socket;
  StreamSubscription<Position>? _positionStream;
  bool _isSharing = false;
  String? _currentBookingId;
  String? _currentTechId;

  bool get isSharing => _isSharing;
  String? get currentBookingId => _currentBookingId;

  void initSocket(String serverUrl) {
    if (_socket != null) return;
    _socket = IO.io(serverUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
    });
    _socket!.connect();
  }

  Future<void> startSharing(String bookingId, String techId) async {
    if (_isSharing) {
      if (_currentBookingId == bookingId) return;
      
      stopSharing();
    }

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    _isSharing = true;
    _currentBookingId = bookingId;
    _currentTechId = techId;

    if (_socket == null) initSocket('${ApiConfig.baseUrl}');
    if (!_socket!.connected) _socket!.connect();

    
    _socket!.emit('register', techId);
    _socket!.emit('join_room', bookingId);

    
    try {
      Position initialPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _sendLocation(initialPosition);
    } catch (e) {
      print("Could not get initial position: $e");
    }

    
    
    
    _positionStream = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        forceLocationManager: true,
        intervalDuration: const Duration(seconds: 5), 
        
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationText: "Sharing your live location for repair",
          notificationTitle: "Fix Karlo Service Active",
          enableWakeLock: true,
        ),
      ),
    ).listen((Position position) {
      _sendLocation(position);
    });
  }

  void _sendLocation(Position position) {
    if (_socket != null && _socket!.connected && _currentBookingId != null) {
      _socket!.emit('send_location', {
        'bookingId': _currentBookingId,
        'techId': _currentTechId,
        'lat': position.latitude,
        'lng': position.longitude,
      });
    }
  }

  void stopSharing() {
    _positionStream?.cancel();
    _positionStream = null;
    _isSharing = false;
    _currentBookingId = null;
    _currentTechId = null;
  }
}

