import 'dart:io' show Platform, File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../api_config.dart';
import 'package:image_picker/image_picker.dart';
import '../api_config.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api_config.dart';
import 'package:permission_handler/permission_handler.dart';
import '../api_config.dart';
import 'common_widgets.dart';
import '../api_config.dart';
import 'pending_review_screen.dart';
import '../api_config.dart';
import 'dart:convert';
import '../api_config.dart';
import 'login_signup.dart';
import '../api_config.dart';

enum ProofType { none, optionA, optionB, optionC }

class TechnicianVerificationScreen extends StatefulWidget {
  const TechnicianVerificationScreen({super.key});

  @override
  State<TechnicianVerificationScreen> createState() =>
      _TechnicianVerificationScreenState();
}

class _TechnicianVerificationScreenState
    extends State<TechnicianVerificationScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  XFile? _cnicFront;
  XFile? _cnicBack;
  XFile? _selfieWithDate;
  XFile? _proofShopStorefront;
  XFile? _proofShopBill;
  XFile? _proofBizCardOrLetter;
  XFile? _proofDiploma;
  final List<XFile> _workMedia = [];

  ProofType _selectedProofType = ProofType.none;
  String? _proofError;

  @override
  void initState() {
    super.initState();
    _initializeState();
  }

  Future<void> _initializeState() async {
    await _restoreState();
    await _retrieveLostData();
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    if (_cnicFront != null) await prefs.setString('tv_cnicFront', _cnicFront!.path);
    if (_cnicBack != null) await prefs.setString('tv_cnicBack', _cnicBack!.path);
    if (_selfieWithDate != null) await prefs.setString('tv_selfieWithDate', _selfieWithDate!.path);
    if (_proofShopStorefront != null) await prefs.setString('tv_proofShopStorefront', _proofShopStorefront!.path);
    if (_proofShopBill != null) await prefs.setString('tv_proofShopBill', _proofShopBill!.path);
    if (_proofBizCardOrLetter != null) await prefs.setString('tv_proofBizCardOrLetter', _proofBizCardOrLetter!.path);
    if (_proofDiploma != null) await prefs.setString('tv_proofDiploma', _proofDiploma!.path);
    
    await prefs.setStringList('tv_workMedia', _workMedia.map((e) => e.path).toList());
    await prefs.setInt('tv_selectedProofType', _selectedProofType.index);
  }

  Future<void> _restoreState() async {
    final prefs = await SharedPreferences.getInstance();
    
    setState(() {
      final cnicFrontPath = prefs.getString('tv_cnicFront');
      if (cnicFrontPath != null) _cnicFront = XFile(cnicFrontPath);
      
      final cnicBackPath = prefs.getString('tv_cnicBack');
      if (cnicBackPath != null) _cnicBack = XFile(cnicBackPath);
      
      final selfiePath = prefs.getString('tv_selfieWithDate');
      if (selfiePath != null) _selfieWithDate = XFile(selfiePath);
      
      final shopFrontPath = prefs.getString('tv_proofShopStorefront');
      if (shopFrontPath != null) _proofShopStorefront = XFile(shopFrontPath);
      
      final shopBillPath = prefs.getString('tv_proofShopBill');
      if (shopBillPath != null) _proofShopBill = XFile(shopBillPath);
      
      final bizCardPath = prefs.getString('tv_proofBizCardOrLetter');
      if (bizCardPath != null) _proofBizCardOrLetter = XFile(bizCardPath);
      
      final diplomaPath = prefs.getString('tv_proofDiploma');
      if (diplomaPath != null) _proofDiploma = XFile(diplomaPath);
      
      final workMediaPaths = prefs.getStringList('tv_workMedia') ?? [];
      _workMedia.clear();
      _workMedia.addAll(workMediaPaths.map((p) => XFile(p)));
      
      final proofIndex = prefs.getInt('tv_selectedProofType') ?? 0;
      _selectedProofType = ProofType.values[proofIndex];
    });
  }

  Future<void> _clearState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tv_cnicFront');
    await prefs.remove('tv_cnicBack');
    await prefs.remove('tv_selfieWithDate');
    await prefs.remove('tv_proofShopStorefront');
    await prefs.remove('tv_proofShopBill');
    await prefs.remove('tv_proofBizCardOrLetter');
    await prefs.remove('tv_proofDiploma');
    await prefs.remove('tv_workMedia');
    await prefs.remove('tv_selectedProofType');
    await prefs.remove('pending_image_target');
  }

  Future<void> _retrieveLostData() async {
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return;
    
    final prefs = await SharedPreferences.getInstance();
    final target = prefs.getString('pending_image_target');
    
    if (response.file != null) {
      setState(() {
        if (target == 'cnicFront') _cnicFront = response.file;
        else if (target == 'cnicBack') _cnicBack = response.file;
        else if (target == 'selfie') _selfieWithDate = response.file;
        else if (target == 'proofShopStorefront') _proofShopStorefront = response.file;
        else if (target == 'proofShopBill') _proofShopBill = response.file;
        else if (target == 'proofBizCardOrLetter') _proofBizCardOrLetter = response.file;
        else if (target == 'proofDiploma') _proofDiploma = response.file;
      });
    } else if (response.files != null && target == 'workMedia') {
      _addWorkMedia(response.files!);
    }
  }

  void _showPickOptions(String targetName, Function(XFile) onPicked) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Take Photo'),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('pending_image_target', targetName);
                if (context.mounted) Navigator.of(context).pop();
                _pickImage(ImageSource.camera, onPicked);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from Gallery'),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('pending_image_target', targetName);
                if (context.mounted) Navigator.of(context).pop();
                _pickImage(ImageSource.gallery, onPicked);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source, Function(XFile) onPicked) async {
    if (kIsWeb) {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (image != null) {
        setState(() {
          onPicked(image);
        });
      }
      return;
    }

    Permission permission = (source == ImageSource.camera)
        ? Permission.camera
        : Permission.photos;

    PermissionStatus status = await permission.request();

    if (status.isGranted) {
      await _saveState();
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (image != null) {
        setState(() {
          onPicked(image);
        });
      }
    } else if (status.isPermanentlyDenied) {
      _showErrorSnackBar(
        'Permission denied. Please go to settings to enable it.',
      );
      openAppSettings();
    } else {
      _showErrorSnackBar('Permission denied.');
    }
  }

  Future<void> _takePhoto(String targetName, Function(XFile) onPicked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pending_image_target', targetName);

    if (kIsWeb) {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (photo != null) {
        setState(() {
          onPicked(photo);
        });
      }
      return;
    }

    PermissionStatus status = await Permission.camera.request();
    if (status.isGranted) {
      await _saveState();
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (photo != null) {
        setState(() {
          onPicked(photo);
        });
      }
    } else if (status.isPermanentlyDenied) {
      _showErrorSnackBar(
        'Camera permission is required. Please go to settings.',
      );
      openAppSettings();
    } else {
      _showErrorSnackBar('Camera permission denied.');
    }
  }

  Future<void> _pickMedia(String targetName, Function(List<XFile>) onPicked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pending_image_target', targetName);

    if (kIsWeb) {
        final List<XFile> media = await _picker.pickMultipleMedia(
          imageQuality: 80,
        );
        if (media.isNotEmpty) {
          setState(() {
            onPicked(media);
          });
        }
        return;
    }

    Map<Permission, PermissionStatus> statuses = await [
      Permission.photos,
      Permission.videos,
    ].request();

    if (statuses[Permission.photos]!.isGranted ||
        statuses[Permission.videos]!.isGranted) {
      await _saveState();
      final List<XFile> media = await _picker.pickMultipleMedia(
        imageQuality: 80,
      );
      if (media.isNotEmpty) {
        setState(() {
          onPicked(media);
        });
      }
    } else {
      _showErrorSnackBar('Gallery/Video permission denied.');
    }
  }

  void _addWorkMedia(List<XFile> media) {
    setState(() {
      _workMedia.addAll(media);
      if (_workMedia.length > 5) {
        _workMedia.removeRange(5, _workMedia.length);
        _showErrorSnackBar('You can upload a maximum of 5 media files.');
      }
    });
  }

  Future<void> _submitVerification() async {
    if (_cnicFront == null || _cnicBack == null || _selfieWithDate == null) {
      _showErrorSnackBar('Please upload your CNIC and Selfie.');
      return;
    }
    if (_selectedProofType == ProofType.none) {
      setState(() => _proofError = 'Please select one proof option');
      _showErrorSnackBar('Please select one proof of legitimacy (A, B, or C).');
      return;
    }
    if (_selectedProofType == ProofType.optionA &&
        (_proofShopStorefront == null || _proofShopBill == null)) {
      _showErrorSnackBar(
        'For Option A, please upload both storefront and bill photos.',
      );
      return;
    }
    if (_selectedProofType == ProofType.optionB &&
        _proofBizCardOrLetter == null) {
      _showErrorSnackBar(
        'For Option B, please upload your business card or letter.',
      );
      return;
    }
    if (_selectedProofType == ProofType.optionC &&
        _proofDiploma == null &&
        _workMedia.isEmpty) {
      _showErrorSnackBar(
        'For Option C, please upload a diploma OR work proof media.',
      );
      return;
    }
    if (_workMedia.isEmpty) {
      _showErrorSnackBar(
        'Please upload at least one photo or video of your work.',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) {
        _showErrorSnackBar('Authentication error. Please log in again.');
        setState(() => _isLoading = false);
        return;
      }

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/api/technician/submit-verification'),
      );
      request.headers['Authorization'] = 'Bearer $token';

      request.fields['proofType'] = _selectedProofType.name;

      request.files.add(await _toMultipartFile('cnicFront', _cnicFront!));
      request.files.add(await _toMultipartFile('cnicBack', _cnicBack!));
      request.files.add(
        await _toMultipartFile('selfieWithDate', _selfieWithDate!),
      );

      if (_proofShopStorefront != null)
        request.files.add(
          await _toMultipartFile('proof_shopStorefront', _proofShopStorefront!),
        );
      if (_proofShopBill != null)
        request.files.add(
          await _toMultipartFile('proof_shopBill', _proofShopBill!),
        );
      if (_proofBizCardOrLetter != null)
        request.files.add(
          await _toMultipartFile(
            'proof_bizCardOrLetter',
            _proofBizCardOrLetter!,
          ),
        );
      if (_proofDiploma != null)
        request.files.add(
          await _toMultipartFile('proof_diploma', _proofDiploma!),
        );

      for (var file in _workMedia) {
        request.files.add(await _toMultipartFile('proof_workMedia', file));
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (!mounted) return;
      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await prefs.setString('userStatus', data['userStatus']);
        await _clearState();

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const PendingReviewScreen()),
        );
      } else {
        _showErrorSnackBar('Error: ${data['message']}');
      }
    } catch (e) {
      _showErrorSnackBar('Error: $e');
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<http.MultipartFile> _toMultipartFile(
    String fieldName,
    XFile file,
  ) async {
    final bytes = await file.readAsBytes();

    
    
    String contentType = 'application/octet-stream';
    String? mimeType = file.mimeType;

    
    if (mimeType != null && mimeType.isNotEmpty) {
        contentType = mimeType;
    } else {
        
        String extension = file.name.split('.').last.toLowerCase();
        if (['jpg', 'jpeg'].contains(extension)) {
             contentType = 'image/jpeg';
        } else if (['png'].contains(extension)) {
             contentType = 'image/png';
        } else if (['mp4'].contains(extension)) {
             contentType = 'video/mp4';
        } else if (['mov'].contains(extension)) {
             contentType = 'video/quicktime';
        } else if (['avi'].contains(extension)) {
             contentType = 'video/x-msvideo';
        } else {
             
             contentType = 'image/$extension';
        }
    }
    
    return http.MultipartFile.fromBytes(
      fieldName,
      bytes,
      filename: file.name,
      contentType: MediaType.parse(contentType),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Submit Verification'),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: () {
              
              showDialog(
                context: context,
                builder: (BuildContext context) {
                  return AlertDialog(
                    title: const Text("Logout"),
                    content: const Text("Are you sure you want to logout?"),
                    actions: [
                      TextButton(
                        child: const Text("Cancel"),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                      TextButton(
                        child: const Text("Logout"),
                        onPressed: () {
                          Navigator.of(context).pop();
                          _logout();
                        },
                      ),
                    ],
                  );
                },
              );
            },
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: _buildLoadingIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Verification Required',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'To activate your profile, please submit the following documents.',
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 32),

                  _buildFileUploadBox(
                    title: 'CNIC (Front Side)',
                    file: _cnicFront,
                    onTap: () => _showPickOptions('cnicFront', (file) => _cnicFront = file),
                  ),
                  const SizedBox(height: 16),
                  _buildFileUploadBox(
                    title: 'CNIC (Back Side)',
                    file: _cnicBack,
                    onTap: () => _showPickOptions('cnicBack', (file) => _cnicBack = file),
                  ),
                  const SizedBox(height: 16),
                  _buildFileUploadBox(
                    title: 'Selfie with Today\'s Date',
                    subtitle:
                        'Take a photo holding a paper with today\'s date written on it.',
                    file: _selfieWithDate,
                    onTap: () => _takePhoto('selfie', (file) => _selfieWithDate = file),
                    isSelfie: true,
                  ),
                  const SizedBox(height: 32),

                  const Text(
                    'Proof of Legitimacy',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please select ONE of the following options:',
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                  ),

                  if (_proofError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        _proofError!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                  _buildRadioOption(
                    title: 'Option A: Shop Owner',
                    value: ProofType.optionA,
                  ),
                  if (_selectedProofType == ProofType.optionA)
                    _buildConditionalUploads([
                      _buildFileUploadBox(
                        title: '1. Photo of Shop Storefront',
                        file: _proofShopStorefront,
                        onTap: () => _showPickOptions(
                          'proofShopStorefront',
                          (file) => _proofShopStorefront = file,
                        ),
                      ),
                      _buildFileUploadBox(
                        title: '2. Shop Utility Bill',
                        file: _proofShopBill,
                        onTap: () =>
                            _showPickOptions('proofShopBill', (file) => _proofShopBill = file),
                      ),
                    ]),

                  _buildRadioOption(
                    title: 'Option B: Employee',
                    value: ProofType.optionB,
                  ),
                  if (_selectedProofType == ProofType.optionB)
                    _buildConditionalUploads([
                      _buildFileUploadBox(
                        title: '1. Business Card or Owner Letter',
                        file: _proofBizCardOrLetter,
                        onTap: () => _showPickOptions(
                          'proofBizCardOrLetter',
                          (file) => _proofBizCardOrLetter = file,
                        ),
                      ),
                    ]),

                  _buildRadioOption(
                    title: 'Option C: Freelancer',
                    value: ProofType.optionC,
                  ),
                  if (_selectedProofType == ProofType.optionC)
                    _buildConditionalUploads([
                      _buildFileUploadBox(
                        title: '1. Diploma/Certificate (Optional)',
                        file: _proofDiploma,
                        onTap: () =>
                            _showPickOptions('proofDiploma', (file) => _proofDiploma = file),
                      ),
                    ]),

                  const SizedBox(height: 32),

                  const Text(
                    'Work Proof (Required)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Upload photos or a short video of your past work (Max 5 files).',
                    style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),

                  if (_workMedia.isNotEmpty) _buildWorkMediaList(),

                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: InkWell(
                      onTap: () => _pickMedia('workMedia', (files) => _addWorkMedia(files)),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 60,
                        decoration: BoxDecoration(
                          color: kFieldBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[400]!),
                        ),
                        child: const Center(
                          child: Text('Tap to add Work Photos/Video'),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),

                  ElevatedButton(
                    onPressed: _submitVerification,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text(
                      'Submit for Verification',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildFileUploadBox({
    required String title,
    String? subtitle,
    required XFile? file,
    required VoidCallback onTap,
    bool isSelfie = false,
  }) {
    final bool isFile = file != null;
    final Color color = isFile ? Colors.green : Colors.grey[700]!;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kFieldBackgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isFile ? Colors.green : Colors.grey[400]!,
            width: 2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isFile
                  ? Icons.check_circle_rounded
                  : (isSelfie
                        ? Icons.camera_alt_rounded
                        : Icons.upload_file_rounded),
              color: color,
              size: 30,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isFile ? Colors.green : Colors.black87,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ],
                  if (file != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      file.name,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  RadioListTile<ProofType> _buildRadioOption({
    required String title,
    required ProofType value,
  }) {
    return RadioListTile<ProofType>(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      value: value,
      groupValue: _selectedProofType,
      onChanged: (ProofType? newValue) {
        setState(() {
          _selectedProofType = newValue ?? ProofType.none;
          _proofError = null;
        });
        _saveState();
      },
      activeColor: kPrimaryColor,
    );
  }

  Widget _buildConditionalUploads(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, bottom: 8, top: 10),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(12),
          bottomRight: Radius.circular(12),
        ),
      ),
      child: Column(
        children: children
            .map(
              (child) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: child,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildWorkMediaList() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Wrap(
        spacing: 8.0,
        runSpacing: 8.0,
        children: _workMedia.map((file) {
          final isVideo = [
            'mp4',
            'mov',
            'avi',
          ].contains(file.path.split('.').last.toLowerCase());
          return Chip(
            avatar: Icon(
              isVideo ? Icons.videocam_rounded : Icons.image_rounded,
              size: 16,
            ),
            label: Text(file.name, style: const TextStyle(fontSize: 12)),
            onDeleted: () {
              setState(() {
                _workMedia.remove(file);
              });
            },
            deleteIcon: const Icon(Icons.close, size: 16),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: kPrimaryColor),
          SizedBox(height: 20),
          Text(
            'Uploading documents, please wait...',
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
    await prefs.remove('refreshToken');
    await prefs.remove('userStatus');
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }
}

