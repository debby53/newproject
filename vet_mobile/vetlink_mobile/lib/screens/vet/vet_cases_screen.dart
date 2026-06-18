import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class VetCasesScreen extends StatefulWidget {
  const VetCasesScreen({super.key});

  @override
  State<VetCasesScreen> createState() => _VetCasesScreenState();
}

class _VetCasesScreenState extends State<VetCasesScreen> {
  late Future<List<CaseDTO>> _casesFuture;
  int? _submittingCaseId;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _casesFuture = _loadCases();
  }

  Future<List<CaseDTO>> _loadCases() async {
    final session = await SessionStore().get();
    if (session == null) return <CaseDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getCasesForVeterinarianDashboard(session.userId);
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'open':
      case 'pending':
        return AppColors.accent;
      case 'in_progress':
      case 'assigned':
      case 'received':
        return AppColors.secondary;
      case 'escalated':
        return AppColors.destructive;
      case 'resolved':
      case 'completed':
        return AppColors.primary;
      default:
        return AppColors.textMuted;
    }
  }

  bool _canMarkReceived(String status) {
    final s = status.toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'ESCALATED';
  }

  bool _canMarkCompleted(String status) {
    final s = status.toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'RECEIVED' || s == 'IN_PROGRESS' || s == 'ESCALATED';
  }

  bool _matchesFilter(CaseDTO c) {
    final status = (c.status ?? '').toUpperCase();
    switch (_filter) {
      case 'escalated':
        return status == 'ESCALATED';
      case 'completed':
        return status == 'COMPLETED' || status == 'RESOLVED' || status == 'CLOSED';
      case 'all':
      default:
        return true;
    }
  }

  int _countEscalated(List<CaseDTO> cases) {
    return cases.where((c) => (c.status ?? '').toUpperCase() == 'ESCALATED').length;
  }

  int _countCompleted(List<CaseDTO> cases) {
    return cases.where((c) {
      final status = (c.status ?? '').toUpperCase();
      return status == 'COMPLETED' || status == 'RESOLVED' || status == 'CLOSED';
    }).length;
  }

  Future<void> _markReceived(CaseDTO c) async {
    if (c.id == null || _submittingCaseId != null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    setState(() => _submittingCaseId = c.id);
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.markCaseAsReceived(c.id!, userId: session.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as received.')));
      setState(() => _casesFuture = _loadCases());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _submittingCaseId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cases in My Sector')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<CaseDTO>>(
        future: _casesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading cases...');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Failed to load cases in your sector.\n${snapshot.error}',
              onRetry: () => setState(() => _casesFuture = _loadCases()),
            );
          }
          final allCases = snapshot.data ?? <CaseDTO>[];
          final cases = allCases.where(_matchesFilter).toList();
          final escalatedCount = _countEscalated(allCases);
          final completedCount = _countCompleted(allCases);
          if (allCases.isEmpty) {
            return const EmptyView(message: 'No cases in your queue yet.', icon: Icons.inbox_outlined);
          }
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _casesFuture = _loadCases();
              });
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: cases.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text('All cases (${allCases.length})'),
                          selected: _filter == 'all',
                          onSelected: (_) => setState(() => _filter = 'all'),
                        ),
                        ChoiceChip(
                          label: Text('Escalated cases ($escalatedCount)'),
                          selected: _filter == 'escalated',
                          onSelected: (_) => setState(() => _filter = 'escalated'),
                        ),
                        ChoiceChip(
                          label: Text('Completed cases ($completedCount)'),
                          selected: _filter == 'completed',
                          onSelected: (_) => setState(() => _filter = 'completed'),
                        ),
                      ],
                    ),
                  );
                }
                if (cases.isEmpty) {
                  final emptyMessage = _filter == 'escalated'
                      ? 'No escalated cases found in your sector.'
                      : _filter == 'completed'
                          ? 'No completed cases found in your sector.'
                          : 'No cases found for this filter.';
                  return Padding(
                    padding: EdgeInsets.fromLTRB(12, 20, 12, 0),
                    child: EmptyView(
                      message: emptyMessage,
                      icon: Icons.filter_alt_off_outlined,
                    ),
                  );
                }
                final c = cases[index - 1];
                final status = (c.status ?? 'unknown').toLowerCase();
                return Card(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            'Farmer: ${c.farmerName ?? '—'}\nAnimal: ${c.animalName ?? c.animalType ?? '—'} | Severity: ${c.severityDisplay} | Case #${c.id ?? '-'}',
                          ),
                          isThreeLine: true,
                          trailing: Chip(
                            label: Text(status),
                            backgroundColor: _statusColor(status).withValues(alpha: 0.1),
                            labelStyle: TextStyle(color: _statusColor(status)),
                            side: BorderSide.none,
                          ),
                          onTap: () {
                            if (c.id != null) {
                              context.push('/vet/case/${c.id}').then((_) {
                                if (!mounted) return;
                                setState(() => _casesFuture = _loadCases());
                              });
                            }
                          },
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: c.id == null
                                  ? null
                                  : () {
                                      context.push('/vet/case/${c.id}').then((_) {
                                        if (!mounted) return;
                                        setState(() => _casesFuture = _loadCases());
                                      });
                                    },
                              icon: const Icon(Icons.visibility_outlined),
                              label: const Text('View'),
                            ),
                            if (_canMarkReceived(status))
                              OutlinedButton.icon(
                                onPressed: _submittingCaseId != null ? null : () => _markReceived(c),
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Mark Received'),
                              ),
                            if (_canMarkCompleted(status))
                              OutlinedButton.icon(
                                onPressed: c.id == null
                                    ? null
                                    : () {
                                        context.push('/vet/case/${c.id}').then((_) {
                                          if (!mounted) return;
                                          setState(() => _casesFuture = _loadCases());
                                        });
                                      },
                                icon: const Icon(Icons.done_all_outlined),
                                label: const Text('Complete'),
                              ),
                          ],
                        ),
                      ],
                    ),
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
