import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class CahwTreatmentsScreen extends StatefulWidget {
  const CahwTreatmentsScreen({super.key});

  @override
  State<CahwTreatmentsScreen> createState() => _CahwTreatmentsScreenState();
}

class _CahwTreatmentsScreenState extends State<CahwTreatmentsScreen> {
  late Future<List<AnimalDTO>> _animalsFuture;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _animalSearchCtrl = TextEditingController();
  final TextEditingController _diagnosisCtrl = TextEditingController();
  final TextEditingController _batchCtrl = TextEditingController();
  final TextEditingController _dosageCtrl = TextEditingController();
  bool _saving = false;
  AnimalDTO? _selectedAnimal;

  @override
  void initState() {
    super.initState();
    _animalsFuture = _loadAnimals();
  }

  @override
  void dispose() {
    _animalSearchCtrl.dispose();
    _diagnosisCtrl.dispose();
    _batchCtrl.dispose();
    _dosageCtrl.dispose();
    super.dispose();
  }

  Future<List<AnimalDTO>> _loadAnimals() async {
    final session = await SessionStore().get();
    if (session == null) return <AnimalDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    final cases = await client.getCasesByCAHWLocation(session.userId);
    final ids = <int>{};
    final out = <AnimalDTO>[];
    for (final c in cases) {
      if (ids.contains(c.animalId)) continue;
      ids.add(c.animalId);
      try {
        final a = await client.getAnimalById(c.animalId);
        out.add(a);
      } catch (_) {}
    }
    return out;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAnimal?.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an animal.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final session = await SessionStore().get();
      if (session == null) return;
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final msg = await client.logTreatment(
        animalId: _selectedAnimal!.id!,
        cahwId: session.userId,
        diagnosis: _diagnosisCtrl.text.trim(),
        drugBatchNumber: _batchCtrl.text.trim(),
        dosage: double.tryParse(_dosageCtrl.text.trim()) ?? 0,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      _formKey.currentState?.reset();
      _animalSearchCtrl.clear();
      _diagnosisCtrl.clear();
      _batchCtrl.clear();
      _dosageCtrl.clear();
      setState(() => _selectedAnimal = null);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log Treatment')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<AnimalDTO>>(
        future: _animalsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading animals...');
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Failed to load animals.\n${snapshot.error}',
              onRetry: () => setState(() => _animalsFuture = _loadAnimals()),
            );
          }
          final animals = snapshot.data ?? <AnimalDTO>[];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Record treatment details for animal care tracking.', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 16),
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Autocomplete<AnimalDTO>(
                      optionsBuilder: (textEditingValue) {
                        final q = textEditingValue.text.toLowerCase().trim();
                        if (q.isEmpty) return animals;
                        return animals.where((a) {
                          final id = (a.id ?? 0).toString();
                          return a.name.toLowerCase().contains(q) || a.type.toLowerCase().contains(q) || id.contains(q);
                        });
                      },
                      displayStringForOption: (a) => '${a.name} (${a.type})',
                      onSelected: (a) {
                        _selectedAnimal = a;
                        _animalSearchCtrl.text = '${a.name} (${a.type})';
                      },
                      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                        controller.text = _animalSearchCtrl.text;
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: const InputDecoration(labelText: 'Select animal', border: OutlineInputBorder()),
                          validator: (_) => _selectedAnimal == null ? 'Please select an animal' : null,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _diagnosisCtrl,
                      decoration: const InputDecoration(labelText: 'Diagnosis', border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Diagnosis is required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _batchCtrl,
                      decoration: const InputDecoration(labelText: 'Drug batch number', border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Batch number is required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _dosageCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Dosage (ml)', border: OutlineInputBorder()),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (n == null || n <= 0) return 'Enter valid dosage';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _submit,
                        icon: const Icon(Icons.check),
                        label: Text(_saving ? 'Saving...' : 'Record Treatment'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

