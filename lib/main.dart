// lib/main.dart

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'screens/chat_screen.dart';
import 'screens/dashboard_screen.dart';
import 'models/viz_data.dart';

// --- NEW IMPORTS ---
import 'dart:convert';
import 'package:http/http.dart' as http;
// --- END NEW IMPORTS ---

void main() {
  runApp(const ArgoApp());
}

class ArgoApp extends StatelessWidget {
  const ArgoApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: MainNavigator());
  }
}

// ... ArgoApp class is unchanged ...

class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});
  
  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator> {
  int _selectedIndex = 0;
  VizData _vizData = const VizData.empty();
  
  // --- This is the function that's being updated ---
  
  // Store the server URL
  // !! IMPORTANT !!
  // Use http://10.0.2.2:8000/ for Android Emulator
  // Use http://127.0.0.1:8000/ for iOS Simulator or Web
  // Use http://YOUR_PC_IP:8000/ for a physical device (e.g., http://192.168.1.5:8000/)
  final String _backendUrl = "http://192.168.111.106:8000/chat";

  // We need to pass the chat screen a way to send messages *back* to it
  // We'll use a GlobalKey for this
  final GlobalKey<ChatScreenState> _chatScreenKey = GlobalKey<ChatScreenState>();

// In _MainNavigatorState...

  void _handleChatQuery(String query) async {
    try {
      
      // --- ADD THIS LINE ---
      print("Attempting to POST to: $_backendUrl"); 

      final response = await http.post(
        Uri.parse(_backendUrl),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode(<String, String>{
          'query': query,
        }),
      );

      // ... rest of the 'if' block ...

    } catch (e) {
      
      // --- ADD THIS LINE ---
      print("--- CONNECTION FAILED ---");
      print(e.toString()); // This will tell us the *exact* error
      print("--------------------------");

      _handleError("Failed to connect to the server. Is it running?");
    }
  }
  // Make the function async to handle the HTTP request

  void _handleError(String errorMessage) {
    // Send the error message to the chat screen
    _chatScreenKey.currentState?.addAssistantMessage(errorMessage, isError: true);
    // Also set the dashboard to a message state
    setState(() {
      _vizData = VizData.message(errorMessage);
    });
  }

  // This function is no longer needed
  // List<FlSpot> _generateMockProfileData() { ... }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      ChatScreen(
        key: _chatScreenKey, // Assign the key
        onSendQuery: _handleChatQuery,
      ),
      DashboardScreen(
        vizData: _vizData,
      ),
    ];
    
    // ... rest of the build method is unchanged ...
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights),
            label: 'Dashboard',
          ),
        ],
      ),
    );
  }
}