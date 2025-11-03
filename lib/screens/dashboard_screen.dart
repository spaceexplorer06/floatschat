import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_map/flutter_map.dart'; // Import flutter_map // Import latlong2
import 'package:latlong2/latlong.dart';
import '../models/viz_data.dart';

class DashboardScreen extends StatelessWidget {
  final VizData vizData;

  const DashboardScreen({super.key, required this.vizData});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Data Dashboard"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(0), // Map should go edge-to-edge
        // Use a switch statement to build the correct widget
        child: switch (vizData.type) {
          VizType.profile => Padding(
              padding: const EdgeInsets.all(16.0), // Add padding back for charts
              child: _buildProfileChart(vizData.spots),
            ),
          VizType.map => _buildMapWidget(vizData.spots), // Call our new map builder
          VizType.message => Padding(
              padding: const EdgeInsets.all(16.0),
              child: _buildMessage(vizData.message),
            ),
          VizType.empty => Padding(
              padding: const EdgeInsets.all(16.0),
              child: _buildMessage("Your visualizations will appear here. Ask a question in the chat!"),
            ),
        },
      ),
    );
  }

  // --- Map Widget Builder ---
  Widget _buildMapWidget(List<FlSpot> spots) {
    // 1. Convert FlSpot list to Marker list
    final List<Marker> markers = spots.map((spot) {
      // We agreed FlSpot is (Longitude, Latitude)
      final lat = spot.y;
      final lon = spot.x;
      
      return Marker(
        width: 80.0,
        height: 80.0,
        point: LatLng(lat, lon),
        child: const Icon(
          Icons.location_pin,
          color: Colors.cyanAccent,
          size: 40.0,
        ),
      );
    }).toList();

    // 2. Build the Map
    return FlutterMap(
      options: const MapOptions(
        initialCenter: LatLng(5.0, 80.0), // Center of Indian Ocean
        initialZoom: 4.0,
      ),
      children: [
        // Layer 1: The map tiles
        TileLayer(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          subdomains: const ['a', 'b', 'c'],
          userAgentPackageName: 'com.example.argo_app', // Use your app's package name
        ),
        // Layer 2: The markers
        MarkerLayer(
          markers: markers,
        ),
      ],
    );
  }

  // --- Profile Chart Builder (Unchanged) ---
  Widget _buildProfileChart(List<FlSpot> spots) {
    if (spots.isEmpty) {
      return _buildMessage("No profile data to display.");
    }
    
    return LineChart(
      LineChartData(
        minY: 2000, 
        maxY: 0, 
        backgroundColor: const Color(0xFF1B2A41),
        gridData: const FlGridData(show: true),
        borderData: FlBorderData(show: true),
        
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: const SideTitles(showTitles: true, reservedSize: 30),
            axisNameWidget: const Text("Salinity (PSS)"),
          ),
          leftTitles: AxisTitles(
            sideTitles: const SideTitles(showTitles: true, reservedSize: 45),
            axisNameWidget: const Text("Pressure (dbar)"),
          ),
        ),
        
        lineBarsData: [
          LineChartBarData(
            // We agreed FlSpot is (Salinity, Pressure)
            spots: spots,
            isCurved: true,
            color: Colors.cyanAccent,
            barWidth: 4,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: false),
          ),
        ],
      ),
    );
  }
  
  // --- Message Builder (Unchanged) ---
  Widget _buildMessage(String message) {
    return Center(
      child: Text(
        message,
        style: const TextStyle(color: Colors.white54, fontSize: 16),
        textAlign: TextAlign.center,
      ),
    );
  }
}