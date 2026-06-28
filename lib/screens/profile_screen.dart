import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config.dart';
import '../auth_guard.dart';
import 'auth_screen.dart'; // To route back to login after logout

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _userName = "Eco Citizen";
  String _userRole = "user";
  int _totalReports = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');
    
    setState(() {
      _userName = prefs.getString('name') ?? "Eco Citizen";
      _userRole = prefs.getString('role') ?? "user";
    });

    // Fetch the history to get the total report count
    try {
      final response = await http.get(
        Uri.parse("${AppConfig.serverUrl}/heatmap-data"),
        headers: {"Authorization": "Bearer $token"}
      ).timeout(const Duration(seconds: 10));

      if (await handleUnauthorized(response.statusCode)) return;

      if (response.statusCode == 200) {
        final List reports = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _totalReports = reports.length;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    // 1. Clear the secure tokens
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!mounted) return;

    // 2. Route back to the Auth Screen and destroy the back-history
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String initial = _userName.isNotEmpty ? _userName[0].toUpperCase() : "E";

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text("My Profile", style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            tooltip: "Logout",
            onPressed: _logout,
          )
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // --- 1. USER IDENTITY HEADER ---
              CircleAvatar(
                radius: 50,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  initial, 
                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: theme.colorScheme.onPrimaryContainer)
                ),
              ),
              const SizedBox(height: 16),
              Text(_userName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              
              // Role Badge (Highlights if they are an Admin)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _userRole == 'admin' ? Colors.deepPurple.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _userRole == 'admin' ? Colors.deepPurple : Colors.green),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _userRole == 'admin' ? Icons.admin_panel_settings : Icons.verified_user, 
                      size: 16, 
                      color: _userRole == 'admin' ? Colors.deepPurple : Colors.green
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _userRole.toUpperCase(), 
                      style: TextStyle(
                        fontWeight: FontWeight.bold, 
                        color: _userRole == 'admin' ? Colors.deepPurple : Colors.green
                      )
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),

              // --- 2. IMPACT STATS ---
              Align(
                alignment: Alignment.centerLeft,
                child: Text("My Impact", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),
              
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      context, 
                      "Total Reports", 
                      _isLoading ? "..." : _totalReports.toString(), 
                      Icons.assignment_turned_in, 
                      Colors.blue
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard(
                      context, 
                      "Eco Points", 
                      _isLoading ? "..." : (_totalReports * 10).toString(), 
                      Icons.emoji_events, 
                      Colors.amber
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // --- 3. ACCOUNT SETTINGS MENU ---
              Align(
                alignment: Alignment.centerLeft,
                child: Text("Settings", style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              
              _buildSettingsTile(context, Icons.person_outline, "Edit Profile", "Update your personal details"),
              _buildSettingsTile(context, Icons.notifications_outlined, "Notifications", "Manage alert preferences"),
              _buildSettingsTile(context, Icons.privacy_tip_outlined, "Privacy Policy", "How we handle your data"),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 12),
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 4),
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[700])),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTile(BuildContext context, IconData icon, String title, String subtitle) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.grey[100], shape: BoxShape.circle),
        child: Icon(icon, color: Colors.black87),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Setting coming soon.")));
      },
    );
  }
}