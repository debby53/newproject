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

  Future<void> _editAnimal(AnimalDTO animal) async {
    if (animal.id == null) return;
    String name = animal.name;
    String breed = animal.breed;
    String weight = animal.weight?.toString() ?? '';
    String healthStatus = _normalizeHealthStatus(animal.healthStatus);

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
                    initialValue: weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Weight (kg)'),
                    onChanged: (v) => weight = v,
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
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(
                    context,
                    AnimalDTO(
                      id: animal.id,
                      name: name.trim().isEmpty ? animal.name : name.trim(),
                      type: animal.type,
                      breed: breed.trim().isEmpty ? animal.breed : breed.trim(),
                      age: animal.age,
                      gender: animal.gender,
                      farmerId: animal.farmerId,
                      healthStatus: healthStatus,
                      weight: double.tryParse(weight.trim()),
                      specificAttributes: animal.specificAttributes,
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
