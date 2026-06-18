import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../services/api_client.dart';
import '../../models/models.dart';
import '../../services/session_store.dart';

class FarmerCasesScreen extends StatefulWidget {
  const FarmerCasesScreen({super.key});

  @override
  State<FarmerCasesScreen> createState() => _FarmerCasesScreenState();
}

class _FarmerCasesScreenState extends State<FarmerCasesScreen> {
  late Future<List<CaseDTO>> _casesFuture;

  @override
  void initState() {
    super.initState();
    _loadCases();
  }

  void _loadCases() async {
    final session = await SessionStore().get();
    final client = ApiClient(baseUrl: defaultApiBase, token: session?.token);
    setState(() {
      _casesFuture = client.getCasesByFarmer(session?.userId ?? 0);
    });
  }

  Future<void> _viewCase(CaseDTO c) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Status: ${c.status ?? "Unknown"}'),
              const SizedBox(height: 8),
              Text('Case Type: ${c.caseType}'),
              const SizedBox(height: 8),
              Text('Severity: ${c.severityDisplay}'),
              const SizedBox(height: 8),
              Text(c.description),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _deleteCase(CaseDTO c) async {
    if (c.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete case?'),
        content: Text('Delete "${c.title}"? This action cannot be undone.'),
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
      await client.deleteCase(c.id!);
      _loadCases();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Case deleted successfully'), backgroundColor: AppColors.primary),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _editCase(CaseDTO c) async {
    if (c.id == null) return;
    String title = c.title;
    String description = c.description;
    String caseType = c.caseType;
    String severityText = c.severityDisplay;

    final updated = await showDialog<CaseDTO>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Case'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: title,
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: (v) => title = v,
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: description,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                onChanged: (v) => description = v,
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: caseType,
                decoration: const InputDecoration(labelText: 'Case Type'),
                onChanged: (v) => caseType = v,
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: severityText,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Severity (1-10)'),
                onChanged: (v) => severityText = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final parsedSeverity = double.tryParse(severityText.trim()) ?? c.severity;
              Navigator.pop(
                context,
                CaseDTO(
                  id: c.id,
                  farmerId: c.farmerId,
                  locationId: c.locationId,
                  locationName: c.locationName,
                  farmerName: c.farmerName,
                  animalId: c.animalId,
                  animalName: c.animalName,
                  animalType: c.animalType,
                  cahwId: c.cahwId,
                  veterinarianId: c.veterinarianId,
                  title: title.trim().isEmpty ? c.title : title.trim(),
                  description: description.trim().isEmpty ? c.description : description.trim(),
                  caseType: caseType.trim().isEmpty ? c.caseType : caseType.trim(),
                  severity: parsedSeverity.clamp(1, 10),
                  status: c.status,
                  diagnosis: c.diagnosis,
                  treatment: c.treatment,
                  resolution: c.resolution,
                  createdAt: c.createdAt,
                  updatedAt: c.updatedAt,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (updated == null) return;
    final session = await SessionStore().get();
    if (!mounted || session == null) return;
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.updateCase(updated.id!, updated);
      _loadCases();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Case updated successfully'), backgroundColor: AppColors.primary),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Cases')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => context.push('/farmer/request-vet').then((_) => _loadCases()),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: FutureBuilder<List<CaseDTO>>(
        future: _casesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading cases:\n${snapshot.error}', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.destructive)));
          }

          final cases = snapshot.data ?? [];
          if (cases.isEmpty) {
            return const Center(child: Text('No cases found. Click + to add your first case.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted)));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: cases.length,
            itemBuilder: (context, index) {
              final c = cases[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.accent.withValues(alpha: 0.2),
                    child: const Icon(Icons.warning, color: AppColors.accent),
                  ),
                  title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Status: ${c.status ?? "Unknown"}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'view') {
                        _viewCase(c);
                      } else if (action == 'edit') {
                        _editCase(c);
                      } else if (action == 'delete') {
                        _deleteCase(c);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'view', child: Text('View')),
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                  onTap: () => _viewCase(c),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
