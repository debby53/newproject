import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

const Map<String, String> _kActivityTypes = {
  'escalated-case': 'Escalated Case',
  'vaccination': 'Vaccination',
  'health-checkup': 'Health Checkup',
  'treatment': 'Treatment',
  'prevention': 'Prevention',
};

class VetTreatmentPlansScreen extends StatefulWidget {
  const VetTreatmentPlansScreen({super.key});

  @override
  State<VetTreatmentPlansScreen> createState() => _VetTreatmentPlansScreenState();
}

class _VetTreatmentPlansScreenState extends State<VetTreatmentPlansScreen> {
  bool _loading = true;
  String? _error;
  List<TreatmentPlanDTO> _plans = const [];
  List<CaseDTO> _escalatedCases = const [];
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
    try {
      _session ??= await SessionStore().get();
      if (_session == null) {
        setState(() {
          _plans = const [];
          _loading = false;
        });
        return;
      }
      final client = _client();
      final plans = await client.getTreatmentPlansByVet(_session!.userId);
      List<CaseDTO> escalated = const [];
      try {
        final cases = await client.getCasesForVeterinarianDashboard(_session!.userId);
        escalated = cases.where((c) => (c.status ?? '').toUpperCase() == 'ESCALATED').toList();
      } catch (_) {
        escalated = const [];
      }
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _escalatedCases = escalated;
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

  Future<void> _openForm({TreatmentPlanDTO? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PlanForm(
        existing: existing,
        veterinarianId: _session!.userId,
        escalatedCases: _escalatedCases,
        client: _client(),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _delete(TreatmentPlanDTO plan) async {
    if (plan.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete treatment plan?'),
        content: Text('This will permanently remove the "${plan.treatment}" plan.'),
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
      await _client().deleteTreatmentPlan(plan.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Treatment plan removed')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Treatment Plans')),
      drawer: const AppDrawer(),
      floatingActionButton: _loading || _error != null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('New Plan'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading treatment plans...');
    if (_error != null) return ErrorView(message: 'Unable to load treatment plans.\n$_error', onRetry: _load);
    if (_plans.isEmpty) return const EmptyView(message: 'No treatment plans yet. Tap "New Plan" to create one.');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _plans.length,
        itemBuilder: (context, index) {
          final plan = _plans[index];
          final progress = (plan.compliance / 100).clamp(0, 1).toDouble();
          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(plan.treatment, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                      Chip(label: Text('${plan.duration} days'), backgroundColor: AppColors.secondary.withValues(alpha: 0.1)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if ((plan.activityType ?? '').isNotEmpty)
                        Chip(
                          label: Text(_kActivityTypes[plan.activityType] ?? plan.activityType!),
                          visualDensity: VisualDensity.compact,
                        ),
                      Chip(label: Text(plan.status), visualDensity: VisualDensity.compact),
                      if (plan.caseId != null) Chip(label: Text('Case #${plan.caseId}'), visualDensity: VisualDensity.compact),
                    ],
                  ),
                  if ((plan.startDate ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Starts: ${plan.startDate!.split('T').first}', style: const TextStyle(color: AppColors.textMuted)),
                    ),
                  if (plan.notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(plan.notes),
                  ],
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: progress, backgroundColor: AppColors.border, color: AppColors.primary),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${plan.compliance}% compliant', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: () => _openForm(existing: plan),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.destructive),
                            onPressed: () => _delete(plan),
                          ),
                        ],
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
  }
}

class _PlanForm extends StatefulWidget {
  const _PlanForm({
    required this.existing,
    required this.veterinarianId,
    required this.escalatedCases,
    required this.client,
  });

  final TreatmentPlanDTO? existing;
  final int veterinarianId;
  final List<CaseDTO> escalatedCases;
  final ApiClient client;

  @override
  State<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<_PlanForm> {
  final _formKey = GlobalKey<FormState>();
  late String _activityType;
  late final TextEditingController _treatment;
  late final TextEditingController _notes;
  late final TextEditingController _duration;
  late DateTime _startDate;
  int? _caseId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _activityType = e?.activityType ?? 'treatment';
    _treatment = TextEditingController(text: e?.treatment ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _duration = TextEditingController(text: (e?.duration ?? 7).toString());
    _startDate = (e?.startDate != null && e!.startDate!.isNotEmpty)
        ? (DateTime.tryParse(e.startDate!) ?? DateTime.now())
        : DateTime.now();
    _caseId = e?.caseId;
  }

  @override
  void dispose() {
    _treatment.dispose();
    _notes.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_activityType == 'escalated-case' && _caseId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select an escalated case to link.')));
      return;
    }
    setState(() => _saving = true);
    final duration = int.tryParse(_duration.text.trim()) ?? 7;
    final payload = TreatmentPlanDTO(
      id: widget.existing?.id,
      caseId: _activityType == 'escalated-case' ? _caseId : null,
      veterinarianId: widget.veterinarianId,
      treatment: _treatment.text.trim(),
      notes: _notes.text.trim(),
      duration: duration,
      compliance: widget.existing?.compliance ?? 100,
      status: widget.existing?.status ?? 'ACTIVE',
      activityType: _activityType,
      startDate: _startDate.toIso8601String(),
      endDate: _startDate.add(Duration(days: duration)).toIso8601String(),
    );
    try {
      if (widget.existing?.id != null) {
        await widget.client.updateTreatmentPlan(widget.existing!.id!, payload);
      } else {
        await widget.client.createTreatmentPlan(payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing?.id != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEditing ? 'Edit Treatment Plan' : 'New Treatment Plan',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _activityType,
                  decoration: const InputDecoration(labelText: 'Activity Type', border: OutlineInputBorder()),
                  items: _kActivityTypes.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => _activityType = v ?? _activityType),
                ),
                const SizedBox(height: 12),
                if (_activityType == 'escalated-case') ...[
                  DropdownButtonFormField<int>(
                    initialValue: _caseId,
                    decoration: const InputDecoration(labelText: 'Escalated Case', border: OutlineInputBorder()),
                    items: widget.escalatedCases
                        .where((c) => c.id != null)
                        .map((c) => DropdownMenuItem(value: c.id, child: Text('#${c.id} • ${c.title}')))
                        .toList(),
                    onChanged: (v) => setState(() => _caseId = v),
                  ),
                  if (widget.escalatedCases.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('No escalated cases available.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                    ),
                  const SizedBox(height: 12),
                ],
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _startDate,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _startDate = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Start Date', border: OutlineInputBorder()),
                    child: Text('${_startDate.year}-${_startDate.month.toString().padLeft(2, '0')}-${_startDate.day.toString().padLeft(2, '0')}'),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _treatment,
                  decoration: const InputDecoration(labelText: 'Treatment *', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Duration (days)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Notes', border: OutlineInputBorder(), alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isEditing ? 'Save Changes' : 'Create Plan'),
                ),
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
