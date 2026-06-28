import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geocoding/geocoding.dart';
import '../config.dart';
import '../auth_guard.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Future<List<dynamic>> _getHistory() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');

    final response = await http.get(
      Uri.parse("${AppConfig.serverUrl}/heatmap-data"),
      headers: {
        "Authorization": "Bearer $token"
      }
    ).timeout(const Duration(seconds: 15));
    
    if (await handleUnauthorized(response.statusCode)) {
      throw Exception("Unauthorized"); 
    }
    
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Failed to load records");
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

  // Helper to convert Coords to Address
  Future<String> _getAddress(double lat, double lng) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        // Formatting the address: "Street, Locality, City"
        return "${place.street}, ${place.locality}, ${place.subAdministrativeArea}";
      }
    } catch (e) {
      return "Address not available";
    }
    return "Unknown location";
  }

  Future<void> _deleteReport(String reportId) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');

    try {
      final response = await http.delete(
        Uri.parse("${AppConfig.serverUrl}/delete-report/$reportId"),
        headers: {"Authorization": "Bearer $token"},
      );

      if (await handleUnauthorized(response.statusCode)) return;

      if (response.statusCode == 200) {
        if (!mounted) return;
        Navigator.pop(context); // Close the bottom sheet
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Report deleted successfully.")));
        setState(() {}); // Refresh the history list
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Could not delete report."),
          backgroundColor: Colors.red,
        ));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Connection error.")));
    }
  }

  void _confirmDelete(String reportId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Report?"),
        content: const Text("Are you sure you want to permanently delete this report? This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text("Cancel", style: TextStyle(color: Colors.grey))
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(context); // Close dialog
              _deleteReport(reportId); // Trigger deletion
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }
  void _openFullScreenImage(BuildContext context, {String? imageUrl, String? base64Str, required String heroTag}) {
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
              child: Hero(
                tag: heroTag,
                child: imageUrl != null && imageUrl.isNotEmpty
                    ? Image.network(imageUrl)
                    : Image.memory(base64Decode(base64Str!)),
              ),
            ),
          ),
        ),
      ),
    );
  }
  // Interactive Details Modal (Fixed Overflow & Added Cloudinary Images)
  void _showReportDetails(BuildContext context, Map<String, dynamic> report, String displayDate) {
    final List items = report['items'] ?? [];
    final List coords = report['location']?['coordinates'] ?? [0.0, 0.0];
    
    // Check for both the new Cloudinary URL format and the old Base64 format
    final String? imageUrl = report['image_url']; 
    final String? oldBase64Image = report['image']; 

    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7, 
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            // USING A SINGLE LISTVIEW FIXES THE OVERFLOW BUG
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(24.0),
              children: [
                // Drag Handle
                Center(
                  child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                ),
                const SizedBox(height: 20),
                
                // Header
// Header (UPDATED WITH DELETE BUTTON)
                Row(
                  children: [
                    Expanded(
                      child: Text("Report Details", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    Chip(
                      label: Text(displayDate),
                      backgroundColor: theme.colorScheme.primaryContainer,
                      labelStyle: TextStyle(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    // THE NEW TRASH BUTTON
                    if (report['_id'] != null) // Only show if we have an ID
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _confirmDelete(report['_id']),
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // --- SMART IMAGE DISPLAY ---
                if (imageUrl != null && imageUrl.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () => _openFullScreenImage(context, imageUrl: imageUrl, heroTag: 'img_${report['_id']}'),
                    child: Hero(
                      tag: 'img_${report['_id']}',
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              imageUrl,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Container(height: 200, color: Colors.grey[200], child: const Center(child: CircularProgressIndicator()));
                              },
                              errorBuilder: (context, error, stackTrace) => Container(
                                height: 200, color: Colors.grey[200], child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
                              ),
                            ),
                          ),
                          // The Zoom Icon Overlay
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.zoom_out_map, color: Colors.white, size: 20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                ] else if (oldBase64Image != null && oldBase64Image.isNotEmpty) ...[
                  // Old Base64 fallback with zoom support
                  GestureDetector(
                    onTap: () => _openFullScreenImage(context, base64Str: oldBase64Image, heroTag: 'img_b64_${report['_id']}'),
                    child: Hero(
                      tag: 'img_b64_${report['_id']}',
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.memory(
                              base64Decode(oldBase64Image),
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.zoom_out_map, color: Colors.white, size: 20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                // --- THE ADDRESS BOX ---
                Container(
                  padding: const EdgeInsets.all(16),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2))
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.location_on, size: 18, color: Colors.green),
                          SizedBox(width: 8),
                          Text("Incident Location", style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FutureBuilder<String>(
                        future: _getAddress(coords[1], coords[0]),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Text("Finding address...", style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey));
                          }
                          return Text(
                            snapshot.data ?? "Location found",
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                          );
                        },
                      ),
                      const Divider(height: 20),
                      Text("GPS: ${coords[1].toStringAsFixed(4)}, ${coords[0].toStringAsFixed(4)}", 
                        style: const TextStyle(color: Colors.grey, fontSize: 12)
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                const Text("Items Reported", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),

                // Map the items directly into the ListView children
                ...items.map((item) {
                  return Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.secondaryContainer,
                          child: Icon(_getIconForClass(item['class'] ?? ""), color: theme.colorScheme.onSecondaryContainer),
                        ),
                        title: Text(item['class'] ?? "Unknown", style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: Text("AI Conf: ${((item['confidence'] ?? 0) * 100).toInt()}%", style: const TextStyle(color: Colors.grey)),
                      ),
                      const Divider(),
                    ],
                  );
                }),
                
                const SizedBox(height: 20), // Bottom padding
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Complaint History")),
      body: FutureBuilder<List<dynamic>>(
        future: _getHistory(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } 
          
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off, size: 60, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text("Could not load your history.", style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => setState(() {}), 
                    icon: const Icon(Icons.refresh), 
                    label: const Text("Retry")
                  ),
                ],
              ),
            );
          } 
          
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("No reports submitted yet.", style: TextStyle(fontSize: 18, color: Colors.grey)),
                ],
              ),
            );
          }

          final reports = snapshot.data!.reversed.toList();

          return RefreshIndicator(
            onRefresh: () async => setState(() {}),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                
                String rawDate = report['timestamp']?.toString() ?? "";
                String displayDate = rawDate.length >= 10 ? rawDate.substring(0, 10) : "Unknown";

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showReportDetails(context, report, displayDate),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.location_on, color: Theme.of(context).colorScheme.primary),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${report['total_items_reported']} Items Detected", 
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                                ),
                                const SizedBox(height: 4),
                                Text("Date: $displayDate", style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                              ],
                            ),
                          ),
                          const Icon(Icons.touch_app, color: Colors.grey, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}