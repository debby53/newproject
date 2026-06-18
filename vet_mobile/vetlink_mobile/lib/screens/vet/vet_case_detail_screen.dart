import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
  bool _loading = true;
  String? _error;
  CaseDTO? _case;
  List<CaseMediaDTO> _media = const [];
  List<HealthRecordDTO> _records = const [];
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
    final id = int.tryParse(widget.caseId);
    if (id == null) {
      setState(() {
        _error = 'Invalid case id';
        _loading = false;
      });
      return;
    }
    try {
      _session ??= await SessionStore().get();
      if (_session == null) throw Exception('Not signed in');
      final client = _client();
      final c = await client.getCaseById(id);
      List<CaseMediaDTO> media = const [];
      List<HealthRecordDTO> records = const [];
      try {
        media = await client.getCaseMedia(id);
      } catch (_) {}
      try {
        records = await client.getHealthRecordsByAnimal(c.animalId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _case = c;
        _media = media;
        _records = records;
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

  String _mediaUrl(String fileUrl) {
    if (fileUrl.startsWith('http')) return fileUrl;
    final host = defaultApiBase.replaceFirst(RegExp(r'/api/?$'), '');
    return fileUrl.startsWith('/') ? '$host$fileUrl' : '$host/$fileUrl';
  }

  bool _isImage(String url) {
    final u = url.toLowerCase();
    return u.endsWith('.jpg') || u.endsWith('.jpeg') || u.endsWith('.png') || u.endsWith('.gif') || u.endsWith('.webp');
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _markReceived(CaseDTO c) async {
    if (c.id == null) return;
    try {
      await _client().markCaseAsReceived(c.id!, userId: _session!.userId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked as received')));
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _markCompleted(CaseDTO c) async {
    if (c.id == null) return;
    final diagnosisCtrl = TextEditingController(text: c.diagnosis ?? '');
    final treatmentCtrl = TextEditingController(text: c.treatment ?? '');
    final resolutionCtrl = TextEditingController(text: c.resolution ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete case'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: diagnosisCtrl, decoration: const InputDecoration(labelText: 'Diagnosis *')),
              const SizedBox(height: 12),
              TextField(controller: treatmentCtrl, decoration: const InputDecoration(labelText: 'Treatment *'), maxLines: 3),
              const SizedBox(height: 12),
              TextField(controller: resolutionCtrl, decoration: const InputDecoration(labelText: 'Resolution / Outcome'), maxLines: 2),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok != true) return;
    final diagnosis = diagnosisCtrl.text.trim();
    final treatment = treatmentCtrl.text.trim();
    if (diagnosis.isEmpty || treatment.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Diagnosis and treatment are required')));
      return;
    }
    try {
      await _client().markCaseAsCompleted(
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
          resolution: resolutionCtrl.text.trim().isEmpty ? null : resolutionCtrl.text.trim(),
          veterinarianId: _session!.userId,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case marked completed')));
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _escalate(CaseDTO c) async {
    if (c.id == null) return;
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Escalate case'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Reason for escalation', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Escalate')),
        ],
      ),
    );
    if (ok != true) return;
    final reason = reasonCtrl.text.trim();
    if (reason.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Escalation reason is required')));
      return;
    }
    try {
      await _client().escalateCase(c.id!, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case escalated')));
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _delete(CaseDTO c) async {
    if (c.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete case?'),
        content: const Text('This will permanently remove the case.'),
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
      await _client().deleteCase(c.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case deleted')));
      if (context.canPop()) context.pop();
    } catch (e) {
      _showError(e);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  bool _canMarkReceived(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'ESCALATED';
  }

  bool _canMarkCompleted(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'OPEN' || s == 'ASSIGNED' || s == 'RECEIVED' || s == 'IN_PROGRESS' || s == 'ESCALATED';
  }

  bool _canEscalate(String? status) {
    final s = (status ?? '').toUpperCase();
    return s == 'RECEIVED' || s == 'IN_PROGRESS';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Case #${widget.caseId}'),
        actions: [
          if (_case != null)
            IconButton(
              tooltip: 'Delete case',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(_case!),
            ),
        ],
      ),
      drawer: const AppDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading case...');
    if (_error != null) return ErrorView(message: 'Could not load case.\n$_error', onRetry: _load);
    final c = _case!;
    final status = (c.status ?? 'UNKNOWN').toUpperCase();
    final isEscalated = status == 'ESCALATED';
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(c.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Farmer: ${c.farmerName ?? '—'} • Animal: ${c.animalName ?? c.animalType ?? '—'}'),
          const SizedBox(height: 4),
          Text('Status: $status • Severity: ${c.severityDisplay} • Type: ${c.caseType}'),
          if (isEscalated) ...[
            const SizedBox(height: 8),
            const Chip(avatar: Icon(Icons.north_outlined, size: 18), label: Text('Escalated case')),
          ],
          const SizedBox(height: 16),
          Text(c.description, style: Theme.of(context).textTheme.bodyMedium),
          if ((c.diagnosis ?? '').isNotEmpty || (c.treatment ?? '').isNotEmpty || (c.resolution ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            _section('Clinical notes'),
            if ((c.diagnosis ?? '').isNotEmpty) _kv('Diagnosis', c.diagnosis!),
            if ((c.treatment ?? '').isNotEmpty) _kv('Treatment', c.treatment!),
            if ((c.resolution ?? '').isNotEmpty) _kv('Resolution', c.resolution!),
          ],
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: _canMarkReceived(c.status) ? () => _markReceived(c) : null,
                child: const Text('Mark received'),
              ),
              FilledButton(
                onPressed: _canMarkCompleted(c.status) ? () => _markCompleted(c) : null,
                child: const Text('Mark completed'),
              ),
              OutlinedButton.icon(
                onPressed: _canEscalate(c.status) ? () => _escalate(c) : null,
                icon: const Icon(Icons.north_outlined, size: 18),
                label: const Text('Escalate'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _section('Animal health records'),
          if (_records.isEmpty)
            const Text('No health records for this animal.', style: TextStyle(color: AppColors.textMuted))
          else
            ..._records.map((r) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.monitor_heart_outlined, color: AppColors.primary),
                    title: Text(r.recordType.isEmpty ? 'Record' : r.recordType),
                    subtitle: Text(
                      [
                        if (r.diagnosis.isNotEmpty) 'Diagnosis: ${r.diagnosis}',
                        if (r.treatment.isNotEmpty) 'Treatment: ${r.treatment}',
                        if (r.description.isNotEmpty) r.description,
                      ].join('\n'),
                    ),
                    isThreeLine: true,
                  ),
                )),
          const SizedBox(height: 24),
          _section('Case media'),
          if (_media.isEmpty)
            const Text('No media uploaded for this case.', style: TextStyle(color: AppColors.textMuted))
          else
            ..._media.map((m) {
              final url = _mediaUrl(m.fileUrl);
              if (_isImage(url)) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GestureDetector(
                    onTap: () => _openUrl(url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        url,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) => const ListTile(
                          leading: Icon(Icons.broken_image_outlined),
                          title: Text('Image unavailable'),
                        ),
                      ),
                    ),
                  ),
                );
              }
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(m.fileUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => _openUrl(url)),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: RichText(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style,
            children: [
              TextSpan(text: '$k: ', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: v),
            ],
          ),
        ),
      );
}
