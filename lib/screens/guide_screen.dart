import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config.dart';

class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  List<dynamic> _guideData = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchGuide();
  }

  Future<void> _fetchGuide() async {
    try {
      final response = await http.get(Uri.parse("${AppConfig.serverUrl}/segregation-guide")).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _guideData = jsonDecode(response.body);
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _showError("Could not sync with municipal guidelines.");
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("BBMP Segregation Rules", style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _guideData.isEmpty 
          ? Center(
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() => _isLoading = true);
                  _fetchGuide();
                }, 
                icon: const Icon(Icons.refresh), 
                label: const Text("Retry Connection")
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchGuide,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _guideData.length,
                itemBuilder: (context, index) {
                  final category = _guideData[index];
                  // Convert hex string from API to Flutter Color
                  final Color binColor = Color(int.parse(category['hex_code']));

                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: binColor.withValues(alpha: 0.3), width: 2),
                    ),
                    child: ExpansionTile(
                      leading: Icon(Icons.delete_outline, color: binColor, size: 32),
                      title: Text(
                        "${category['category']} (${category['bin_color']} Bin)", 
                        style: TextStyle(fontWeight: FontWeight.bold, color: binColor, fontSize: 18)
                      ),
                      subtitle: Text(category['description'], style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                      childrenPadding: const EdgeInsets.all(16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        const Text("What goes inside:", style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: (category['items'] as List).map((item) {
                            return Chip(
                              label: Text(item, style: const TextStyle(fontSize: 12)),
                              backgroundColor: binColor.withValues(alpha: 0.1),
                              side: BorderSide.none,
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                            border: const Border(left: BorderSide(color: Colors.amber, width: 4)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline, size: 20, color: Colors.amber),
                              const SizedBox(width: 8),
                              Expanded(child: Text(category['handling'], style: TextStyle(fontSize: 13, color: Colors.grey[800]))),
                            ],
                          ),
                        )
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}