import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/screens/search_rides_screen.dart';
import 'package:chalo/screens/publish_ride_screen.dart';
import 'package:chalo/screens/safety_centre_screen.dart';
import 'package:chalo/screens/cost_payment_screen.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = false;

  final List<Map<String, dynamic>> _messages = [
    {
      'isUser': false,
      'text': 'Hello! I am your CHALO AI Assistant. I can help you search for rides, explain our transparent fuel-cost formula, guide you through verification, or answer any safety questions.',
      'actions': ['Search Rides', 'Cost Calculator', 'Safety Centre'],
    }
  ];

  Future<void> _askAi(String text) async {
    final query = text.trim();
    if (query.isEmpty) return;

    _queryController.clear();
    setState(() {
      _messages.add({'isUser': true, 'text': query});
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final res = await ApiClient().dio.post('/ai/chat', data: {'message': query});
      setState(() {
        _messages.add({
          'isUser': false,
          'text': res.data['reply'] ?? '',
          'actions': res.data['suggested_actions'] ?? [],
        });
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (_) {
      setState(() {
        _messages.add({
          'isUser': false,
          'text': 'I am currently operating in offline mode. You can use CHALO to search and publish rides along major corridors.',
          'actions': ['Search Rides'],
        });
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleActionTap(String action) {
    if (action == 'Search Rides') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchRidesScreen()));
    } else if (action == 'Publish Ride') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PublishRideScreen()));
    } else if (action == 'Safety Centre' || action == 'Emergency Contacts') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SafetyCentreScreen()));
    } else if (action == 'Cost Calculator') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CostPaymentScreen()));
    } else {
      _askAi(action);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
            SizedBox(width: 8),
            Text('CHALO AI Assistant'),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Chat bubble list
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (ctx, idx) {
                  final msg = _messages[idx];
                  final isUser = msg['isUser'] as bool;
                  final actions = (msg['actions'] as List<dynamic>?)?.cast<String>() ?? [];

                  return Column(
                    crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                        decoration: BoxDecoration(
                          color: isUser ? AppColors.primary : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: isUser ? null : Border.all(color: AppColors.borderLight),
                        ),
                        child: Text(
                          msg['text'] as String,
                          style: TextStyle(
                            color: isUser ? Colors.white : Theme.of(context).textTheme.bodyLarge?.color,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),
                      if (!isUser && actions.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          children: actions.map((act) {
                            return ActionChip(
                              avatar: const Icon(Icons.arrow_forward, size: 14, color: AppColors.primary),
                              label: Text(act, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              onPressed: () => _handleActionTap(act),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ),

            // Query Input
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: const Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      decoration: const InputDecoration(
                        hintText: 'Ask anything (e.g. "How is fuel cost calculated?")...',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (val) => _askAi(val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send, color: AppColors.primary),
                    onPressed: () => _askAi(_queryController.text),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
