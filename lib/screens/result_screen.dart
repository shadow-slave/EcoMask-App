import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart'; 
import '../config.dart';
import 'package:shared_preferences/shared_preferences.dart';


class ResultScreen extends StatefulWidget {
  final dynamic analysisResults;

  const ResultScreen({super.key, required this.analysisResults});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _isReporting = false;

  Future<Position?> _getLiveLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackBar("Please turn on your phone's GPS/Location services.");
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showSnackBar("Location permissions are required to report waste.");
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showSnackBar("Location permissions are permanently denied in settings.");
      return null;
    }

    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)));
  }

  Future<void> _submitReport() async {
    setState(() => _isReporting = true);
    
    try {
      Position? position = await _getLiveLocation();
      if (position == null) {
        setState(() => _isReporting = false);
        return; 
      }

      // GET THE SAVED TOKEN
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');

      String reportURL = "${AppConfig.serverUrl}/submit-report";
      var response = await http.post(
        Uri.parse(reportURL),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token" // <--- SENDING THE TOKEN
        },
        body: jsonEncode({
          "items": widget.analysisResults['items'],
          "lat": position.latitude,    
          "lng": position.longitude,   
          "image": widget.analysisResults['image_with_masks'],
        }),
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        _showSuccessDialog();
      } else {
        _showSnackBar("We couldn't send the report right now. Please try again.");
      }
    } catch (e) {
      _showSnackBar("Connection failed. Please check your internet.");
    } finally {
      if (mounted) setState(() => _isReporting = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 50),
        title: const Text("Report Sent"),
        content: const Text("Thank you! Your report has been successfully sent to the municipality."),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context); 
              Navigator.pop(context); 
            },
            child: const Text("Done"),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openFullScreenImage(String base64Str) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
          body: Center(
            child: InteractiveViewer( 
              panEnabled: true,
              minScale: 1.0,
              maxScale: 4.0,
              child: Image.memory(base64Decode(base64Str)),
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _getDisposalGuideData(String className) {
    switch (className.toLowerCase()) {
      case 'plastic':
        return {"bin": "BLUE BIN (Dry Waste)", "color": Colors.blue, "tips": "Rinse out any liquid and crush the bottle to save space before throwing it away."};
      case 'metal':
        return {"bin": "BLUE BIN (Dry Waste)", "color": Colors.blue, "tips": "Rinse cans. Sharp edges should be pushed inside to protect waste workers."};
      case 'glass':
        return {"bin": "BLUE BIN (Dry Waste)", "color": Colors.blue, "tips": "Wrap in paper if broken. Handle with care."};
      case 'paper':
        return {"bin": "BLUE BIN (Dry Waste)", "color": Colors.blue, "tips": "Keep dry. Soiled or food-stained paper goes to Wet Waste."};
      case 'bio/unclassified':
        return {"bin": "GREEN BIN (Wet Waste)", "color": Colors.green, "tips": "Compostable. Do not tie in plastic garbage bags; use compostable liners."};
      default:
        return {"bin": "GENERAL WASTE", "color": Colors.grey, "tips": "Check local guidelines for proper disposal."};
    }
  }

  IconData _getIconForClass(String className) {
    switch (className.toLowerCase()) {
      case 'plastic': return Icons.local_drink;
      case 'metal': return Icons.settings_input_component;
      case 'paper': return Icons.description;
      case 'glass': return Icons.wine_bar;
      default: return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List items = widget.analysisResults['items'] ?? [];
    final String? base64Image = widget.analysisResults['image_with_masks'];
    final theme = Theme.of(context);
    
    final Set<String> uniqueClassNames = items.map((e) => e['class'] as String).toSet();
    final Map<String, int> objectCounts = {};
    for (var item in items) {
      final String name = item['class'] as String;
      objectCounts[name] = (objectCounts[name] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Analysis Results")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (base64Image != null)
              GestureDetector(
                onTap: () => _openFullScreenImage(base64Image),
                child: Hero(
                  tag: 'result_image',
                  child: Container(
                    height: 250,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 5))],
                      image: DecorationImage(
                        image: MemoryImage(base64Decode(base64Image)),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.zoom_out_map, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ),
              ),
            
            const SizedBox(height: 24),
            Text("Detected Object Summary", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: objectCounts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final String className = objectCounts.keys.elementAt(index);
                final int count = objectCounts[className]!;
                return Card(
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(_getIconForClass(className), color: theme.colorScheme.onPrimaryContainer),
                    ),
                    title: Text(className, style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Chip(label: Text("Qty: $count"), backgroundColor: theme.colorScheme.surface),
                  ),
                );
              },
            ),

            const SizedBox(height: 24),
            
            if (uniqueClassNames.isNotEmpty) ...[
              Text("How to Dispose", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...uniqueClassNames.map((className) {
                final guide = _getDisposalGuideData(className);
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: guide['color'].withValues(alpha: 0.5), width: 1),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.delete, color: guide['color']),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "$className ➔ ${guide['bin']}",
                                style: TextStyle(fontWeight: FontWeight.bold, color: guide['color'], fontSize: 16),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(guide['tips'], style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ],
            const SizedBox(height: 30),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _isReporting || items.isEmpty ? null : _submitReport,
            icon: _isReporting 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send),
            label: Text(_isReporting ? "SUBMITTING..." : "SUBMIT REPORT", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }
}