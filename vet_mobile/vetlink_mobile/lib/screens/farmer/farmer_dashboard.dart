import 'package:flutter/material.dart';
import '../../services/session_store.dart';
import '../../services/language_provider.dart';
import '../../theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/app_drawer.dart';
import '../../services/api_client.dart';
import '../../models/models.dart';
import '../../widgets/ui_state_views.dart';

class FarmerDashboard extends StatefulWidget {
  final UserSession? session;

  const FarmerDashboard({super.key, this.session});

  @override
  State<FarmerDashboard> createState() => _FarmerDashboardState();
}

class _FarmerDashboardState extends State<FarmerDashboard> {
  UserSession? _session;
  bool _sessionLoaded = false;

  late Future<List<AnimalDTO>> _animalsFuture;
  late Future<List<CaseDTO>> _casesFuture;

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
    _loadData();
  }

  void _loadData() {
    final s = _session;
    if (s == null || s.token.isEmpty) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    setState(() {
      _animalsFuture = client.getAnimalsByFarmer(s.userId);
      _casesFuture = client.getCasesByFarmer(s.userId);
    });
  }

  int _countByStatus(List<CaseDTO> cases, List<String> statuses) {
    return cases.where((c) => statuses.contains((c.status ?? '').toUpperCase())).length;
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
        title: Text(t('farmer_dashboard')),
        actionsIconTheme: const IconThemeData(color: AppColors.textMain, size: 24),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: t('notifications'),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => context.push('/shared/notifications'),
              icon: const Icon(Icons.notifications_active_outlined),
            ),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  child: Text(
                    _session!.name.isNotEmpty ? _session!.name[0].toUpperCase() : 'U',
                    style: const TextStyle(color: AppColors.primary, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome back,', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
                      Text(_session!.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(t('quick_actions'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 16 * 2 - 12) / 2,
                  child: _ActionCard(
                    title: 'New Case',
                    icon: Icons.add_circle_outline,
                    color: AppColors.primary,
                    onTap: () => context.push('/farmer/request-vet'),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 16 * 2 - 12) / 2,
                  child: _ActionCard(
                    title: t('messages'),
                    icon: Icons.chat_bubble_outline,
                    color: AppColors.secondary,
                    onTap: () => context.push('/farmer/messages'),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 16 * 2 - 12) / 2,
                  child: _ActionCard(
                    title: 'Health Records',
                    icon: Icons.folder_open,
                    color: AppColors.accent,
                    onTap: () => context.push('/farmer/records'),
                  ),
                ),
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 16 * 2 - 12) / 2,
                  child: _ActionCard(
                    title: t('advisories'),
                    icon: Icons.lightbulb_outline,
                    color: Colors.green,
                    onTap: () => context.push('/farmer/advisories'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(t('overview'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<List<dynamic>>(
              future: Future.wait<dynamic>([_animalsFuture, _casesFuture]),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading dashboard...');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Error loading dashboard.\n${snapshot.error}',
                    onRetry: _loadData,
                  );
                }
                final animals = (snapshot.data?[0] as List<AnimalDTO>?) ?? <AnimalDTO>[];
                final cases = (snapshot.data?[1] as List<CaseDTO>?) ?? <CaseDTO>[];

                final activeCases = _countByStatus(cases, const ['OPEN', 'IN_PROGRESS', 'RECEIVED']);
                final resolved = _countByStatus(cases, const ['CLOSED', 'COMPLETED', 'RESOLVED']);
                const avgResponse = '2h';

                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'Active Cases', value: '$activeCases', icon: Icons.favorite_border, color: Colors.red)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Resolved', value: '$resolved', icon: Icons.check_circle_outline, color: Colors.green)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _StatCard(label: 'Avg Response', value: avgResponse, icon: Icons.schedule, color: Colors.blue)),
                        const SizedBox(width: 12),
                        Expanded(child: _StatCard(label: 'Animals', value: '${animals.length}', icon: Icons.pets_outlined, color: Colors.purple)),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text('My Animals', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<List<AnimalDTO>>(
              future: _animalsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading animals...');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Error loading animals.\n${snapshot.error}',
                    onRetry: _loadData,
                  );
                }
                final animals = snapshot.data ?? [];
                if (animals.isEmpty) {
                  return const Center(child: Text('No animals registered yet.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)));
                }
                return Column(
                  children: animals.take(2).map((animal) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.pets, color: AppColors.textMuted),
                      title: Text('${animal.name} (${animal.type})'),
                      subtitle: Text('Status: ${animal.healthStatus}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/farmer/animals'),
                    ),
                  )).toList(),
                );
              },
            ),
            const SizedBox(height: 24),
            Text('Recent Cases', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<List<CaseDTO>>(
              future: _casesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading cases...');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Error loading cases.\n${snapshot.error}',
                    onRetry: _loadData,
                  );
                }
                final cases = snapshot.data ?? [];
                if (cases.isEmpty) {
                  return const Center(child: Text('No recent cases.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)));
                }
                return Column(
                  children: cases.take(2).map((c) => Card(
                    child: ListTile(
                      leading: CircleAvatar(backgroundColor: AppColors.accent.withValues(alpha: 0.2), child: const Icon(Icons.warning, color: AppColors.accent)),
                      title: Text(c.title),
                      subtitle: Text('Status: ${c.status ?? "Unknown"}'),
                      trailing: TextButton(
                        onPressed: () => context.push('/farmer/cases'),
                        child: const Text('View'),
                      ),
                    ),
                  )).toList(),
                );
              },
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push('/farmer/cases'),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('View all cases'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({required this.title, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color), textAlign: TextAlign.center),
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
