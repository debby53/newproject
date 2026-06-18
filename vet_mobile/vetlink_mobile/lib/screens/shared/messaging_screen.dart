import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import 'call_screen.dart';

/// Messages + calls in one place (matches web). Pick contacts by name; voice/video use real WebRTC.
class RoleMessagesScreen extends StatefulWidget {
  const RoleMessagesScreen({super.key, required this.drawer});

  final Widget drawer;

  @override
  State<RoleMessagesScreen> createState() => _RoleMessagesScreenState();
}

class _Conversation {
  _Conversation({
    required this.partnerId,
    required this.name,
    required this.roleLabel,
    required this.lastMessage,
    required this.lastAt,
    required this.unread,
    this.locationId,
  });

  final int partnerId;
  final String name;
  final String roleLabel;
  final String lastMessage;
  final DateTime? lastAt;
  final int unread;
  final int? locationId;
}

class _RoleMessagesScreenState extends State<RoleMessagesScreen> {
  UserSession? _session;
  UserDTO? _me;
  final Map<int, UserDTO> _userCache = {};

  List<_Conversation> _conversations = [];
  List<_Conversation> _filtered = [];

  int? _partnerId;
  UserDTO? _partner;
  List<MessageDTO> _thread = [];

  bool _loadingBootstrap = true;
  bool _loadingThread = false;
  bool _sending = false;
  String _listQuery = '';

  final TextEditingController _composer = TextEditingController();
  final ScrollController _scroll = ScrollController();

  Timer? _incomingPoll;
  int? _lastPromptedIncomingCallId;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _incomingPoll = Timer.periodic(const Duration(seconds: 6), (_) => _pollIncomingCalls());
  }

  @override
  void dispose() {
    _incomingPoll?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DateTime? _messageTime(MessageDTO m) {
    final t = m.timestamp;
    if (t == null || t.isEmpty) return null;
    return DateTime.tryParse(t);
  }

  Future<ApiClient> _api() async {
    final s = await SessionStore().get();
    if (s == null) throw Exception('Not signed in');
    return ApiClient(baseUrl: defaultApiBase, token: s.token);
  }

  bool _farmerConvAllowed(_Conversation c) {
    if (_me == null || _session?.role != 'farmer') return true;
    final sameLoc = _me!.locationId != null && c.locationId != null && _me!.locationId == c.locationId;
    return c.roleLabel.toUpperCase() == 'CAHW' && sameLoc;
  }

  Future<void> _bootstrap() async {
    setState(() => _loadingBootstrap = true);
    try {
      final session = await SessionStore().get();
      if (session == null) {
        if (mounted) setState(() => _loadingBootstrap = false);
        return;
      }
      final client = await _api();
      final me = await client.getUserById(session.userId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _me = me;
        _userCache[me.id!] = me;
      });
      await _reloadConversations(client);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load messages: $e')));
      }
    } finally {
      if (mounted) setState(() => _loadingBootstrap = false);
    }
  }

  Future<void> _reloadConversations(ApiClient client) async {
    final s = _session;
    if (s == null) return;
    final inbox = await client.getInboxMessages(s.userId);
    final unreadList = await client.getUnreadMessages(s.userId);
    final unreadByPartner = <int, int>{};
    for (final m in unreadList) {
      if (m.senderId == s.userId) continue;
      final p = m.partnerId(s.userId);
      unreadByPartner[p] = (unreadByPartner[p] ?? 0) + 1;
    }

    final latest = <int, MessageDTO>{};
    for (final m in inbox) {
      final p = m.partnerId(s.userId);
      final prev = latest[p];
      final t = _messageTime(m);
      final pt = prev != null ? _messageTime(prev) : null;
      if (prev == null) {
        latest[p] = m;
      } else if (t != null && pt != null && t.isAfter(pt)) {
        latest[p] = m;
      }
    }

    final convs = <_Conversation>[];
    for (final entry in latest.entries) {
      final pid = entry.key;
      UserDTO u;
      if (_userCache.containsKey(pid)) {
        u = _userCache[pid]!;
      } else {
        try {
          u = await client.getUserById(pid);
          _userCache[pid] = u;
        } catch (_) {
          u = UserDTO(id: pid, name: 'User #$pid', email: '', role: '');
        }
      }
      final msg = entry.value;
      convs.add(
        _Conversation(
          partnerId: pid,
          name: u.name,
          roleLabel: u.role,
          lastMessage: msg.content,
          lastAt: _messageTime(msg),
          unread: unreadByPartner[pid] ?? 0,
          locationId: u.locationId,
        ),
      );
    }
    convs.sort((a, b) {
      final at = a.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt = b.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bt.compareTo(at);
    });

    if (!mounted) return;
    setState(() {
      _conversations = convs.where(_farmerConvAllowed).toList();
      _applyListFilter();
    });
  }

  void _applyListFilter() {
    final q = _listQuery.trim().toLowerCase();
    if (q.isEmpty) {
      _filtered = List.of(_conversations);
    } else {
      _filtered = _conversations.where((c) => c.name.toLowerCase().contains(q)).toList();
    }
  }

  Future<void> _openThread(int partnerId) async {
    final s = _session;
    if (s == null) return;
    setState(() {
      _partnerId = partnerId;
      _loadingThread = true;
      _thread = [];
    });
    try {
      final client = await _api();
      UserDTO pu;
      if (_userCache.containsKey(partnerId)) {
        pu = _userCache[partnerId]!;
      } else {
        pu = await client.getUserById(partnerId);
        _userCache[partnerId] = pu;
      }
      var msgs = await client.getConversation(s.userId, partnerId);
      msgs.sort((a, b) {
        final ta = _messageTime(a)?.millisecondsSinceEpoch ?? 0;
        final tb = _messageTime(b)?.millisecondsSinceEpoch ?? 0;
        return ta.compareTo(tb);
      });
      for (final m in msgs) {
        if (m.id != null && m.receiverId == s.userId && !m.isRead) {
          try {
            await client.markMessageAsRead(m.id!);
          } catch (_) {}
        }
      }
      msgs = await client.getConversation(s.userId, partnerId);
      msgs.sort((a, b) {
        final ta = _messageTime(a)?.millisecondsSinceEpoch ?? 0;
        final tb = _messageTime(b)?.millisecondsSinceEpoch ?? 0;
        return ta.compareTo(tb);
      });
      if (!mounted) return;
      setState(() {
        _partner = pu;
        _thread = msgs;
        _loadingThread = false;
      });
      await _reloadConversations(client);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingThread = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to open chat: $e')));
      }
    }
  }

  void _closeThread() {
    setState(() {
      _partnerId = null;
      _partner = null;
      _thread = [];
    });
    _bootstrap();
  }

  Future<void> _send() async {
    final s = _session;
    final pid = _partnerId;
    final text = _composer.text.trim();
    if (s == null || pid == null || text.isEmpty) return;
    final optimistic = MessageDTO(
      senderId: s.userId,
      receiverId: pid,
      content: text,
      timestamp: DateTime.now().toIso8601String(),
      isRead: false,
    );
    setState(() {
      _sending = true;
      _thread = [..._thread, optimistic];
    });
    _composer.clear();
    try {
      final client = await _api();
      await client.sendMessage(MessageDTO(senderId: s.userId, receiverId: pid, content: text));
      await _openThread(pid);
    } catch (e) {
      try {
        await _openThread(pid);
      } catch (_) {}
      final confirmed = _thread.any((m) => m.senderId == s.userId && m.content.trim() == text);
      if (mounted && !confirmed) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Send failed. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _onMessageLongPress(MessageDTO m) async {
    if (m.senderId != _session?.userId || m.id == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit message'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.destructive),
              title: const Text('Delete message', style: TextStyle(color: AppColors.destructive)),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'edit') {
      await _editMessage(m);
    } else if (action == 'delete') {
      await _deleteMessage(m);
    }
  }

  Future<void> _editMessage(MessageDTO m) async {
    final controller = TextEditingController(text: m.content);
    final newText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit message'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          minLines: 1,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (newText == null || newText.isEmpty || newText == m.content || m.id == null) return;
    try {
      final client = await _api();
      await client.updateMessage(m.id!, newText);
      if (_partnerId != null) await _openThread(_partnerId!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Edit failed: $e')));
      }
    }
  }

  Future<void> _deleteMessage(MessageDTO m) async {
    if (m.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('This message will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.destructive)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final client = await _api();
      await client.deleteMessage(m.id!);
      if (_partnerId != null) await _openThread(_partnerId!);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    }
  }

  List<UserDTO> _eligibleNewChatUsers(List<UserDTO> active) {
    final s = _session;
    final me = _me;
    if (s == null || me == null) return active;
    var list = active.where((u) => u.id != null && u.id != s.userId).toList();
    if (s.role == 'farmer') {
      list = list.where((u) {
        final role = u.role.toUpperCase();
        final loc = u.locationId != null && me.locationId != null && u.locationId == me.locationId;
        return role == 'CAHW' && loc;
      }).toList();
    }
    return list;
  }

  Future<void> _showNewChatSheet() async {
    final s = _session;
    final me = _me;
    if (s == null || me == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _NewChatSheet(
        session: s,
        me: me,
        eligible: _eligibleNewChatUsers,
        onPick: (id) {
          Navigator.pop(ctx);
          _openThread(id);
        },
        api: _api,
      ),
    );
  }

  Future<void> _startApiCall(String callType) async {
    final pid = _partnerId;
    final session = _session;
    if (pid == null || session == null) return;
    try {
      final client = await _api();
      final call = await client.initiateCall(recipientId: pid, callType: callType);
      if (!mounted || call.id == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CallScreen(
            userId: session.userId,
            peerId: pid,
            callId: call.id!,
            peerName: _partner?.name ?? 'Contact',
            video: callType == 'video',
            isCaller: true,
          ),
        ),
      );
      try {
        await client.endCall(call.id!);
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Call failed: $e')));
      }
    }
  }

  Future<void> _pollIncomingCalls() async {
    if (!mounted || _session == null || _partnerId != null) return;
    try {
      final client = await _api();
      final list = await client.getIncomingCalls();
      if (!mounted || list.isEmpty) return;
      final c = list.first;
      if (c.id == null) return;
      if (_lastPromptedIncomingCallId == c.id) return;
      _lastPromptedIncomingCallId = c.id;
      final name = c.callerName ?? 'Caller';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Incoming call'),
          content: Text('$name — ${c.callType} call'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await client.declineCall(c.id!, reason: 'declined');
                } catch (_) {}
                _lastPromptedIncomingCallId = null;
              },
              child: const Text('Decline'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final session = _session;
                try {
                  await client.acceptCall(c.id!);
                  if (mounted && session != null) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CallScreen(
                          userId: session.userId,
                          peerId: c.callerId,
                          callId: c.id!,
                          peerName: c.callerName ?? 'Caller',
                          video: c.callType == 'video',
                          isCaller: false,
                        ),
                      ),
                    );
                    try {
                      await client.endCall(c.id!);
                    } catch (_) {}
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Accept failed: $e')));
                  }
                }
                _lastPromptedIncomingCallId = null;
              },
              child: const Text('Accept'),
            ),
          ],
        ),
      );
    } catch (_) {}
  }

  String _formatTime(DateTime? t) {
    if (t == null) return '';
    final now = DateTime.now();
    if (now.difference(t).inDays < 1 && t.day == now.day) {
      return DateFormat.jm().format(t);
    }
    if (now.difference(t).inDays < 7) {
      return DateFormat.E().format(t);
    }
    return DateFormat.MMMd().format(t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(_partnerId == null ? 'Messages' : (_partner?.name ?? 'Chat')),
        leading: _partnerId != null
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _closeThread)
            : Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
        actions: [
          if (_partnerId == null)
            IconButton(
              icon: const Icon(Icons.add_comment_rounded),
              tooltip: 'New message',
              onPressed: _showNewChatSheet,
            )
          else ...[
            IconButton(icon: const Icon(Icons.call_rounded), tooltip: 'Voice call', onPressed: () => _startApiCall('voice')),
            IconButton(icon: const Icon(Icons.videocam_rounded), tooltip: 'Video call', onPressed: () => _startApiCall('video')),
          ],
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingBootstrap) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_session == null) {
      return const Center(child: Text('Please sign in again.'));
    }

    if (_partnerId == null) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search conversations…',
                prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onChanged: (v) => setState(() {
                _listQuery = v;
                _applyListFilter();
              }),
            ),
          ),
          Expanded(
            child: _filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _conversations.isEmpty ? 'No conversations yet.\nTap + to message someone by name.' : 'No matches.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textMuted, height: 1.4),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: _filtered.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final c = _filtered[i];
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                            child: Text(
                              c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                            ),
                          ),
                          title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            c.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(_formatTime(c.lastAt), style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              if (c.unread > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.destructive,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      c.unread > 9 ? '9+' : '${c.unread}',
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          onTap: () => _openThread(c.partnerId),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }

    if (_loadingThread) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Expanded(
          child: _thread.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No messages yet.\nSay hello below.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted, height: 1.4),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  itemCount: _thread.length,
                  itemBuilder: (_, i) {
                    final m = _thread[i];
                    final mine = m.senderId == _session!.userId;
                    final t = _messageTime(m);
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: GestureDetector(
                        onLongPress: mine ? () => _onMessageLongPress(m) : null,
                        child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: mine ? AppColors.primary : AppColors.surface,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(mine ? 16 : 4),
                            bottomRight: Radius.circular(mine ? 4 : 16),
                          ),
                          border: mine ? null : Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.content,
                              style: TextStyle(color: mine ? Colors.white : AppColors.textMain, height: 1.35),
                            ),
                            if (t != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  DateFormat.jm().format(t),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: mine ? Colors.white70 : AppColors.textMuted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Material(
            color: Colors.white,
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composer,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Type a message…',
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton(
                    onPressed: _sending ? null : _send,
                    elevation: 2,
                    backgroundColor: AppColors.primary,
                    child: _sending
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NewChatSheet extends StatefulWidget {
  const _NewChatSheet({
    required this.session,
    required this.me,
    required this.eligible,
    required this.onPick,
    required this.api,
  });

  final UserSession session;
  final UserDTO me;
  final List<UserDTO> Function(List<UserDTO> active) eligible;
  final void Function(int userId) onPick;
  final Future<ApiClient> Function() api;

  @override
  State<_NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends State<_NewChatSheet> {
  String _q = '';
  late Future<List<UserDTO>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<UserDTO>> _load() async {
    final c = await widget.api();
    return c.getActiveUsers();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: FutureBuilder<List<UserDTO>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.4,
              child: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return SizedBox(height: 200, child: Center(child: Text('${snap.error}')));
          }
          final base = widget.eligible(snap.data ?? []);
          final q = _q.trim().toLowerCase();
          final users = q.isEmpty ? base : base.where((u) => u.name.toLowerCase().contains(q)).toList();
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('New message', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search by name…',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (v) => setState(() => _q = v),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: users.isEmpty
                      ? Center(
                          child: Text(
                            widget.session.role == 'farmer' ? 'No CAHWs in your sector match.' : 'No users found.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      : ListView.separated(
                          itemCount: users.length,
                          separatorBuilder: (context, index) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final u = users[i];
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                child: Text(
                                  u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                                ),
                              ),
                              title: Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(u.role, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                              onTap: () {
                                if (u.id != null) widget.onPick(u.id!);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
