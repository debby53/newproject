import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/language_provider.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class VetDashboard extends StatefulWidget {
  final UserSession? session;

  const VetDashboard({super.key, this.session});

  @override
  State<VetDashboard> createState() => _VetDashboardState();
}

class _VetDashboardState extends State<VetDashboard> {
  UserSession? _session;
  bool _sessionLoaded = false;

  late Future<List<CaseDTO>> _casesFuture;
  late Future<int> _farmersCountFuture;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    UserSession? session = widget.session;

    // If the passed session has no token (e.g. navigated via drawer without extra),
    // fall back to the stored session.
    if (session == null || session.token.isEmpty) {
      session = await SessionStore().get();
    }

    if (!mounted) return;
    setState(() {
      _session = session;
      _sessionLoaded = true;
    });
    _reload();
  }

  void _reload() {
    if (_session == null) return;
    setState(() {
      _casesFuture = _loadCases();
      _farmersCountFuture = _loadFarmersCount();
    });
  }

  Future<List<CaseDTO>> _loadCases() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return [];
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    return client.getCasesForVeterinarianDashboard(s.userId);
  }

  Future<int> _loadFarmersCount() async {
    final s = _session;
    if (s == null || s.token.isEmpty) return 0;
    final client = ApiClient(baseUrl: defaultApiBase, token: s.token);
    try {
      final farmers = await client.getFarmersInVetSector(s.userId);
      return farmers.length;
    } catch (_) {
      return 0;
    }
  }

  bool _isActiveStatus(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'RECEIVED' || s == 'PENDING' || s == 'IN_PROGRESS';
  }

  bool _isResolvedStatus(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'RESOLVED' || s == 'COMPLETED' || s == 'CLOSED';
  }

  @override
  Widget build(BuildContext context) {
    final t = languageProvider.t;

    if (!_sessionLoaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_session == null || _session!.token.isEmpty) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Session expired. Please log in again.'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.go('/login'),
                child: const Text('Go to Login'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t('vet_dashboard')),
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
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Vet profile banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF2B3A67), Color(0xFF496A81)]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified, color: Colors.white, size: 48),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Dr. ${_session!.name}',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const Text('Licensed Veterinarian', style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Quick actions
              Text(t('quick_actions'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(label: Text(t('cases')), onPressed: () => context.push('/vet/cases')),
                  ActionChip(label: Text(t('my_patients')), onPressed: () => context.push('/vet/patients')),
                  ActionChip(label: const Text('CAHWs'), onPressed: () => context.push('/vet/cahws')),
                  ActionChip(label: const Text('Treatment plans'), onPressed: () => context.push('/vet/treatment-plans')),
                  ActionChip(label: Text(t('advisories')), onPressed: () => context.push('/vet/advisories')),
                  ActionChip(label: const Text('My courses'), onPressed: () => context.push('/vet/my-courses')),
                  ActionChip(label: const Text('Upload training'), onPressed: () => context.push('/vet/training-upload')),
                  ActionChip(label: Text(t('analytics')), onPressed: () => context.push('/vet/analytics')),
                  ActionChip(label: Text(t('messages')), onPressed: () => context.push('/vet/messages')),
                ],
              ),
              const SizedBox(height: 24),

              // Stats + cases section (graceful error handling)
              FutureBuilder<List<dynamic>>(
                future: Future.wait<dynamic>([_casesFuture, _farmersCountFuture]),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingView(label: 'Loading dashboard...');
                  }

                  if (snapshot.hasError) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Could not load live data. Check your connection or backend server.',
                                  style: TextStyle(color: Colors.orange.shade800),
                                ),
                              ),
                              TextButton(
                                onPressed: _reload,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Still show action chips above and stat placeholders
                        Row(
                          children: [
                            Expanded(child: _StatCard(label: 'Active cases', value: '—', color: Colors.red)),
                            const SizedBox(width: 12),
                            Expanded(child: _StatCard(label: 'Resolved (month)', value: '—', color: Colors.green)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: _StatCard(label: 'Avg response', value: '—', color: Colors.blue)),
                            const SizedBox(width: 12),
                            Expanded(child: _StatCard(label: 'Farmers (sector)', value: '—', color: Colors.purple)),
                          ],
                        ),
                      ],
                    );
                  }

                  final cases = (snapshot.data?[0] as List<CaseDTO>?) ?? <CaseDTO>[];
                  final farmersCount = (snapshot.data?[1] as int?) ?? 0;

                  final activeCases = cases.where((c) => _isActiveStatus(c.status)).length;
                  final resolvedThisMonth = cases.where((c) {
                    if (!_isResolvedStatus(c.status)) return false;
                    final d = DateTime.tryParse(c.updatedAt ?? c.createdAt ?? '');
                    if (d == null) return false;
                    final now = DateTime.now();
                    return d.month == now.month && d.year == now.year;
                  }).length;
                  final successRate = cases.isEmpty ? 0 : ((resolvedThisMonth / cases.length) * 100).round().clamp(0, 100);
                  String avgHours = '—';
                  if (cases.isNotEmpty) {
                    var sum = 0.0;
                    var n = 0;
                    for (final c in cases) {
                      final created = DateTime.tryParse(c.createdAt ?? '');
                      final updated = DateTime.tryParse(c.updatedAt ?? '') ?? created;
                      if (created != null && updated != null) {
                        sum += updated.difference(created).inHours.clamp(0, 100000).toDouble();
                        n++;
                      }
                    }
                    if (n > 0) avgHours = '${(sum / n).toStringAsFixed(1)}h';
                  }

                  final pendingFollowups = cases.where((c) => (c.status ?? '').toUpperCase() == 'IN_PROGRESS').take(3).toList();
                  final displayCases = cases.take(8).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: _StatCard(label: 'Active cases', value: '$activeCases', color: Colors.red)),
                          const SizedBox(width: 12),
                          Expanded(child: _StatCard(label: 'Resolved (month)', value: '$resolvedThisMonth', color: Colors.green)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _StatCard(label: 'Avg response', value: avgHours, color: Colors.blue)),
                          const SizedBox(width: 12),
                          Expanded(child: _StatCard(label: 'Farmers (sector)', value: '$farmersCount', color: Colors.purple)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Resolution rate (month/total): $successRate%', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Cases', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                          TextButton(onPressed: () => context.push('/vet/cases'), child: const Text('View all')),
                        ],
                      ),
                      if (displayCases.isEmpty)
                        const EmptyView(message: 'No cases in your queue yet.', icon: Icons.inbox_outlined)
                      else
                        ...displayCases.map((c) {
                          return Card(
                            child: ListTile(
                              title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('${c.farmerName ?? 'Farmer'} • ${c.animalName ?? 'Animal'}\nStatus: ${c.status ?? '—'}'),
                              isThreeLine: true,
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                if (c.id != null) context.push('/vet/case/${c.id}');
                              },
                            ),
                          );
                        }),
                      const SizedBox(height: 24),
                      Text('Pending follow-ups', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (pendingFollowups.isEmpty)
                        const Text('No pending follow-ups.', style: TextStyle(color: AppColors.textMuted))
                      else
                        ...pendingFollowups.map(
                          (c) => Card(
                            color: Colors.orange.shade50,
                            child: ListTile(
                              title: Text('Case #${c.id}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: () {
                                if (c.id != null) context.push('/vet/case/${c.id}');
                              },
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      Text('Urgent', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: AppColors.destructive)),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final urgent = cases.where((c) => c.severity >= 7).take(1).toList();
                          if (urgent.isEmpty) {
                            return const Text('No high-severity cases right now.', style: TextStyle(color: AppColors.textMuted));
                          }
                          final u = urgent.first;
                          return Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: AppColors.destructive, width: 1),
                            ),
                            child: ListTile(
                              title: Text(u.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Severity: ${u.severityDisplay} • ${u.status ?? ''}'),
                              trailing: FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: AppColors.destructive),
                                onPressed: () => context.push('/vet/emergency'),
                                child: const Text('Respond'),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
