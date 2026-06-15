import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';

class VetTreatmentPlansScreen extends StatefulWidget {
  const VetTreatmentPlansScreen({super.key});

  @override
  State<VetTreatmentPlansScreen> createState() => _VetTreatmentPlansScreenState();
}

class _VetTreatmentPlansScreenState extends State<VetTreatmentPlansScreen> {
  late Future<List<TreatmentPlanDTO>> _plansFuture;

  @override
  void initState() {
    super.initState();
    _plansFuture = _loadPlans();
  }

  Future<List<TreatmentPlanDTO>> _loadPlans() async {
    final session = await SessionStore().get();
    if (session == null) return <TreatmentPlanDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getTreatmentPlansByVet(session.userId);
  }

  Future<void> _createPlan() async {
    final treatmentController = TextEditingController();
    final notesController = TextEditingController();
    final durationController = TextEditingController(text: '7');
    final caseIdController = TextEditingController();
    final session = await SessionStore().get();
    if (session == null || !mounted) return;

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Treatment Plan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: caseIdController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Case ID (optional)')),
              TextField(controller: treatmentController, decoration: const InputDecoration(labelText: 'Treatment')),
              TextField(controller: notesController, decoration: const InputDecoration(labelText: 'Notes')),
              TextField(controller: durationController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (days)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
        ],
      ),
    );

    if (shouldSubmit != true) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    await client.createTreatmentPlan(
      TreatmentPlanDTO(
        caseId: int.tryParse(caseIdController.text.trim()),
        veterinarianId: session.userId,
        treatment: treatmentController.text.trim(),
        notes: notesController.text.trim(),
        duration: int.tryParse(durationController.text.trim()) ?? 7,
        compliance: 0,
        status: 'ACTIVE',
      ),
    );
    if (!mounted) return;
    setState(() {
      _plansFuture = _loadPlans();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Active Treatment Plans')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createPlan,
        icon: const Icon(Icons.add),
        label: const Text('New Plan'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<TreatmentPlanDTO>>(
        future: _plansFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Unable to load treatment plans.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.destructive),
              ),
            );
          }
          final plans = snapshot.data ?? <TreatmentPlanDTO>[];
          if (plans.isEmpty) {
            return const Center(
              child: Text('No active treatment plans.', style: TextStyle(color: AppColors.textMuted)),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: plans.length,
            itemBuilder: (context, index) {
              final plan = plans[index];
              final progress = (plan.compliance / 100).clamp(0, 1).toDouble();
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(plan.treatment, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                          Chip(label: Text('${plan.duration} days'), backgroundColor: AppColors.secondary.withValues(alpha: 0.1)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Case: ${plan.caseId ?? 'N/A'} | Status: ${plan.status}', style: const TextStyle(color: AppColors.textMuted)),
                      const SizedBox(height: 8),
                      Text(plan.notes),
                      const SizedBox(height: 16),
                      LinearProgressIndicator(value: progress, backgroundColor: AppColors.border, color: AppColors.primary),
                      const SizedBox(height: 8),
                      Text('${plan.compliance}% compliant', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
