import 'package:flutter/material.dart';
import 'camera_screen.dart';
import 'heatmap_screen.dart';
import 'guide_screen.dart';


class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _showFeaturesModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
              const Text("App Capabilities", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildFeatureListItem(Icons.auto_awesome, "AI Waste Detection", "Uses Mask R-CNN to identify and segment waste."),
              _buildFeatureListItem(Icons.location_on, "Geotagged Reporting", "Automatically logs coordinates for municipal dashboards."),
              _buildFeatureListItem(Icons.recycling, "Disposal Guidelines", "Provides instant, color-coded segregation instructions."),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text("Close")),
              )
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeatureListItem(IconData icon, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.green, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text(desc, style: TextStyle(color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, String title, IconData icon, Color color, {bool isComingSoon = false, Widget? destination}) {
    return Card(
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () {
          if (isComingSoon) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Feature slated for future release.")));
          } else if (destination != null) {
            Navigator.push(context, MaterialPageRoute(builder: (context) => destination));
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 28),
              ),
              const Spacer(),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              if (isComingSoon) ...[
                const SizedBox(height: 4),
                Text("Coming Soon", style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w600)),
              ]
            ],
          ),
        ),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.eco, color: Colors.green),
            SizedBox(width: 8),
            Text("EcoMask", style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: "View Features",
            onPressed: () => _showFeaturesModal(context),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- 1. MODERN HERO BANNER ---
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [theme.colorScheme.primary, theme.colorScheme.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 10))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                      child: const Text("AI VISION ACTIVE", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
                    ),
                    const SizedBox(height: 20),
                    const Text("Smart Waste\nSegregation", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white, height: 1.2)),
                    const SizedBox(height: 12),
                    const Text("Empowering communities with automated detection and municipal reporting.", style: TextStyle(fontSize: 15, color: Colors.white70)),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),

              // --- 2. DASHBOARD GRID ---
              Text("Dashboard", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.1,
                children: [
                  // Moved the Camera trigger to the primary card spot
                  _buildActionCard(context, "AI Scanner", Icons.document_scanner, Colors.green, destination: const CameraScreen()),
                  
                  _buildActionCard(context, "Segregation\nGuide", Icons.menu_book, Colors.blue, destination: const GuideScreen()),
                  _buildActionCard(context, "Community\nMap", Icons.map, Colors.orange, destination: const HeatmapScreen()),
                  _buildActionCard(context, "Impact\nStats", Icons.bar_chart, Colors.purple, isComingSoon: true),
                  _buildActionCard(context, "Rewards\nProgram", Icons.emoji_events, Colors.amber, isComingSoon: true),
                  
                  // Added a 6th card to keep the grid perfectly symmetrical
                  _buildActionCard(context, "Help &\nSupport", Icons.help_outline, Colors.teal, isComingSoon: true),
                ],
              ),
              
              const SizedBox(height: 32), // Bottom padding for smooth scrolling
            ],
          ),
        ),
      ),
    );
  }
}