import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/language_provider.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class CahwDashboard extends StatefulWidget {
  final UserSession? session;

  const CahwDashboard({super.key, this.session});

  @override
  State<CahwDashboard> createState() => _CahwDashboardState();
}

class _CahwDashboardState extends State<CahwDashboard> {
  UserSession? _session;
  bool _sessionLoaded = false;

  late Future<List<CaseDTO>> _casesFuture;
  late Future<List<UserTrainingDTO>> _trainingsFuture;
  late Future<List<CertificationDTO>> _certsFuture;
  late Future<List<NotificationDTO>> _notificationsFuture;
  late Future<List<TrainingDTO>> _publishedTrainingsFuture;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    UserSession? session = widget.session;
    if (session == null || session.token.isEmpty) {
      session = await SessionStore().get();
    }
    if (!mounted) return;
    setState(() {
      _session = session;
      _sessionLoaded = true;
    });
    _loadAll();
  }

  Future<List<CaseDTO>> _loadCases() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    final certs = await client.getCertificationsByUser(s.userId);
    final hasCertificate = certs.any((c) => c.status.toUpperCase() != 'REVOKED');
    if (!hasCertificate) return <CaseDTO>[];
    return client.getCasesByCAHWLocation(s.userId);
  }

  Future<List<UserTrainingDTO>> _loadTrainings() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    return client.getUserTrainings(s.userId);
  }

  Future<List<CertificationDTO>> _loadCerts() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    return client.getCertificationsByUser(s.userId);
  }

  Future<List<NotificationDTO>> _loadNotifications() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    return client.getNotificationsByUser(s.userId);
  }

  Future<List<TrainingDTO>> _loadPublishedTrainings() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    return client.getPublishedTrainings();
  }

  void _loadAll() {
    if (_session == null) return;
    setState(() {
      _casesFuture = _loadCases();
      _trainingsFuture = _loadTrainings();
      _certsFuture = _loadCerts();
      _notificationsFuture = _loadNotifications();
      _publishedTrainingsFuture = _loadPublishedTrainings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = languageProvider.t;

    if (!_sessionLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_session == null || _session!.token.isEmpty) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Session expired. Please log in again.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => context.go('/login'), child: const Text('Go to Login')),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t('cahw_dashboard')),
        actionsIconTheme: const IconThemeData(color: AppColors.textMain, size: 24),
        actions: [
          FutureBuilder<List<NotificationDTO>>(
            future: _notificationsFuture,
            builder: (context, snapshot) {
              final unread = (snapshot.data ?? const <NotificationDTO>[]).where((n) => !n.isRead).length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  tooltip: t('notifications'),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    await context.push('/shared/notifications');
                    _loadAll();
                  },
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.notifications_active_outlined),
                      if (unread > 0)
                        Positioned(
                          right: -7,
                          top: -7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.destructive,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                            child: Center(
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0E7A57), Color(0xFF14936C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back, ${_session!.name}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You are doing impactful work in your community today. Track your assigned cases, continue your trainings, and respond quickly to farmer needs.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.92),
                          height: 1.4,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Community Animal Health Worker',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              t('quick_actions'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _ActionChip(
                  label: 'Training',
                  icon: Icons.school_outlined,
                  onTap: () => context.push('/cahw/training'),
                ),
                _ActionChip(
                  label: 'Available Trainings',
                  icon: Icons.auto_stories_outlined,
                  onTap: () => context.push('/cahw/available-trainings'),
                ),
                _ActionChip(
                  label: 'Certifications',
                  icon: Icons.workspace_premium_outlined,
                  onTap: () => context.push('/cahw/training'),
                ),
                _ActionChip(
                  label: 'Nearby Cases',
                  icon: Icons.map_outlined,
                  onTap: () => context.push('/cahw/nearby-cases'),
                ),
                _ActionChip(
                  label: 'Messages',
                  icon: Icons.message_outlined,
                  onTap: () => context.push('/cahw/messages'),
                ),
                _ActionChip(
                  label: 'Advisories',
                  icon: Icons.tips_and_updates_outlined,
                  onTap: () => context.push('/cahw/advisories'),
                ),
                _ActionChip(
                  label: 'Marketplace',
                  icon: Icons.storefront_outlined,
                  onTap: () => context.push('/shared/market'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              t('overview'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: Future.wait<dynamic>([
                _trainingsFuture,
                _certsFuture,
                _casesFuture,
                _notificationsFuture,
                _publishedTrainingsFuture,
              ]),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading overview...');
                }
                if (snapshot.hasError) {
                  return ErrorView(message: 'Could not load overview.\n${snapshot.error}', onRetry: _loadAll);
                }
                final trainings = (snapshot.data?[0] as List<UserTrainingDTO>?) ?? <UserTrainingDTO>[];
                final certs = (snapshot.data?[1] as List<CertificationDTO>?) ?? <CertificationDTO>[];
                final cases = (snapshot.data?[2] as List<CaseDTO>?) ?? <CaseDTO>[];
                final notifications = (snapshot.data?[3] as List<NotificationDTO>?) ?? <NotificationDTO>[];
                final publishedTrainings = (snapshot.data?[4] as List<TrainingDTO>?) ?? <TrainingDTO>[];

                final inProgress = trainings.where((t) => t.status.toUpperCase() == 'IN_PROGRESS').length;
                final completed = trainings.where((t) => t.status.toUpperCase() == 'COMPLETED').length;
                final completedCases = cases.where((c) => const ['COMPLETED', 'RESOLVED', 'CLOSED'].contains((c.status ?? '').toUpperCase())).length;
                final successRate = cases.isEmpty ? 0 : ((completedCases / cases.length) * 100).round();
                final unreadNotifications = notifications.where((n) => n.isRead == false).length;
                final openCases = cases.where((c) => (c.status ?? '').toUpperCase() == 'OPEN').length;
                final activeCases = cases.where((c) {
                  final status = (c.status ?? '').toUpperCase();
                  return status == 'RECEIVED' || status == 'IN_PROGRESS';
                }).length;

                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'Trainings', value: '${trainings.length}', icon: Icons.menu_book, color: AppColors.primary)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Available', value: '${publishedTrainings.length}', icon: Icons.auto_stories, color: Colors.indigo)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'In Progress', value: '$inProgress', icon: Icons.timelapse, color: Colors.blue)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Performance', value: '$successRate%', icon: Icons.trending_up, color: Colors.green)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'Unread Alerts', value: '$unreadNotifications', icon: Icons.notifications_active_outlined, color: Colors.deepPurple)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Nearby Cases', value: '${cases.length}', icon: Icons.assignment_outlined, color: Colors.teal)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'Open Cases', value: '$openCases', icon: Icons.assignment_late_outlined, color: Colors.orange)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Active Cases', value: '$activeCases', icon: Icons.assignment_turned_in_outlined, color: Colors.green)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Completed trainings: $completed  •  Certifications: ${certs.length}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
                      ),
                    )
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text('Training Modules', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            FutureBuilder<List<UserTrainingDTO>>(
              future: _trainingsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading trainings...');
                if (snapshot.hasError) return ErrorView(message: 'Could not load trainings.\n${snapshot.error}', onRetry: _loadAll);
                final trainings = snapshot.data ?? <UserTrainingDTO>[];
                if (trainings.isEmpty) {
                  return const EmptyView(message: 'No training modules yet.', icon: Icons.school_outlined);
                }
                final top = trainings.take(3).toList();
                return Column(
                  children: top.map((t) {
                    final title = t.trainingTitle ?? 'Training #${t.trainingId}';
                    final progress = (t.progressPercentage / 100).clamp(0, 1).toDouble();
                    final canOpen = t.trainingId > 0 && (t.id ?? 0) > 0;
                    return Card(
                      child: ListTile(
                        title: Text(title),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 6),
                            Text('Status: ${t.status}'),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(value: progress),
                          ],
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: canOpen
                            ? () => context.push('/cahw/learn/${t.trainingId}/${t.id}')
                            : null,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Nearby Cases', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<CaseDTO>>(
              future: _casesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading nearby cases...');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load cases.\n${snapshot.error}',
                    onRetry: _loadAll,
                  );
                }
                final cases = snapshot.data ?? <CaseDTO>[];
                if (cases.isEmpty) {
                  return const EmptyView(message: 'No nearby cases available yet.', icon: Icons.assignment_outlined);
                }
                final first = cases.first;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Case #${first.id}', style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w500)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.destructive.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                first.severity >= 4 ? 'URGENT' : (first.status ?? 'OPEN'),
                                style: const TextStyle(color: AppColors.destructive, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            )
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(first.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(first.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                onPressed: first.id == null ? null : () => context.push('/cahw/case/${first.id}'),
                                child: const Text('Open Case'),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                );
              },
            )
          ],
        ),
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionChip({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.black12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          )
        ],
      ),
    );
  }
}
