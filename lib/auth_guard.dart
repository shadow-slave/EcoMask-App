import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/auth_screen.dart';

/// Global navigator key — allows redirecting to login from anywhere in the app,
/// even from non-widget code (e.g., API response handlers).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Checks if a valid token exists in SharedPreferences.
/// Returns true if authenticated, false otherwise.
Future<bool> isAuthenticated() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  String? token = prefs.getString('token');
  return token != null && token.isNotEmpty;
}

/// Force-logout: clears all stored credentials and redirects to AuthScreen.
/// Can be called from anywhere since it uses the global navigatorKey.
Future<void> forceLogout() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.clear();

  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (context) => const AuthScreen()),
    (route) => false,
  );
}

/// Call this when an HTTP response comes back.
/// If it's a 401, it auto-logs out and returns true (meaning "stop processing").
/// Otherwise returns false (meaning "carry on as normal").
Future<bool> handleUnauthorized(int statusCode) async {
  if (statusCode == 401) {
    await forceLogout();
    return true; // Signal: "I handled it, stop your flow"
  }
  return false; // Signal: "Not a 401, carry on"
}
