import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class NearbyCasesMapScreen extends StatefulWidget {
  const NearbyCasesMapScreen({super.key});

  @override
  State<NearbyCasesMapScreen> createState() => _NearbyCasesMapScreenState();
}

class _NearbyCasesMapScreenState extends State<NearbyCasesMapScreen> {
  bool _hasCertificate = false;
  final Map<int, String> _farmerPhoneByCaseId = <int, String>{};
  bool _submitting = false;
  late Future<List<CaseDTO>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<CaseDTO>> _load() async {
    final session = await SessionStore().get();
    if (session == null) return <CaseDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    final certs = await client.getCertificationsByUser(session.userId);
    _hasCertificate = certs.any((c) => c.status.toUpperCase() != 'REVOKED');
    if (!_hasCertificate) {
      return <CaseDTO>[];
    }
    final cases = await client.getCasesByCAHWLocation(session.userId);
    final phoneEntries = await Future.wait(
      cases.where((c) => c.id != null).map((c) async {
        try {
          final farmer = await client.getUserById(c.farmerId);
          return MapEntry(c.id!, farmer.phone?.trim() ?? '');
        } catch (_) {
          return MapEntry(c.id!, '');
        }
      }),
    );
    _farmerPhoneByCaseId
      ..clear()
      ..addEntries(phoneEntries);
    return cases;
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
  }

  Future<void> _markReceived(CaseDTO c) async {
    if (c.id == null || _submitting) return;
    final session = await SessionStore().get();
    if (session == null) return;
    setState(() => _submitting = true);
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.markCaseAsReceived(c.id!, userId: session.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as received.')));
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _markCompleted(CaseDTO c) async {
    if (c.id == null || _submitting) return;
    String diagnosis = '';
    String treatment = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Case'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                minLines: 2,
                maxLines: 3,
                onChanged: (value) => diagnosis = value,
                decoration: const InputDecoration(labelText: 'Diagnosis', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                minLines: 2,
                maxLines: 4,
                onChanged: (value) => treatment = value,
                decoration: const InputDecoration(labelText: 'Treatment', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Complete')),
        ],
      ),
    );
    diagnosis = diagnosis.trim();
    treatment = treatment.trim();
    if (ok != true) return;
    if (diagnosis.isEmpty || treatment.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Diagnosis and treatment are required.')));
      return;
    }

    final session = await SessionStore().get();
    if (session == null) return;
    setState(() => _submitting = true);
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.markCaseAsCompleted(
        c.id!,
        CaseDTO(
          id: c.id,
          farmerId: c.farmerId,
          animalId: c.animalId,
          title: c.title,
          description: c.description,
          caseType: c.caseType,
          severity: c.severity,
          status: 'COMPLETED',
          diagnosis: diagnosis,
          treatment: treatment,
          cahwId: session.userId,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as completed.')));
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _escalate(CaseDTO c) async {
    if (c.id == null || _submitting) return;
    String reason = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Escalate Case'),
        content: TextField(
          minLines: 3,
          maxLines: 5,
          onChanged: (value) => reason = value,
          decoration: const InputDecoration(
            labelText: 'Escalation reason',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Escalate')),
        ],
      ),
    );
    reason = reason.trim();
    if (ok != true || reason.isEmpty) return;

    final session = await SessionStore().get();
    if (session == null) return;
    setState(() => _submitting = true);
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.escalateCase(c.id!, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case escalated to veterinarian.')));
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _callFarmer(CaseDTO c) async {
    final phone = _farmerPhoneByCaseId[c.id ?? -1]?.trim() ?? '';
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Farmer phone not available.')));
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await canLaunchUrl(uri)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open dialer.')));
      return;
    }
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nearby Cases')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<CaseDTO>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading nearby cases...');
          if (snapshot.hasError) return ErrorView(message: 'Failed to load nearby cases.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
          if (!_hasCertificate) {
            return const EmptyView(
              message: 'Nearby cases are available only after you earn a certificate. Complete a training first.',
              icon: Icons.workspace_premium_outlined,
            );
          }
          final cases = snapshot.data ?? <CaseDTO>[];
          if (cases.isEmpty) return const EmptyView(message: 'No nearby cases found.', icon: Icons.location_off_outlined);
          return ListView.builder(
            itemCount: cases.length,
            itemBuilder: (context, i) {
              final c = cases[i];
              final status = (c.status ?? '').toUpperCase();
              final canReceive = status == 'OPEN';
              final canComplete = status == 'OPEN' || status == 'RECEIVED' || status == 'IN_PROGRESS';
              final canEscalate = status == 'RECEIVED' || status == 'IN_PROGRESS';
              final isEscalated = status == 'ESCALATED';
              return Card(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(backgroundColor: AppColors.primary.withValues(alpha: 0.1), child: const Icon(Icons.location_on, color: AppColors.primary)),
                        title: Text(c.title),
                        subtitle: Text('Case #${c.id ?? '-'} • ${c.caseType} • Severity ${c.severityDisplay} • ${c.status ?? 'OPEN'}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: c.id == null ? null : () => context.push('/cahw/case/${c.id}'),
                      ),
                      if (isEscalated) ...[
                        const SizedBox(height: 8),
                        const Chip(
                          avatar: Icon(Icons.north_outlined, size: 18),
                          label: Text('Escalated'),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canReceive)
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : () => _markReceived(c),
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Mark Received'),
                            ),
                          if (canComplete)
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : () => _markCompleted(c),
                              icon: const Icon(Icons.done_all_outlined),
                              label: const Text('Complete'),
                            ),
                          if (canEscalate)
                            OutlinedButton.icon(
                              onPressed: _submitting ? null : () => _escalate(c),
                              icon: const Icon(Icons.north_outlined),
                              label: const Text('Escalate'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => _callFarmer(c),
                            icon: const Icon(Icons.call_outlined),
                            label: const Text('Call'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/cahw/messages'),
                            icon: const Icon(Icons.message_outlined),
                            label: const Text('Message'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
