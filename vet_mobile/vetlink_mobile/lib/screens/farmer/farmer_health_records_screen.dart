import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';

class FarmerHealthRecordsScreen extends StatefulWidget {
  const FarmerHealthRecordsScreen({super.key});

  @override
  State<FarmerHealthRecordsScreen> createState() => _FarmerHealthRecordsScreenState();
}

class _FarmerHealthRecordsScreenState extends State<FarmerHealthRecordsScreen> {
  bool _loading = true;
  String? _error;
  List<AnimalDTO> _animals = <AnimalDTO>[];
  AnimalDTO? _selectedAnimal;
  List<HealthRecordDTO> _records = <HealthRecordDTO>[];

  @override
  void initState() {
    super.initState();
    _loadAnimalsAndRecords();
  }

  Future<void> _loadAnimalsAndRecords() async {
    final session = await SessionStore().get();
    if (session == null) {
      setState(() {
        _error = 'Session not found. Please login again.';
        _loading = false;
      });
      return;
    }

    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final animals = await client.getAnimalsByFarmer(session.userId);
      final selected = animals.isNotEmpty ? animals.first : null;
      List<HealthRecordDTO> records = <HealthRecordDTO>[];
      if (selected != null && selected.id != null) {
        records = await client.getHealthRecordsByAnimal(selected.id!);
      }
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _selectedAnimal = selected;
        _records = records;
        _error = null;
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

  Future<void> _onSelectAnimal(AnimalDTO? animal) async {
    if (animal == null || animal.id == null) return;
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    setState(() => _loading = true);
    try {
      final records = await client.getHealthRecordsByAnimal(animal.id!);
      if (!mounted) return;
      setState(() {
        _selectedAnimal = animal;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Health Records')),
      drawer: const AppDrawer(),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.destructive),
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: DropdownButtonFormField<AnimalDTO>(
                        initialValue: _selectedAnimal,
                        decoration: const InputDecoration(
                          labelText: 'Choose animal',
                          border: OutlineInputBorder(),
                        ),
                        items: _animals
                            .map(
                              (animal) => DropdownMenuItem<AnimalDTO>(
                                value: animal,
                                child: Text('${animal.name} (${animal.type})'),
                              ),
                            )
                            .toList(),
                        onChanged: _onSelectAnimal,
                      ),
                    ),
                    Expanded(
                      child: _records.isEmpty
                          ? const Center(
                              child: Text(
                                'No health records found for this animal.',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              itemCount: _records.length,
                              itemBuilder: (context, index) {
                                final record = _records[index];
                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor: Color(0xFFEAFBF3),
                                      child: Icon(Icons.medical_information, color: AppColors.primary),
                                    ),
                                    title: Text(
                                      record.recordType.isEmpty ? 'General Record' : record.recordType,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    subtitle: Text(
                                      'Diagnosis: ${record.diagnosis}\nTreatment: ${record.treatment}',
                                    ),
                                    isThreeLine: true,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }
}
