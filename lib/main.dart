import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';

// Import the new screens
import 'login.dart';
import 'register.dart';

// --- Configuration ---
// Get your API key from Google AI Studio (https://aistudio.google.com/app/apikey)
const String _geminiApiKey = "YOUR_GEMINI_API_KEY";

// Find your computer's local IP (e.g., 192.168.1.10). 'localhost' will NOT work from an emulator.
// This must match the host and port you run the Python server on.
const String _backendApiUrl = "http://YOUR_COMPUTER_IP:8000/query_data";
// ---------------------

void main() {
  runApp(const OceanDataApp());
}

class OceanDataApp extends StatelessWidget {
  const OceanDataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ocean AI',
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: Colors.blue[300],
        secondaryHeaderColor: Colors.cyan[300],
        useMaterial3: true,
      ),
      // Remove 'home' and use 'initialRoute' and 'routes' for navigation
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/chat': (context) => const ChatScreen(),
      },
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final GenerativeModel _model;
  late final ChatSession _chat;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;

  // This list will hold all messages and chart data
  final List<Message> _messages = [];

  @override
  void initState() {
    super.initState();

    // Define the tool(s) our AI can use.
    // This MUST match the parameters expected by our Python backend.
    final getOceanDataTool = Tool(
      functionDeclarations: [
        FunctionDeclaration(
          'get_ocean_data',
          'Gets oceanographic data based on specified parameters.',
          Schema(
            SchemaType.object,
            properties: {
              'variable': Schema(SchemaType.string,
                  description:
                      "The variable to query (e.g., 'TEMP' for temperature, 'PSAL' for salinity)."),
              'lat_range': Schema(
                SchemaType.array,
                description: "Latitude range [min, max]. Default [-90, 90].",
                items: Schema(SchemaType.number),
              ),
              'lon_range': Schema(
                SchemaType.array,
                description: "Longitude range [min, max]. Default [0, 360].",
                items: Schema(SchemaType.number),
              ),
              'depth_range': Schema(
                SchemaType.array,
                description: "Depth range in meters [min, max]. Default [0, 2000].",
                items: Schema(SchemaType.number),
              ),
            },
            // Specify which arguments are required
            requiredProperties: ['variable'],
          ),
        ),
      ],
    );

    _model = GenerativeModel(
      model: 'gemini-1.5-flash-latest', // Use a model that supports tool use
      apiKey: _geminiApiKey,
      tools: [getOceanDataTool],
    );

    // System instruction to guide the model
    final systemInstruction = Content.system(
        "You are an expert oceanographer's assistant. Your goal is to help users query complex ocean data. When a user asks for data, you MUST use the `get_ocean_data` tool. Do not invent data. If you are unsure about parameters, you can ask for clarification, but prefer to use sensible defaults (e.g., global range for lat/lon if unspecified).");
    
    _chat = _model.startChat(history: [systemInstruction]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ocean AI Assistant'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              // Navigate back to login and remove all previous routes
              Navigator.of(context).pushNamedAndRemoveUntil('/login', (Route<dynamic> route) => false);
            },
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return MessageBubble(message: message);
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(),
            ),
          _buildTextInput(),
        ],
      ),
    );
  }

  // --- Core Logic ---

  Future<void> _sendMessage() async {
    final text = _textController.text;
    if (text.isEmpty) return;
    _textController.clear();

    setState(() {
      _messages.add(Message(text: text, isFromUser: true));
      _isLoading = true;
    });
    _scrollDown();

    try {
      // 1. Send user's prompt to Gemini
      var response = await _chat.sendMessage(Content.text(text));
      final functionCalls = response.candidates?.first.content.parts
          .whereType<FunctionCall>()
          .toList();

      if (functionCalls != null && functionCalls.isNotEmpty) {
        // 2. Gemini responded with a tool request
        final call = functionCalls.first;
        if (call.name == 'get_ocean_data') {
          // Add a message saying we are fetching data
          setState(() {
            _messages.add(Message(
                text:
                    "Querying database for: ${call.args['variable'] ?? 'data'}...",
                isFromUser: false));
          });
          _scrollDown();

          // 3. Call our Python backend
          final apiResponse =
              await _callBackendApi(call.name, call.args);
          
          // 4. Send backend's response *back* to Gemini
          response = await _chat.sendMessage(
            Content.functionResponse(call.name, apiResponse),
          );
        }
      }
      
      // 5. Display Gemini's final text response
      final aiResponseText = response.candidates?.first.content.parts
          .whereType<TextPart>()
          .map((p) => p.text)
          .join(' ');
          
      if (aiResponseText!.isNotEmpty) {
         setState(() {
            _messages.add(Message(text: aiResponseText, isFromUser: false));
         });
      }

    } catch (e) {
      setState(() {
        _messages.add(Message(text: 'Error: ${e.toString()}', isFromUser: false));
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      _scrollDown();
    }
  }

  Future<Map<String, dynamic>> _callBackendApi(
      String functionName, Map<String, dynamic> args) async {
    try {
      final response = await http.post(
        Uri.parse(_backendApiUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(args),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        // Check if the backend returned chart data
        if (data.containsKey('chartData') && data['chartData'] is List && (data['chartData'] as List).isNotEmpty) {
          setState(() {
            _messages.add(Message(
              text: data['summary'] ?? "Here is the data:", // Add a summary
              isFromUser: false,
              chartData: (data['chartData'] as List)
                  .map((d) => DataPoint.fromJson(d))
                  .toList(),
            ));
          });
        } else if (data.containsKey('summary')) {
          // Handle cases where backend returns only a summary (e.g., no data found)
           setState(() {
            _messages.add(Message(
              text: data['summary'],
              isFromUser: false,
            ));
          });
        }
        
        // Return the summary to Gemini so it can form a natural language response
        return {'status': 'success', 'summary': data['summary'] ?? "Data retrieved."};
      } else {
        final errorBody = json.decode(response.body);
        final errorMessage = errorBody['summary'] ?? response.body;
        // Send error to Gemini
        return {'status': 'error', 'message': "Backend Error: $errorMessage"};
      }
    } catch (e) {
      // Send error to Gemini
      return {'status': 'error', 'message': "Network Error: ${e.toString()}"};
    }
  }

  // --- UI Widgets ---

  Widget _buildTextInput() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              decoration: InputDecoration(
                hintText: 'Ask about ocean data...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25.0),
                ),
                filled: true,
                fillColor: Colors.black26,
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.send, color: Theme.of(context).primaryColor),
            onPressed: _sendMessage,
          ),
        ],
      ),
    );
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
  }
}

// --- Data Models ---

class Message {
  final String text;
  final bool isFromUser;
  final List<DataPoint>? chartData; // Optional chart data

  Message({
    required this.text,
    required this.isFromUser,
    this.chartData,
  });
}

class DataPoint {
  final double x; // e.g., Depth
  final double y; // e.g., Temperature

  DataPoint({required this.x, required this.y});

  factory DataPoint.fromJson(Map<String, dynamic> json) {
    // Add null checks for safety
    final xVal = json['x'] as num?;
    final yVal = json['y'] as num?;
    
    return DataPoint(
      x: xVal?.toDouble() ?? 0.0,
      y: yVal?.toDouble() ?? 0.0,
    );
  }
}

// --- Custom Widgets ---

class MessageBubble extends StatelessWidget {
  final Message message;
  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment:
          message.isFromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75
        ),
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: message.isFromUser
              ? Theme.of(context).primaryColor
              : Colors.black38,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: message.isFromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(message.text, style: const TextStyle(color: Colors.white)),
            if (message.chartData != null && message.chartData!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: DataChart(dataPoints: message.chartData!),
              ),
          ],
        ),
      ),
    );
  }
}

class DataChart extends StatelessWidget {
  final List<DataPoint> dataPoints;
  const DataChart({super.key, required this.dataPoints});

  @override
  Widget build(BuildContext context) {
    // Handle empty data points list to avoid reduce error
    if (dataPoints.isEmpty) {
      return const SizedBox(
        height: 300,
        width: 300,
        child: Center(child: Text("No data to display in chart."))
      );
    }
    
    // Determine min/max for chart axes
    final minY = dataPoints.map((p) => p.y).reduce((a, b) => a < b ? a : b);
    final maxY = dataPoints.map((p) => p.y).reduce((a, b) => a > b ? a : b);
    final minX = dataPoints.map((p) => p.x).reduce((a, b) => a < b ? a : b);
    final maxX = dataPoints.map((p) => p.x).reduce((a, b) => a > b ? a : b);
    
    // Add some padding to the y-axis
    final yPadding = (maxY - minY) * 0.1;
    final yMinFinal = (minY - yPadding).isNaN ? 0.0 : (minY - yPadding);
    final yMaxFinal = (maxY + yPadding).isNaN ? 1.0 : (maxY + yPadding);
    
    // Determine interval for axes
    final xInterval = (maxX - minX > 0) ? (maxX - minX) / 4 : 1.0;
    final yInterval = (yMaxFinal - yMinFinal > 0) ? (yMaxFinal - yMinFinal) / 4 : 1.0;


    return Container(
      height: 300,
      // Use media query for responsive width
      width: MediaQuery.of(context).size.width * 0.7,
      padding: const EdgeInsets.fromLTRB(10, 20, 20, 10),
      child: LineChart(
        LineChartData(
          minY: yMinFinal,
          maxY: yMaxFinal,
          minX: minX,
          maxX: maxX,
          gridData: FlGridData(
            show: true,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.white.withOpacity(0.1),
              strokeWidth: 1,
            ),
            getDrawingVerticalLine: (value) => FlLine(
              color: Colors.white.withOpacity(0.1),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: Colors.white.withOpacity(0.2)),
          ),
          titlesData: FlTitlesData(
            // TODO: Add meaningful titles based on query
            bottomTitles: AxisTitles(
              axisNameWidget: const Text("Depth (m)", style: TextStyle(color: Colors.white70, fontSize: 10)),
              sideTitles: SideTitles(
                showTitles: true, 
                reservedSize: 30, 
                interval: xInterval,
                getTitlesWidget: (value, meta) => Text(value.toStringAsFixed(0), style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ),
            ),
            leftTitles: AxisTitles(
              axisNameWidget: const Text("Value", style: TextStyle(color: Colors.white70, fontSize: 10)),
              sideTitles: SideTitles(
                showTitles: true, 
                reservedSize: 40,
                interval: yInterval,
                getTitlesWidget: (value, meta) => Text(value.toStringAsFixed(1), style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: dataPoints.map((p) => FlSpot(p.x, p.y)).toList(),
              isCurved: true,
              color: Theme.of(context).secondaryHeaderColor,
              barWidth: 4,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: Theme.of(context).secondaryHeaderColor.withOpacity(0.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

