import 'package:flutter/material.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:uuid/uuid.dart'; // For generating message IDs

class ChatScreen extends StatefulWidget {
  final Function(String) onSendQuery;

  const ChatScreen({super.key, required this.onSendQuery});

  @override
  State<ChatScreen> createState() => ChatScreenState();
}

class ChatScreenState extends State<ChatScreen> {
  // A list to hold our messages
  final List<types.Message> _messages = [];
  
  // A "user" for the chat. This is you.
  final _user = const types.User(id: 'user_me');
  
  // The assistant (bot)
  final _assistant = const types.User(id: 'assistant', firstName: 'ARGO AI');

  // Add the initial greeting message
  @override
  void initState() {
    super.initState();
    _addMessage(
      types.TextMessage(
        author: _assistant,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: "Hi! I can help you explore ARGO data. Try asking: 'Plot a salinity profile' or 'Show a map of floats in the Indian Ocean'.",
      ),
    );
  }

  // Helper to add a message to the list and rebuild
  void _addMessage(types.Message message) {
    setState(() {
      _messages.insert(0, message); // Add to the top of the list
    });
  }

  // --- NEW PUBLIC METHOD ---
  // This can be called from main.dart via the GlobalKey
  void addAssistantMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    // You could customize the appearance if it's an error
    final message = types.TextMessage(
      author: _assistant,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: const Uuid().v4(),
      text: text,
    );
    _addMessage(message);
  }

  // Called when the user presses the send button
  void _handleSendPressed(types.PartialText message) {
    final textMessage = types.TextMessage(
      author: _user,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: const Uuid().v4(),
      text: message.text,
    );

    _addMessage(textMessage);

    // Call the "mock backend" function in main.dart
    widget.onSendQuery(message.text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("ARGO AI Chat"),
      ),
      body: Chat(
        messages: _messages,
        onSendPressed: _handleSendPressed,
        user: _user,
        theme: const DarkChatTheme(), // Use the built-in dark theme
      ),
    );
  }
}