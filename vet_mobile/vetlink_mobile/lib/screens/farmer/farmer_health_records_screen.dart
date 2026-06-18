import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

const List<String> _kRecordTypes = ['Checkup', 'Vaccination', 'Treatment', 'Injury', 'Surgery', 'Observation'];

class FarmerHealthRecordsScreen extends StatefulWidget {
  const FarmerHealthRecordsScreen({super.key});

  @override
  State<FarmerHealthRecordsScreen> createState() => _FarmerHealthRecordsScreenState();
}

class _FarmerHealthRecordsScreenState extends State<FarmerHealthRecordsScreen> {
  bool _loading = true;
  String? _error;
  List<AnimalDTO> _animals = const [];
  AnimalDTO? _selectedAnimal;
  List<HealthRecordDTO> _records = const [];
  String _search = '';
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
      if (_session == null) throw Exception('Session not found. Please login again.');
      final client = _client();
      final animals = await client.getAnimalsByFarmer(_session!.userId);
      final selected = _selectedAnimal != null
          ? animals.firstWhere((a) => a.id == _selectedAnimal!.id, orElse: () => animals.isNotEmpty ? animals.first : _selectedAnimal!)
          : (animals.isNotEmpty ? animals.first : null);
      List<HealthRecordDTO> records = const [];
      if (selected?.id != null) {
        records = await client.getHealthRecordsByAnimal(selected!.id!);
      }
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _selectedAnimal = selected;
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

  Future<void> _selectAnimal(AnimalDTO? animal) async {
    if (animal?.id == null) return;
    setState(() {
      _selectedAnimal = animal;
      _loading = true;
    });
    try {
      final records = await _client().getHealthRecordsByAnimal(animal!.id!);
      if (!mounted) return;
      setState(() {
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

  List<HealthRecordDTO> get _filtered {
    if (_search.isEmpty) return _records;
    final q = _search.toLowerCase();
    return _records.where((r) =>
        r.recordType.toLowerCase().contains(q) ||
        r.diagnosis.toLowerCase().contains(q) ||
        r.treatment.toLowerCase().contains(q) ||
        r.description.toLowerCase().contains(q)).toList();
  }

  Future<void> _openForm({HealthRecordDTO? existing}) async {
    if (_selectedAnimal?.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add an animal first.')));
      return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _RecordForm(
        existing: existing,
        animalId: _selectedAnimal!.id!,
        client: _client(),
      ),
    );
    if (saved == true) await _selectAnimal(_selectedAnimal);
  }

  Future<void> _delete(HealthRecordDTO r) async {
    if (r.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete record?'),
        content: const Text('This health record will be permanently removed.'),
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
      await _client().deleteHealthRecord(r.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Record removed')));
      await _selectAnimal(_selectedAnimal);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Health Records')),
      drawer: const AppDrawer(),
      floatingActionButton: _selectedAnimal == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Add Record'),
            ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading health records...');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    if (_animals.isEmpty) return const EmptyView(message: 'No animals yet. Add an animal to track its health records.');
    final filtered = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: DropdownButtonFormField<int>(
            initialValue: _selectedAnimal?.id,
            decoration: const InputDecoration(labelText: 'Choose animal', border: OutlineInputBorder()),
            items: _animals
                .where((a) => a.id != null)
                .map((a) => DropdownMenuItem<int>(value: a.id, child: Text('${a.name} (${a.type})')))
                .toList(),
            onChanged: (id) => _selectAnimal(_animals.firstWhere((a) => a.id == id)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: TextField(
            onChanged: (v) => setState(() => _search = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Search records...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyView(message: 'No health records found for this animal.')
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final r = filtered[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFEAFBF3),
                          child: Icon(Icons.medical_information, color: AppColors.primary),
                        ),
                        title: Text(r.recordType.isEmpty ? 'General Record' : r.recordType,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          if (r.diagnosis.isNotEmpty) 'Diagnosis: ${r.diagnosis}',
                          if (r.treatment.isNotEmpty) 'Treatment: ${r.treatment}',
                          if (r.weight != null) 'Weight: ${formatSeverity(r.weight!)} kg',
                          if (r.description.isNotEmpty) r.description,
                        ].join('\n')),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          onSelected: (a) {
                            if (a == 'edit') _openForm(existing: r);
                            if (a == 'delete') _delete(r);
                          },
                          itemBuilder: (ctx) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _RecordForm extends StatefulWidget {
  const _RecordForm({required this.existing, required this.animalId, required this.client});

  final HealthRecordDTO? existing;
  final int animalId;
  final ApiClient client;

  @override
  State<_RecordForm> createState() => _RecordFormState();
}

class _RecordFormState extends State<_RecordForm> {
  final _formKey = GlobalKey<FormState>();
  late String _recordType;
  late final TextEditingController _diagnosis;
  late final TextEditingController _treatment;
  late final TextEditingController _description;
  late final TextEditingController _weight;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _recordType = _kRecordTypes.contains(e?.recordType) ? e!.recordType : _kRecordTypes.first;
    _diagnosis = TextEditingController(text: e?.diagnosis ?? '');
    _treatment = TextEditingController(text: e?.treatment ?? '');
    _description = TextEditingController(text: e?.description ?? '');
    _weight = TextEditingController(text: e?.weight?.toString() ?? '');
  }

  @override
  void dispose() {
    _diagnosis.dispose();
    _treatment.dispose();
    _description.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final payload = HealthRecordDTO(
      id: widget.existing?.id,
      animalId: widget.animalId,
      recordType: _recordType,
      diagnosis: _diagnosis.text.trim(),
      treatment: _treatment.text.trim(),
      description: _description.text.trim(),
      weight: double.tryParse(_weight.text.trim()),
    );
    try {
      if (widget.existing?.id != null) {
        await widget.client.updateHealthRecord(widget.existing!.id!, payload);
      } else {
        await widget.client.createHealthRecord(payload);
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(isEditing ? 'Edit Health Record' : 'Add Health Record',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _recordType,
                  decoration: const InputDecoration(labelText: 'Record Type', border: OutlineInputBorder()),
                  items: _kRecordTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setState(() => _recordType = v ?? _recordType),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _diagnosis,
                  decoration: const InputDecoration(labelText: 'Diagnosis *', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _treatment,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Treatment', border: OutlineInputBorder(), alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _weight,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Details / Notes', border: OutlineInputBorder(), alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isEditing ? 'Save Changes' : 'Add Record'),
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
