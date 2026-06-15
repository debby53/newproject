import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class VetCaseDetailScreen extends StatefulWidget {
  final String caseId;

  const VetCaseDetailScreen({super.key, required this.caseId});

  @override
  State<VetCaseDetailScreen> createState() => _VetCaseDetailScreenState();
}

class _VetCaseDetailScreenState extends State<VetCaseDetailScreen> {
  late Future<CaseDTO> _caseFuture;
  late Future<List<CaseMediaDTO>> _mediaFuture;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final id = int.tryParse(widget.caseId);
    if (id == null) {
      _caseFuture = Future.error(Exception('Invalid case id'));
      _mediaFuture = Future.value(<CaseMediaDTO>[]);
      return;
    }
    _caseFuture = _loadCase(id);
    _mediaFuture = _loadMedia(id);
  }

  Future<CaseDTO> _loadCase(int id) async {
    final session = await SessionStore().get();
    if (session == null) throw Exception('Not signed in');
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getCaseById(id);
  }

  Future<List<CaseMediaDTO>> _loadMedia(int id) async {
    final session = await SessionStore().get();
    if (session == null) return <CaseMediaDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      return await client.getCaseMedia(id);
    } catch (_) {
      return <CaseMediaDTO>[];
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _markReceived(CaseDTO c) async {
    if (c.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    if (!mounted) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    await client.markCaseAsReceived(c.id!, userId: session.userId);
    if (!mounted) return;
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as received')));
  }

  Future<void> _markCompleted(CaseDTO c) async {
    if (c.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    if (!mounted) return;
    String diagnosis = '';
    String treatment = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete case'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                onChanged: (value) => diagnosis = value,
                decoration: const InputDecoration(labelText: 'Diagnosis'),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (value) => treatment = value,
                decoration: const InputDecoration(labelText: 'Treatment'),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    diagnosis = diagnosis.trim();
    treatment = treatment.trim();
    if (ok != true) return;
    if (!mounted) return;
    if (diagnosis.isEmpty || treatment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Diagnosis and treatment are required')));
      return;
    }
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    await client.markCaseAsCompleted(
      c.id!,
      CaseDTO(
        farmerId: c.farmerId,
        animalId: c.animalId,
        title: c.title,
        description: c.description,
        caseType: c.caseType,
        severity: c.severity,
        status: 'COMPLETED',
        diagnosis: diagnosis,
        treatment: treatment,
        veterinarianId: session.userId,
      ),
    );
    if (!mounted) return;
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked completed')));
  }

  bool _canMarkReceived(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'ESCALATED';
  }

  bool _canMarkCompleted(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'RECEIVED' || s == 'IN_PROGRESS' || s == 'ESCALATED';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Case #${widget.caseId}')),
      drawer: const AppDrawer(),
      body: FutureBuilder<CaseDTO>(
        future: _caseFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading case...');
          }
          if (snapshot.hasError) {
            return ErrorView(message: 'Could not load case.\n${snapshot.error}', onRetry: () => setState(_reload));
          }
          final c = snapshot.data!;
          final status = (c.status ?? 'UNKNOWN').toUpperCase();
          final isEscalated = status == 'ESCALATED';
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(c.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Farmer: ${c.farmerName ?? '—'} • Animal: ${c.animalName ?? '—'}'),
                const SizedBox(height: 8),
                Text('Status: $status • Severity: ${c.severity}'),
                if (isEscalated) ...[
                  const SizedBox(height: 8),
                  const Chip(
                    avatar: Icon(Icons.north_outlined, size: 18),
                    label: Text('Escalated case'),
                  ),
                ],
                const SizedBox(height: 16),
                Text(c.description, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: _canMarkReceived(c.status) ? () => _markReceived(c) : null,
                        child: const Text('Mark received'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _canMarkCompleted(c.status) ? () => _markCompleted(c) : null,
                        child: const Text('Mark completed'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text('Case media', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                FutureBuilder<List<CaseMediaDTO>>(
                  future: _mediaFuture,
                  builder: (context, mediaSnap) {
                    if (mediaSnap.connectionState == ConnectionState.waiting) {
                      return const LinearProgressIndicator();
                    }
                    final media = mediaSnap.data ?? <CaseMediaDTO>[];
                    if (media.isEmpty) {
                      return const Text('No media uploaded for this case.', style: TextStyle(color: AppColors.textMuted));
                    }
                    return Column(
                      children: media.map((m) {
                        return ListTile(
                          leading: const Icon(Icons.attach_file),
                          title: Text(m.fileUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => _openUrl(m.fileUrl)),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
