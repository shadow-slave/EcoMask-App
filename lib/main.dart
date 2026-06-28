import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'auth_guard.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/guide_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/auth_screen.dart'; 

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    cameras = await availableCameras();
  } catch (e) {
    debugPrint("Camera Error: $e");
  }
  runApp(const EcoMaskApp());
}

class EcoMaskApp extends StatelessWidget {
  const EcoMaskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey, // Global key for auth redirects from anywhere
      debugShowCheckedModeBanner: false,
      title: 'EcoMask',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32), // Modern Forest Green
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

class MainHolder extends StatefulWidget {
  const MainHolder({super.key});

  @override
  State<MainHolder> createState() => _MainHolderState();
}
class _MainHolderState extends State<MainHolder> {
  int _currentIndex = 0;
  
  final List<Widget> _tabs = [
    const HomeScreen(),
    const HistoryScreen(),
    const GuideScreen(), 
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  /// If no token exists, redirect to login immediately
  Future<void> _checkAuth() async {
    bool loggedIn = await isAuthenticated();
    if (!loggedIn && mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const AuthScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true, 
      
      body: _tabs[_currentIndex],

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const CameraScreen()),
          );
        },
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        elevation: 6, // Slightly lowered shadow for a cleaner look
        shape: const CircleBorder(),
        child: const Icon(Icons.document_scanner, size: 28),
      ),

      // Docks it dead center, sinking it into the notch
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 12.0,
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        shadowColor: Colors.black, 
        color: theme.colorScheme.surface,
        
        // --- THE FIX ---
        padding: EdgeInsets.zero, // Nuke the hidden Material 3 default padding
        height: 75, // Give it just enough room for the icons and text
        
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavBarItem(Icons.home_outlined, Icons.home, "Home", 0),
            _buildNavBarItem(Icons.history_outlined, Icons.history, "History", 1),
            
            // The wave gap
            const SizedBox(width: 60), 
            
            _buildNavBarItem(Icons.menu_book_outlined, Icons.menu_book, "Guide", 2),
            _buildNavBarItem(Icons.person_outline, Icons.person, "Profile", 3),
          ],
        ),
      ),
    );
  }

  // --- UPDATED NAVIGATION ITEM ---
  // Switched from MaterialButton to GestureDetector for precise sizing
  Widget _buildNavBarItem(IconData icon, IconData activeIcon, String label, int index) {
    final isSelected = _currentIndex == index;
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque, // Ensures the whole block is clickable
      child: SizedBox(
        width: 65, // Fixed width prevents layout shifting
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? theme.colorScheme.primary : Colors.grey,
              size: 26,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                 color: isSelected ? theme.colorScheme.primary : Colors.grey,
                 fontSize: 11,
                 fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            )
          ],
        ),
      ),
    );
  }
}