import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart'; // <--- NEW IMPORT FOR GPS
import '../config.dart';

class HeatmapScreen extends StatefulWidget {
  const HeatmapScreen({super.key});

  @override
  State<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends State<HeatmapScreen> {
  final String historyURL = "${AppConfig.serverUrl}/heatmap-data";
  List<dynamic> _reports = [];
  bool _isLoading = true;

  final MapController _mapController = MapController();
  // Default fallback center if GPS is off
  final LatLng _initialCenter = const LatLng(13.0305, 77.5649); 

  @override
  void initState() {
    super.initState();
    _fetchMapData();
  }

  Future<void> _fetchMapData() async {
    setState(() => _isLoading = true);
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');

      final response = await http.get(
        Uri.parse(historyURL),
        headers: {"Authorization": "Bearer $token"}
      ).timeout(const Duration(seconds: 15));
      
      if (response.statusCode == 200) {
        if (!mounted) return;
        setState(() {
          _reports = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        _showError("Failed to load map data.");
      }
    } catch (e) {
      _showError("Connection error.");
    }
  }

  // --- NEW: FLY TO LIVE USER LOCATION ---
  Future<void> _centerOnUserLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showError("Please enable your phone's GPS.");
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showError("Location permissions denied.");
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showError("Location permissions are permanently denied.");
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Locating you...")));

    Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high)
    );

    // Move the map to the user's real GPS location
    _mapController.move(LatLng(position.latitude, position.longitude), 16.0);
  }

  void _showError(String msg) {
    if (!mounted) return;
    setState(() => _isLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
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

  // --- UPDATED: GROUPED MAP MARKER MODAL ---
  void _showMarkerDetails(BuildContext context, Map<String, dynamic> report) {
    final List items = report['items'] ?? [];
    final String rawDate = report['timestamp']?.toString() ?? "";
    final String displayDate = rawDate.length >= 10 ? rawDate.substring(0, 10) : "Unknown";
    final theme = Theme.of(context);

    // Group the items by class to prevent repetition
    final Map<String, int> objectCounts = {};
    for (var item in items) {
      final String name = item['class'] as String? ?? "Unknown";
      objectCounts[name] = (objectCounts[name] ?? 0) + 1;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Reported Trash", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  Chip(label: Text(displayDate), backgroundColor: theme.colorScheme.primaryContainer),
                ],
              ),
              const SizedBox(height: 16),
              const Text("Items Found:", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              
              // Dynamic list of GROUPED items
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: objectCounts.length,
                  itemBuilder: (context, index) {
                    final String className = objectCounts.keys.elementAt(index);
                    final int count = objectCounts[className]!;
                    
                    return Card(
                      elevation: 0,
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.secondaryContainer,
                          child: Icon(_getIconForClass(className), color: theme.colorScheme.onSecondaryContainer),
                        ),
                        title: Text(className, style: const TextStyle(fontWeight: FontWeight.w600)),
                        trailing: Chip(
                          label: Text("Qty: $count", style: const TextStyle(fontWeight: FontWeight.bold)), 
                          backgroundColor: theme.colorScheme.surface
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Convert MongoDB data into Map Markers
    List<Marker> mapMarkers = _reports.where((report) {
      return report['location'] != null && report['location']['coordinates'] != null;
    }).map((report) {
      List coords = report['location']['coordinates'];
      double lng = coords[0];
      double lat = coords[1];
      int itemCount = report['total_items_reported'] ?? 1;

      return Marker(
        point: LatLng(lat, lng),
        width: 80,
        height: 80,
        child: GestureDetector(
          onTap: () => _showMarkerDetails(context, report),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                ),
                child: Text(
                  itemCount.toString(), // Shows total items at this location
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              const Icon(Icons.location_on, color: Colors.redAccent, size: 30),
            ],
          ),
        ),
      );
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Community Heatmap"),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: "Recenter Map",
            onPressed: _centerOnUserLocation, // <--- HOOKED UP THE NEW FUNCTION
          )
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 15.0,
              maxZoom: 18.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.ecomask',
              ),
              MarkerLayer(markers: mapMarkers),
            ],
          ),
          
          if (_isLoading)
            Container(
              color: Colors.black45,
              child: const Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _fetchMapData,
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.sync),
        label: const Text("Live Sync"),
      ),
    );
  }
}