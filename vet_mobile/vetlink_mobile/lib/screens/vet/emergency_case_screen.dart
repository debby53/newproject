import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';

class EmergencyCaseScreen extends StatefulWidget {
  const EmergencyCaseScreen({super.key});

  @override
  State<EmergencyCaseScreen> createState() => _EmergencyCaseScreenState();
}

class _EmergencyCaseScreenState extends State<EmergencyCaseScreen> {
  bool _isResponding = false;
  bool _isAccepted = false;
  bool _loading = true;
  String? _error;
  CaseDTO? _caseData;

  @override
  void initState() {
    super.initState();
    _loadEmergencyCase();
  }

  Future<void> _loadEmergencyCase() async {
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final cases = await client.getCasesForVeterinarianDashboard(session.userId);
      final urgent = cases.where((c) => c.severity >= 4).toList();
      if (!mounted) return;
      setState(() {
        _caseData = urgent.isNotEmpty ? urgent.first : (cases.isNotEmpty ? cases.first : null);
        _isAccepted = (_caseData?.status ?? '').toUpperCase() == 'IN_PROGRESS';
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

  Future<void> _respondToEmergency() async {
    if (_caseData?.id == null) return;
    setState(() => _isResponding = true);
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final updated = await client.markCaseAsReceived(_caseData!.id!, userId: session.userId);
      if (!mounted) return;
      setState(() {
        _caseData = updated;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isResponding = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      return;
    }
    
    if (!mounted) return;
    
    setState(() {
      _isResponding = false;
      _isAccepted = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency Case Accepted. Navigating to Farm...'),
        backgroundColor: AppColors.primary,
      )
    );
  }

  Future<void> _markResolved() async {
    if (_caseData?.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final completed = CaseDTO(
        id: _caseData!.id,
        farmerId: _caseData!.farmerId,
        animalId: _caseData!.animalId,
        title: _caseData!.title,
        description: _caseData!.description,
        caseType: _caseData!.caseType,
        severity: _caseData!.severity,
        status: 'COMPLETED',
      );
      await client.markCaseAsCompleted(_caseData!.id!, completed);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency resolved.'),
        backgroundColor: AppColors.primary,
      )
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: LoadingView(label: 'Loading emergency case...'));
    }
    if (_error != null) {
      return Scaffold(body: ErrorView(message: _error!, onRetry: _loadEmergencyCase));
    }
    if (_caseData == null) {
      return const Scaffold(body: EmptyView(message: 'No emergency case available.'));
    }

    return Scaffold(
      appBar: AppBar(title: Text('Emergency Case #${_caseData!.id ?? '-'}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.destructive.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.destructive, width: 2),
              ),
              child: Column(
                children: [
                  const Icon(Icons.warning, color: AppColors.destructive, size: 48),
                  const SizedBox(height: 8),
                  const Text('CRITICAL EMERGENCY', style: TextStyle(color: AppColors.destructive, fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(height: 16),
                  Text(_caseData!.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Location Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textMuted)),
                    Divider(),
                    SizedBox(height: 8),
                    Text('Severity: ${_caseData!.severityDisplay}'),
                    SizedBox(height: 4),
                    Text('Status: ${_caseData!.status ?? 'OPEN'}'),
                    SizedBox(height: 4),
                    Text('Farmer: ${_caseData!.farmerName ?? 'Unknown'}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
             if (!_isAccepted) ...[
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.destructive,
                    padding: const EdgeInsets.symmetric(vertical: 18)
                  ),
                  onPressed: _isResponding ? null : _respondToEmergency,
                  child: _isResponding 
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('RESPOND IMMEDIATELY', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Forward to Next Available Vet'),
                ),
             ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      const Icon(Icons.check_circle, color: AppColors.primary, size: 48),
                      const SizedBox(height: 8),
                      const Text('You are the responder for this case.', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _markResolved,
                        child: const Text('Mark Case as Resolved')
                      )
                    ],
                  ),
                )
             ]
          ],
        ),
      )
    );
  }
}
