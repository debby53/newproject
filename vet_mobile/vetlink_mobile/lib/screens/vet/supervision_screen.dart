import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';

class SupervisionScreen extends StatefulWidget {
  const SupervisionScreen({super.key});

  @override
  State<SupervisionScreen> createState() => _SupervisionScreenState();
}

class _SupervisionScreenState extends State<SupervisionScreen> {
  final _msgController = TextEditingController();
  final _recipientController = TextEditingController();
  bool _loading = true;
  String? _error;
  List<MessageDTO> _messages = <MessageDTO>[];
  int _currentUserId = 0;
  String _currentUserLabel = 'You';

  @override
  void dispose() {
    _msgController.dispose();
    _recipientController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final messages = await client.getInboxMessages(session.userId);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _currentUserId = session.userId;
        _currentUserLabel = session.name;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    final recipientId = int.tryParse(_recipientController.text.trim());
    if (recipientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter recipient user ID')));
      return;
    }
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      await client.sendMessage(
        MessageDTO(
          senderId: session.userId,
          receiverId: recipientId,
          content: text,
        ),
      );
      _msgController.clear();
      await _loadMessages();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingView(label: 'Loading supervision messages...'));
    }
    if (_error != null) {
      return Scaffold(body: ErrorView(message: _error!, onRetry: _loadMessages));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Supervision: CAHW John')),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            color: AppColors.accent.withValues(alpha: 0.1),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.accent),
                SizedBox(width: 8),
                const Expanded(child: Text('Live supervision chat via backend messages.', style: TextStyle(fontWeight: FontWeight.w500))),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isVet = msg.senderId == _currentUserId;

                return Align(
                  alignment: isVet ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isVet ? AppColors.primary : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: isVet ? null : Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isVet ? _currentUserLabel : 'User ${msg.senderId}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isVet ? Colors.white70 : AppColors.textMuted
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg.content,
                          style: TextStyle(color: isVet ? Colors.white : AppColors.textMain, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                         Text(
                          msg.timestamp ?? 'Now',
                          style: TextStyle(
                            fontSize: 10,
                            color: isVet ? Colors.white54 : AppColors.textMuted
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _recipientController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'To ID'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    decoration: InputDecoration(
                      hintText: 'Type instructions...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      filled: true,
                      fillColor: AppColors.background,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: AppColors.primary,
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: _sendMessage,
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
