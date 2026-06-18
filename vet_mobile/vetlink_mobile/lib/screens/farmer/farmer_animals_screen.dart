import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../services/api_client.dart';
import '../../models/models.dart';
import '../../services/session_store.dart';

class FarmerAnimalsScreen extends StatefulWidget {
  const FarmerAnimalsScreen({super.key});

  @override
  State<FarmerAnimalsScreen> createState() => _FarmerAnimalsScreenState();
}

class _FarmerAnimalsScreenState extends State<FarmerAnimalsScreen> {
  Future<List<AnimalDTO>> _animalsFuture = Future.value(<AnimalDTO>[]);
  List<AnimalDTO> _allAnimals = [];
  String _searchQuery = '';
  String _filterType = 'all';
  String _filterHealth = 'all';

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  void _loadAnimals() async {
    final session = await SessionStore().get();
    final client = ApiClient(baseUrl: defaultApiBase, token: session?.token);
    setState(() {
      _animalsFuture = client.getAnimalsByFarmer(session?.userId ?? 0).then((animals) {
        _allAnimals = animals;
        return animals;
      });
    });
  }

  String _normalizeHealthStatus(String value) {
    return value.trim().toLowerCase().replaceAll('_', '-');
  }

  Future<void> _viewAnimal(AnimalDTO animal) async {
    await context.push('/farmer/records');
  }

  Future<void> _deleteAnimal(AnimalDTO animal) async {
    if (animal.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete animal?'),
        content: Text('Delete ${animal.name}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.destructive),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final session = await SessionStore().get();
    if (!mounted || session == null) return;

    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.deleteAnimal(animal.id!);
      _loadAnimals();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Animal deleted successfully'), backgroundColor: AppColors.primary),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Map<String, String> _parseSpecificAttributes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
      }
    } catch (_) {}
    return <String, String>{};
  }

  List<Widget> _editSpecificFields(String type, Map<String, String> fields, void Function(VoidCallback) setLocalState) {
    Widget select(String key, String label, List<DropdownMenuItem<String>> items) {
      final current = (fields[key]?.isNotEmpty ?? false) ? fields[key] : null;
      final valid = items.any((i) => i.value == current) ? current : null;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DropdownButtonFormField<String>(
          initialValue: valid,
          decoration: InputDecoration(labelText: label),
          items: items,
          onChanged: (v) => setLocalState(() => fields[key] = v ?? ''),
        ),
      );
    }

    Widget text(String key, String label, {TextInputType? keyboardType}) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextFormField(
          initialValue: fields[key] ?? '',
          keyboardType: keyboardType,
          decoration: InputDecoration(labelText: label),
          onChanged: (v) => fields[key] = v,
        ),
      );
    }

    switch (type) {
      case 'dairy-cow':
        return [
          select('lactationStage', 'Lactation Stage', const [
            DropdownMenuItem(value: 'lactating', child: Text('Lactating')),
            DropdownMenuItem(value: 'dry', child: Text('Dry')),
            DropdownMenuItem(value: 'heifer', child: Text('Heifer')),
          ]),
          text('dailyMilk', 'Daily Milk (L)', keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        ];
      case 'beef-cattle':
        return [
          select('purpose', 'Purpose', const [
            DropdownMenuItem(value: 'meat', child: Text('Meat')),
            DropdownMenuItem(value: 'breeding', child: Text('Breeding')),
            DropdownMenuItem(value: 'draft', child: Text('Draft')),
          ]),
        ];
      case 'chicken':
      case 'duck':
        return [
          select('productionType', 'Production Type', const [
            DropdownMenuItem(value: 'layer', child: Text('Layer (Eggs)')),
            DropdownMenuItem(value: 'broiler', child: Text('Broiler (Meat)')),
            DropdownMenuItem(value: 'dual', child: Text('Dual Purpose')),
          ]),
          if (fields['productionType'] != 'broiler') text('dailyEggs', 'Daily Eggs', keyboardType: TextInputType.number),
        ];
      case 'goat':
      case 'sheep':
        return [
          select('purpose', 'Primary Purpose', const [
            DropdownMenuItem(value: 'meat', child: Text('Meat')),
            DropdownMenuItem(value: 'milk', child: Text('Milk')),
            DropdownMenuItem(value: 'wool', child: Text('Wool/Fiber')),
            DropdownMenuItem(value: 'breeding', child: Text('Breeding')),
          ]),
        ];
      case 'pig':
        return [
          select('category', 'Category', const [
            DropdownMenuItem(value: 'piglet', child: Text('Piglet')),
            DropdownMenuItem(value: 'weaner', child: Text('Weaner')),
            DropdownMenuItem(value: 'fattener', child: Text('Fattener')),
            DropdownMenuItem(value: 'sow', child: Text('Sow (Breeding Female)')),
            DropdownMenuItem(value: 'boar', child: Text('Boar (Breeding Male)')),
          ]),
        ];
      default:
        return const [];
    }
  }

  Future<void> _editAnimal(AnimalDTO animal) async {
    if (animal.id == null) return;
    String name = animal.name;
    String breed = animal.breed;
    String weight = animal.weight?.toString() ?? '';
    String age = animal.age.toString();
    String gender = animal.gender.trim().toLowerCase();
    String healthStatus = _normalizeHealthStatus(animal.healthStatus);
    final specificFields = _parseSpecificAttributes(animal.specificAttributes);

    final updated = await showDialog<AnimalDTO>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) => AlertDialog(
            title: const Text('Edit Animal'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(labelText: 'Name'),
                    onChanged: (v) => name = v,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: breed,
                    decoration: const InputDecoration(labelText: 'Breed'),
                    onChanged: (v) => breed = v,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: age,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Age (years)'),
                    onChanged: (v) => age = v,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                    onChanged: (v) => weight = v,
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: const {'female', 'male'}.contains(gender) ? gender : null,
                    decoration: const InputDecoration(labelText: 'Gender'),
                    items: const [
                      DropdownMenuItem(value: 'female', child: Text('Female')),
                      DropdownMenuItem(value: 'male', child: Text('Male')),
                    ],
                    onChanged: (v) => setLocalState(() => gender = v ?? ''),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: const {'healthy', 'recovering', 'under-treatment', 'at-risk'}.contains(healthStatus)
                        ? healthStatus
                        : 'healthy',
                    decoration: const InputDecoration(labelText: 'Health Status'),
                    items: const [
                      DropdownMenuItem(value: 'healthy', child: Text('Healthy')),
                      DropdownMenuItem(value: 'recovering', child: Text('Recovering')),
                      DropdownMenuItem(value: 'under-treatment', child: Text('Under Treatment')),
                      DropdownMenuItem(value: 'at-risk', child: Text('At Risk')),
                    ],
                    onChanged: (v) => setLocalState(() => healthStatus = v ?? 'healthy'),
                  ),
                  ..._editSpecificFields(animal.type, specificFields, setLocalState),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  final cleaned = Map<String, String>.from(specificFields)..removeWhere((k, v) => v.trim().isEmpty);
                  Navigator.pop(
                    context,
                    AnimalDTO(
                      id: animal.id,
                      name: name.trim().isEmpty ? animal.name : name.trim(),
                      type: animal.type,
                      breed: breed.trim().isEmpty ? animal.breed : breed.trim(),
                      age: int.tryParse(age.trim()) ?? animal.age,
                      gender: gender.trim().isEmpty ? animal.gender : gender.trim(),
                      farmerId: animal.farmerId,
                      healthStatus: healthStatus,
                      weight: double.tryParse(weight.trim()),
                      specificAttributes: cleaned.isEmpty ? null : jsonEncode(cleaned),
                    ),
                  );
                },
                child: const Text('Save'),
              ),
            ],
          ),
        );
      },
    );

    if (updated == null) return;
    final session = await SessionStore().get();
    if (!mounted || session == null) return;
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.updateAnimal(updated.id!, updated);
      _loadAnimals();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Animal updated successfully'), backgroundColor: AppColors.primary),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  List<AnimalDTO> _filteredAnimals() {
    return _allAnimals.where((a) {
      final matchesSearch = a.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.type.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          a.breed.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesType = _filterType == 'all' || a.type == _filterType;
      final matchesHealth =
          _filterHealth == 'all' || _normalizeHealthStatus(a.healthStatus) == _normalizeHealthStatus(_filterHealth);
      return matchesSearch && matchesType && matchesHealth;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Animals')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => context.push('/farmer/animals/add').then((_) => _loadAnimals()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: FutureBuilder<List<AnimalDTO>>(
        future: _animalsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error loading animals:\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.destructive),
              ),
            );
          }

          // Get unique types and health statuses for filters
          final types = ['all', ..._allAnimals.map((a) => a.type).toSet()];
          final healthStatuses = ['all', ..._allAnimals.map((a) => _normalizeHealthStatus(a.healthStatus)).toSet()];

          final animals = _filteredAnimals();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          labelText: 'Search',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _filterType,
                      items: types.map((type) => DropdownMenuItem<String>(
                        value: type,
                        child: Text(type == 'all' ? 'All Types' : type),
                      )).toList(),
                      onChanged: (val) => setState(() => _filterType = val ?? 'all'),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _filterHealth,
                      items: healthStatuses.map((h) => DropdownMenuItem<String>(
                        value: h,
                        child: Text(h == 'all' ? 'All Health' : h),
                      )).toList(),
                      onChanged: (val) => setState(() => _filterHealth = val ?? 'all'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: animals.isEmpty
                  ? const Center(child: Text('No animals match your search/filter.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: animals.length,
                      itemBuilder: (context, index) {
                        final animal = animals[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 16),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                              child: const Icon(Icons.pets, color: AppColors.primary),
                            ),
                            title: Text('${animal.name} (${animal.type})', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Status: ${animal.healthStatus} | Age: ${animal.age} yrs | ${animal.breed}'),
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) {
                                if (action == 'view') {
                                  _viewAnimal(animal);
                                } else if (action == 'edit') {
                                  _editAnimal(animal);
                                } else if (action == 'delete') {
                                  _deleteAnimal(animal);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'view', child: Text('View')),
                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                            onTap: () => _viewAnimal(animal),
                          ),
                        );
                      },
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}
// ...existing code...
