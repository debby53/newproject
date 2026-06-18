import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  String? _error;
  List<NotificationDTO> _items = const [];
  UserSession? _session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ApiClient _client() => ApiClient(baseUrl: defaultApiBase, token: _session?.token);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _session ??= await SessionStore().get();
      if (_session == null) {
        setState(() {
          _items = const [];
          _loading = false;
        });
        return;
      }
      final items = await _client().getNotificationsByUser(_session!.userId);
      if (!mounted) return;
      setState(() {
        _items = items;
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

  int get _unread => _items.where((n) => !n.isRead).length;
  int get _alerts => _items.where((n) => _tone(n.type).kind == _NotifToneKind.alert).length;

  Future<void> _markRead(NotificationDTO item) async {
    if (item.id == null) return;
    await _client().markNotificationAsRead(item.id!);
    await _load();
  }

  Future<void> _markAllRead() async {
    if (_session == null) return;
    await _client().markAllNotificationsAsRead(_session!.userId);
    await _load();
  }

  Future<void> _delete(NotificationDTO item) async {
    if (item.id == null) return;
    await _client().deleteNotification(item.id!);
    await _load();
  }

  Future<void> _deleteAll() async {
    if (_session == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all notifications?'),
        content: const Text('This will permanently remove all your notifications.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all', style: TextStyle(color: AppColors.destructive)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _client().deleteAllNotifications(_session!.userId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (!_loading && _error == null && _items.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'read-all') _markAllRead();
                if (v == 'delete-all') _deleteAll();
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'read-all', child: Text('Mark all as read')),
                PopupMenuItem(value: 'delete-all', child: Text('Delete all')),
              ],
            ),
        ],
      ),
      drawer: const AppDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading notifications...');
    if (_error != null) return ErrorView(message: 'Unable to load notifications.\n$_error', onRetry: _load);
    if (_items.isEmpty) return const EmptyView(message: 'No notifications yet.', icon: Icons.notifications_none);
    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _StatCard(label: 'Unread', value: '$_unread', color: AppColors.primary),
                const SizedBox(width: 8),
                _StatCard(label: 'Alerts', value: '$_alerts', color: const Color(0xFFDC2626)),
                const SizedBox(width: 8),
                _StatCard(label: 'Total', value: '${_items.length}', color: AppColors.textMuted),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final tone = _tone(item.type);
                return Dismissible(
                  key: ValueKey(item.id ?? index),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: const Color(0xFFFFF1F2),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete_outline, color: AppColors.destructive),
                  ),
                  onDismissed: (_) => _delete(item),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: tone.bg,
                      child: Icon(item.isRead ? tone.icon : Icons.notifications_active, color: tone.fg),
                    ),
                    title: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700)),
                    subtitle: Text(item.message),
                    trailing: item.isRead
                        ? null
                        : TextButton(onPressed: () => _markRead(item), child: const Text('Mark read')),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

enum _NotifToneKind { alert, warning, success, info }

class _NotifTone {
  const _NotifTone(this.kind, this.bg, this.fg, this.icon);
  final _NotifToneKind kind;
  final Color bg;
  final Color fg;
  final IconData icon;
}

_NotifTone _tone(String type) {
  switch (type.toUpperCase()) {
    case 'ALERT':
    case 'ERROR':
      return const _NotifTone(_NotifToneKind.alert, Color(0xFFFFF1F2), Color(0xFFDC2626), Icons.error_outline);
    case 'WARNING':
      return const _NotifTone(_NotifToneKind.warning, Color(0xFFFFF7ED), Color(0xFFEA580C), Icons.warning_amber_rounded);
    case 'SUCCESS':
      return const _NotifTone(_NotifToneKind.success, Color(0xFFEAFBF3), Color(0xFF15803D), Icons.check_circle_outline);
    default:
      return _NotifTone(_NotifToneKind.info, AppColors.primary.withValues(alpha: 0.12), AppColors.primary, Icons.notifications_none);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}
