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
  late Future<List<NotificationDTO>> _notificationsFuture;

  @override
  void initState() {
    super.initState();
    _notificationsFuture = _loadNotifications();
  }

  Future<List<NotificationDTO>> _loadNotifications() async {
    final session = await SessionStore().get();
    if (session == null) return <NotificationDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getNotificationsByUser(session.userId);
  }

  Future<void> _markRead(NotificationDTO item) async {
    if (item.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    await client.markNotificationAsRead(item.id!);
    if (!mounted) return;
    setState(() {
      _notificationsFuture = _loadNotifications();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<NotificationDTO>>(
        future: _notificationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading notifications...');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Unable to load notifications.\n${snapshot.error}',
              onRetry: () => setState(() => _notificationsFuture = _loadNotifications()),
            );
          }
          final items = snapshot.data ?? <NotificationDTO>[];
          if (items.isEmpty) {
            return const EmptyView(message: 'No notifications yet.', icon: Icons.notifications_none);
          }
          return RefreshIndicator(
            onRefresh: () async => setState(() => _notificationsFuture = _loadNotifications()),
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: item.isRead ? AppColors.border : AppColors.primary.withValues(alpha: 0.15),
                    child: Icon(item.isRead ? Icons.notifications_none : Icons.notifications_active, color: AppColors.primary),
                  ),
                  title: Text(item.title, style: TextStyle(fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700)),
                  subtitle: Text(item.message),
                  trailing: item.isRead
                      ? null
                      : TextButton(
                          onPressed: () => _markRead(item),
                          child: const Text('Mark read'),
                        ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
