import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';

class CahwCaseDetailScreen extends StatefulWidget {
  final String orderId;

  const CahwCaseDetailScreen({super.key, required this.orderId});

  @override
  State<CahwCaseDetailScreen> createState() => _CahwCaseDetailScreenState();
}

class _CahwCaseDetailScreenState extends State<CahwCaseDetailScreen> {
  bool _isAccepted = false;
  bool _loading = true;
  bool _escalating = false;
  String? _error;
  CaseDTO? _caseData;
  String? _farmerPhone;
  final _treatmentKey = GlobalKey<FormState>();
  final _diagnosisCtrl = TextEditingController();
  final _medsCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCase();
  }

  Future<void> _loadCase() async {
    final caseId = int.tryParse(widget.orderId);
    if (caseId == null) {
      setState(() {
        _error = 'Invalid case ID';
        _loading = false;
      });
      return;
    }
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final data = await client.getCaseById(caseId);
      if (!mounted) return;
      setState(() {
        _caseData = data;
        final s = (data.status ?? '').toUpperCase();
        _isAccepted = s == 'IN_PROGRESS' || s == 'RECEIVED' || s == 'ASSIGNED';
        _loading = false;
      });
      try {
        final farmer = await client.getUserById(data.farmerId);
        if (!mounted) return;
        setState(() => _farmerPhone = farmer.phone);
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _diagnosisCtrl.dispose();
    _medsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitTreatment() async {
    if (!_treatmentKey.currentState!.validate()) return;
    final session = await SessionStore().get();
    if (session == null || _caseData == null || _caseData!.id == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    if (!mounted) return;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
    try {
      await client.logTreatment(
        animalId: _caseData!.animalId,
        cahwId: session.userId,
        diagnosis: _diagnosisCtrl.text.trim(),
        drugBatchNumber: _medsCtrl.text.trim(),
        dosage: 1.0,
      );
      final completed = CaseDTO(
        id: _caseData!.id,
        farmerId: _caseData!.farmerId,
        animalId: _caseData!.animalId,
        title: _caseData!.title,
        description: _caseData!.description,
        caseType: _caseData!.caseType,
        severity: _caseData!.severity,
        status: 'COMPLETED',
        diagnosis: _diagnosisCtrl.text.trim(),
        treatment: _medsCtrl.text.trim(),
      );
      await client.markCaseAsCompleted(_caseData!.id!, completed);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      return;
    }
    
    if (!mounted) return;
    Navigator.of(context).pop();
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Treatment recorded successfully. Payment requested.'),
        backgroundColor: AppColors.primary,
      )
    );
    
    Navigator.of(context).pop();
  }

  Future<void> _acceptCase() async {
    if (_caseData?.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final data = await client.markCaseAsReceived(_caseData!.id!, userId: session.userId);
      if (!mounted) return;
      setState(() {
        _caseData = data;
        _isAccepted = true;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _contactFarmer() async {
    final phone = _farmerPhone?.trim();
    if (phone == null || phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Farmer phone is not available.')));
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await canLaunchUrl(uri)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open phone dialer.')));
      return;
    }
    await launchUrl(uri);
  }

  Future<void> _escalateCase() async {
    final c = _caseData;
    if (c?.id == null || _escalating) return;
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
            labelText: 'Reason for escalation',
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

    setState(() => _escalating = true);
    try {
      final session = await SessionStore().get();
      if (session == null) return;
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final updated = await client.escalateCase(c!.id!, reason);
      if (!mounted) return;
      setState(() => _caseData = updated);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Case escalated successfully.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _escalating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingView(label: 'Loading case details...'));
    }
    if (_error != null) {
      return Scaffold(body: ErrorView(message: _error!, onRetry: _loadCase));
    }
    final current = _caseData;
    if (current == null) {
      return const Scaffold(body: EmptyView(message: 'Case not found.'));
    }
    final currentStatus = (current.status ?? 'OPEN').toUpperCase();
    final isEscalated = currentStatus == 'ESCALATED';

    return Scaffold(
      appBar: AppBar(title: Text('Case Details #${current.id ?? widget.orderId}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(current.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.destructive.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('URGENT', style: TextStyle(color: AppColors.destructive, fontSize: 12, fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    const Divider(height: 32),
                    _InfoRow('Farmer Name', current.farmerName ?? 'Unknown'),
                    const SizedBox(height: 8),
                    _InfoRow('Symptoms', current.description),
                    const SizedBox(height: 8),
                    _InfoRow('Case Type', current.caseType),
                    const SizedBox(height: 8),
                    _InfoRow('Status', currentStatus),
                    if (isEscalated) ...[
                      const SizedBox(height: 10),
                      const Chip(
                        avatar: Icon(Icons.north_outlined, size: 18),
                        label: Text('Escalated'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            if (!_isAccepted) ...[
              // Action Buttons for Pre-accept
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                      onPressed: _acceptCase,
                      child: const Text('Mark Received'),
                    ),
                  ),
                ],
              )
            ] else ...[
               Row(
                 children: [
                   Expanded(
                     child: OutlinedButton.icon(
                       onPressed: _contactFarmer,
                       icon: const Icon(Icons.call_outlined),
                       label: const Text('Contact Farmer'),
                     ),
                   ),
                   const SizedBox(width: 12),
                   Expanded(
                     child: OutlinedButton.icon(
                       onPressed: (_escalating || isEscalated) ? null : _escalateCase,
                       icon: const Icon(Icons.north_outlined),
                       label: Text(isEscalated ? 'Escalated' : 'Escalate'),
                     ),
                   ),
                   const SizedBox(width: 12),
                   Expanded(
                     child: OutlinedButton.icon(
                       onPressed: () => context.push('/cahw/messages'),
                       icon: const Icon(Icons.message_outlined),
                       label: const Text('Message'),
                     ),
                   ),
                 ],
               ),
               const SizedBox(height: 16),
               // Treatment Form once accepted
               Text('Treatment Form', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
               const SizedBox(height: 12),
               Card(
                 child: Padding(
                   padding: const EdgeInsets.all(16),
                   child: Form(
                     key: _treatmentKey,
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.stretch,
                       children: [
                         TextFormField(
                           controller: _diagnosisCtrl,
                           decoration: const InputDecoration(labelText: 'Final Diagnosis / Clinical Observations'),
                           validator: (v) => v!.isEmpty ? 'Required' : null,
                           maxLines: 2,
                         ),
                         const SizedBox(height: 16),
                         TextFormField(
                           controller: _medsCtrl,
                           decoration: const InputDecoration(labelText: 'Medications Administered (with Dosage)'),
                           validator: (v) => v!.isEmpty ? 'Required' : null,
                           maxLines: 2,
                         ),
                         const SizedBox(height: 24),
                         FilledButton(
                           onPressed: _submitTreatment,
                           child: const Text('Complete Case & Request Payment'),
                         )
                       ],
                     ),
                   ),
                 ),
               )
            ]
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
      ],
    );
  }
}
