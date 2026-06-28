import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';
import '../config.dart';
import '../auth_guard.dart';
import '../main.dart';
import 'result_screen.dart'; 

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  bool _isInitialized = false;
  bool _isTakingPicture = false;
  bool _isPickingImage = false;

  // --- ZOOM VARIABLES ---
  double _minAvailableZoom = 1.0;
  double _maxAvailableZoom = 1.0;
  double _currentScale = 1.0;
  double _baseScale = 1.0;

  // --- FOCUS VARIABLES ---
  Offset? _tapPosition;
  bool _showFocusReticle = false;

  // --- GALLERY PICKER ---
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (cameras.isEmpty) return;

    _controller = CameraController(
      cameras[0], 
      ResolutionPreset.high,
      enableAudio: false, // We only need images for the AI
    );

    try {
      await _controller.initialize();
      
      // Get the zoom limits for this specific phone's hardware
      _maxAvailableZoom = await _controller.getMaxZoomLevel();
      _minAvailableZoom = await _controller.getMinZoomLevel();
      
      if (mounted) setState(() => _isInitialized = true);
    } catch (e) {
      debugPrint("Camera Init Error: $e");
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // --- 1. TOUCH TO FOCUS LOGIC ---
  void _onTapToFocus(TapUpDetails details, BoxConstraints constraints) {
    if (!_controller.value.isInitialized) return;

    // Convert screen pixels to camera coordinates (0.0 to 1.0)
    final offset = Offset(
      details.localPosition.dx / constraints.maxWidth,
      details.localPosition.dy / constraints.maxHeight,
    );

    _controller.setFocusPoint(offset);
    _controller.setExposurePoint(offset);

    // Show the visual focus box
    setState(() {
      _tapPosition = details.localPosition;
      _showFocusReticle = true;
    });

    // Hide the focus box after 2 seconds
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showFocusReticle = false);
    });
  }

  // --- 2. PINCH TO ZOOM LOGIC ---
  void _onScaleStart(ScaleStartDetails details) {
    _baseScale = _currentScale;
  }

  Future<void> _onScaleUpdate(ScaleUpdateDetails details) async {
    if (!_controller.value.isInitialized) return;

    // Calculate new zoom and clamp it within the phone's hardware limits
    _currentScale = (_baseScale * details.scale).clamp(_minAvailableZoom, _maxAvailableZoom);
    await _controller.setZoomLevel(_currentScale);
  }

  // --- 3. SHARED ANALYSIS LOGIC (used by both camera & gallery) ---
  Future<void> _analyzeImage(String imagePath) async {
    if (!mounted) return;

    // Show a loading dialog so the user knows the AI is working
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          elevation: 8,
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.green),
                SizedBox(height: 16),
                Text("EcoMask AI is analyzing...", style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // Send the image to your Flask /analyze endpoint
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${AppConfig.serverUrl}/analyze')
      );

      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.files.add(await http.MultipartFile.fromPath('image', imagePath)); 

      var response = await request.send();
      
      if (await handleUnauthorized(response.statusCode)) {
        if (mounted) Navigator.pop(context);
        return;
      }
      
      var responseData = await response.stream.bytesToString();
      
      if (!mounted) return;
      Navigator.pop(context); // Close the loading dialog

      debugPrint("====== AI API RESPONSE ======");
      debugPrint("STATUS CODE: ${response.statusCode}");
      debugPrint("BODY: $responseData");
      debugPrint("=============================");

      if (response.statusCode == 200) {
        final Map<String, dynamic> results = jsonDecode(responseData);
        
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ResultScreen(analysisResults: results),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Analysis failed (${response.statusCode}). Check console."), 
            backgroundColor: Colors.red
          )
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Ensure dialog closes on error
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Connection error. Check your internet."), backgroundColor: Colors.red)
        );
      }
    }
  }

  // --- 4. TAKE PICTURE & ANALYZE ---
  Future<void> _takePicture() async {
    if (!_controller.value.isInitialized || _isTakingPicture) return;

    setState(() => _isTakingPicture = true);

    try {
      final XFile image = await _controller.takePicture();
      await _analyzeImage(image.path);
    } catch (e) {
      debugPrint("Take Picture Error: $e");
    } finally {
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }

  // --- 5. PICK FROM GALLERY & ANALYZE ---
  Future<void> _pickFromGallery() async {
    if (_isPickingImage) return;

    setState(() => _isPickingImage = true);

    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85, // Slight compression for faster upload
      );

      if (image != null) {
        await _analyzeImage(image.path);
      }
    } catch (e) {
      debugPrint("Gallery Pick Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Could not access gallery. Check permissions."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // --- THE CAMERA PREVIEW WITH GESTURES ---
            LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onTapUp: (details) => _onTapToFocus(details, constraints),
                  child: Center(
                    child: CameraPreview(_controller),
                  ),
                );
              },
            ),

            // --- VISUAL FOCUS RETICLE (The yellow box) ---
            if (_showFocusReticle && _tapPosition != null)
              Positioned(
                left: _tapPosition!.dx - 30, // Center the 60x60 box
                top: _tapPosition!.dy - 30,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 1.2, end: 1.0),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  builder: (context, scale, child) {
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.amber, width: 2),
                        ),
                      ),
                    );
                  },
                ),
              ),

            // --- TOP CONTROLS (Back Button) ---
            Positioned(
              top: 16,
              left: 16,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),

            // --- BOTTOM CONTROLS (Gallery + Shutter) ---
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // --- GALLERY BUTTON (Left side) ---
                  GestureDetector(
                    onTap: _isPickingImage ? null : _pickFromGallery,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white54, width: 2),
                        color: Colors.white.withOpacity(0.15),
                      ),
                      child: _isPickingImage
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.photo_library_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                    ),
                  ),

                  // --- SHUTTER BUTTON (Center) ---
                  GestureDetector(
                    onTap: _takePicture,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        color: _isTakingPicture ? Colors.white54 : Colors.transparent,
                      ),
                      child: Center(
                        child: Container(
                          width: 65,
                          height: 65,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          child: _isTakingPicture 
                            ? const CircularProgressIndicator(color: Colors.green)
                            : null,
                        ),
                      ),
                    ),
                  ),

                  // --- SPACER (Right side — keeps shutter centered) ---
                  const SizedBox(width: 52, height: 52),
                ],
              ),
            ),
            
            // --- HELPER TEXT ---
            Positioned(
              bottom: 140,
              left: 0,
              right: 0,
              child: const Center(
                child: Text(
                  "Tap to focus • Pinch to zoom • Gallery ↙",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}