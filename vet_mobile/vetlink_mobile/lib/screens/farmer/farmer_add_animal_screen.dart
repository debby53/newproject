import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';

class FarmerAddAnimalScreen extends StatefulWidget {
  const FarmerAddAnimalScreen({super.key});

  @override
  State<FarmerAddAnimalScreen> createState() => _FarmerAddAnimalScreenState();
}

class _FarmerAddAnimalScreenState extends State<FarmerAddAnimalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _breedController = TextEditingController();
  final _dobController = TextEditingController();
  final _weightController = TextEditingController();
  final _pastMedicalHistoryController = TextEditingController();
  final _notesController = TextEditingController();

  String? _type;
  String _gender = '';
  String _healthStatus = 'healthy';
  String _vaccinated = 'yes';
  final Map<String, String> _specificFields = <String, String>{};

  bool _saving = false;

  int _calculateAgeFromDob(String dobText) {
    if (dobText.trim().isEmpty) return 0;
    try {
      final dob = DateTime.parse(dobText.trim());
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final birthDate = DateTime(dob.year, dob.month, dob.day);
      if (birthDate.isAfter(today)) {
        return -1;
      }
      var age = now.year - dob.year;
      final monthDiff = now.month - dob.month;
      if (monthDiff < 0 || (monthDiff == 0 && now.day < dob.day)) {
        age -= 1;
      }
      return age < 0 ? 0 : age;
    } catch (_) {
      return 0;
    }
  }

  String? _validateDob(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    try {
      final dob = DateTime.parse(trimmed);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final birthDate = DateTime(dob.year, dob.month, dob.day);
      if (birthDate.isAfter(today)) {
        return 'Date of birth cannot be in the future';
      }
    } catch (_) {
      return 'Enter a valid date (YYYY-MM-DD)';
    }
    return null;
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final initial = _dobController.text.trim().isNotEmpty
        ? DateTime.tryParse(_dobController.text.trim()) ?? now
        : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) {
      final formatted =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() => _dobController.text = formatted);
    }
  }

  void _resetSpecificFields() {
    _specificFields.clear();
  }

  List<DropdownMenuItem<String>> _animalTypeItems() {
    const types = <String, String>{
      'dairy-cow': 'Dairy Cow',
      'beef-cattle': 'Beef Cattle',
      'goat': 'Goat',
      'sheep': 'Sheep',
      'pig': 'Pig',
      'chicken': 'Chicken',
      'duck': 'Duck',
      'rabbit': 'Rabbit',
    };
    return types.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList();
  }

  String _nameLabelForType(String type) {
    if (type == 'chicken' || type == 'duck') return 'Flock Name / Batch ID';
    if (type == 'dairy-cow' || type == 'beef-cattle') return 'Cow Name / Tag ID';
    return 'Animal Name';
  }

  Widget _specificFieldsSection() {
    final t = _type;
    if (t == null || t.isEmpty) return const SizedBox.shrink();

    InputDecoration dec(String label) => InputDecoration(labelText: label);

    Widget fieldText(String key, String label, {TextInputType? keyboardType}) {
      return TextFormField(
        initialValue: _specificFields[key] ?? '',
        keyboardType: keyboardType,
        decoration: dec(label),
        onChanged: (v) => _specificFields[key] = v,
      );
    }

    Widget fieldSelect(String key, String label, List<DropdownMenuItem<String>> items) {
      return DropdownButtonFormField<String>(
        key: ValueKey('$key-${_specificFields[key] ?? ''}'),
        initialValue: (_specificFields[key]?.isNotEmpty ?? false) ? _specificFields[key] : null,
        decoration: dec(label),
        items: items,
        onChanged: (v) => setState(() => _specificFields[key] = (v ?? '')),
      );
    }

    if (t == 'dairy-cow') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text('Dairy Information', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          fieldSelect(
            'lactationStage',
            'Lactation Stage',
            const [
              DropdownMenuItem(value: 'lactating', child: Text('Lactating')),
              DropdownMenuItem(value: 'dry', child: Text('Dry')),
              DropdownMenuItem(value: 'heifer', child: Text('Heifer')),
            ],
          ),
          const SizedBox(height: 12),
          fieldText('dailyMilk', 'Daily Milk (L)', keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        ],
      );
    }

    if (t == 'beef-cattle') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text('Beef Information', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          fieldSelect(
            'purpose',
            'Purpose',
            const [
              DropdownMenuItem(value: 'meat', child: Text('Meat')),
              DropdownMenuItem(value: 'breeding', child: Text('Breeding')),
              DropdownMenuItem(value: 'draft', child: Text('Draft')),
            ],
          ),
        ],
      );
    }

    if (t == 'chicken' || t == 'duck') {
      final prod = _specificFields['productionType'] ?? '';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text('Poultry Details', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          fieldSelect(
            'productionType',
            'Production Type',
            const [
              DropdownMenuItem(value: 'layer', child: Text('Layer (Eggs)')),
              DropdownMenuItem(value: 'broiler', child: Text('Broiler (Meat)')),
              DropdownMenuItem(value: 'dual', child: Text('Dual Purpose')),
            ],
          ),
          if (prod != 'broiler') ...[
            const SizedBox(height: 12),
            fieldText('dailyEggs', 'Daily Eggs', keyboardType: TextInputType.number),
          ],
        ],
      );
    }

    if (t == 'goat' || t == 'sheep') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text('Small Ruminant Details', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          fieldSelect(
            'purpose',
            'Primary Purpose',
            const [
              DropdownMenuItem(value: 'meat', child: Text('Meat')),
              DropdownMenuItem(value: 'milk', child: Text('Milk')),
              DropdownMenuItem(value: 'wool', child: Text('Wool/Fiber')),
              DropdownMenuItem(value: 'breeding', child: Text('Breeding')),
            ],
          ),
        ],
      );
    }

    if (t == 'pig') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text('Swine Details', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          fieldSelect(
            'category',
            'Category',
            const [
              DropdownMenuItem(value: 'piglet', child: Text('Piglet')),
              DropdownMenuItem(value: 'weaner', child: Text('Weaner')),
              DropdownMenuItem(value: 'fattener', child: Text('Fattener')),
              DropdownMenuItem(value: 'sow', child: Text('Sow (Breeding Female)')),
              DropdownMenuItem(value: 'boar', child: Text('Boar (Breeding Male)')),
            ],
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final session = await SessionStore().get();
    if (session == null) return;
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final created = await client.createAnimal(
        AnimalDTO(
          name: _nameController.text.trim(),
          type: (_type ?? '').trim(),
          breed: _breedController.text.trim(),
          age: _calculateAgeFromDob(_dobController.text),
          gender: _gender.trim(),
          farmerId: session.userId,
          healthStatus: _healthStatus,
          weight: double.tryParse(_weightController.text.trim()),
          specificAttributes: _specificFields.isEmpty ? null : jsonEncode(_specificFields),
        ),
      );

      final history = _pastMedicalHistoryController.text.trim();
      final notes = _notesController.text.trim();
      if ((history.isNotEmpty || notes.isNotEmpty) && created.id != null) {
        try {
          await client.createHealthRecord(
            HealthRecordDTO(
              animalId: created.id!,
              recordType: 'Initial Assessment',
              description: notes.isNotEmpty ? notes : 'Initial record created during registration',
              diagnosis: history.isNotEmpty ? history : 'No past history recorded',
              treatment: 'Vaccinated: $_vaccinated',
            ),
          );
        } catch (_) {
          // don't fail the animal creation if health record fails
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
      return;
    }
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Animal added successfully'), backgroundColor: AppColors.primary));
    context.pop();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _breedController.dispose();
    _dobController.dispose();
    _weightController.dispose();
    _pastMedicalHistoryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Animal')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: _type == null ? 'Animal Name' : _nameLabelForType(_type!)),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Animal Type'),
                key: ValueKey('type-${_type ?? ''}'),
                initialValue: _type,
                items: _animalTypeItems(),
                onChanged: (v) => setState(() {
                  _type = v;
                  _resetSpecificFields();
                }),
                validator: (v) => v == null ? 'Required' : null,
              ),
              _specificFieldsSection(),
              const SizedBox(height: 16),
              TextFormField(
                controller: _breedController,
                decoration: const InputDecoration(labelText: 'Breed'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dobController,
                readOnly: true,
                onTap: _pickDateOfBirth,
                decoration: const InputDecoration(
                  labelText: 'Date of Birth',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                validator: _validateDob,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Weight (kg)'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('gender-$_gender'),
                initialValue: _gender.isEmpty ? null : _gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: const [
                  DropdownMenuItem(value: 'female', child: Text('Female')),
                  DropdownMenuItem(value: 'male', child: Text('Male')),
                ],
                onChanged: (v) => setState(() => _gender = v ?? ''),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('health-$_healthStatus'),
                initialValue: _healthStatus,
                decoration: const InputDecoration(labelText: 'Health Status'),
                items: const [
                  DropdownMenuItem(value: 'healthy', child: Text('Healthy')),
                  DropdownMenuItem(value: 'recovering', child: Text('Recovering')),
                  DropdownMenuItem(value: 'under-treatment', child: Text('Under Treatment')),
                  DropdownMenuItem(value: 'at-risk', child: Text('At Risk')),
                ],
                onChanged: (v) => setState(() => _healthStatus = v ?? 'healthy'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey('vaccinated-$_vaccinated'),
                initialValue: _vaccinated,
                decoration: const InputDecoration(labelText: 'Vaccinated?'),
                items: const [
                  DropdownMenuItem(value: 'yes', child: Text('Yes')),
                  DropdownMenuItem(value: 'no', child: Text('No')),
                  DropdownMenuItem(value: 'partial', child: Text('Partially')),
                ],
                onChanged: (v) => setState(() => _vaccinated = v ?? 'yes'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _pastMedicalHistoryController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Past Medical History'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('Add Animal'),
              )
            ],
          ),
        ),
      ),
    );
  }
}
