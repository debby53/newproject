import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../models/models.dart';
import '../../widgets/ui_state_views.dart';

class VetPatientsScreen extends StatefulWidget {
  const VetPatientsScreen({super.key});

  @override
  State<VetPatientsScreen> createState() => _VetPatientsScreenState();
}

class _VetPatientsScreenState extends State<VetPatientsScreen> {
  late Future<List<UserDTO>> _farmersFuture;

  @override
  void initState() {
    super.initState();
    _farmersFuture = Future<List<UserDTO>>.value(<UserDTO>[]);
    _loadFarmers();
  }

  void _loadFarmers() async {
    final session = await SessionStore().get();
    if (!mounted) return;
    if (session == null) {
      setState(() => _farmersFuture = Future<List<UserDTO>>.value(<UserDTO>[]));
      return;
    }
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    setState(() {
      _farmersFuture = client.getFarmersInVetSector(session.userId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Farmers in My Sector')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<UserDTO>>(
        future: _farmersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading farmers...');
          }
          if (snapshot.hasError) {
             return ErrorView(
               message: 'Failed to load farmers. Please try again.',
               onRetry: _loadFarmers,
             );
          }

          final farmers = snapshot.data ?? [];
          if (farmers.isEmpty) {
             return const EmptyView(
               message: 'No farmers found in your sector.',
               icon: Icons.groups_outlined,
             );
          }

          return RefreshIndicator(
            onRefresh: () async => _loadFarmers(),
            child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: farmers.length,
            itemBuilder: (context, index) {
              final farmer = farmers[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.secondary,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  title: Text(farmer.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${farmer.email}\n${farmer.phone?.trim().isNotEmpty == true ? farmer.phone : 'Phone not provided'}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.visibility_outlined),
                  onTap: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(farmer.name),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Email: ${farmer.email}'),
                            const SizedBox(height: 8),
                            Text('Phone: ${farmer.phone ?? 'Not provided'}'),
                            const SizedBox(height: 8),
                            Text('Sector ID: ${farmer.locationId ?? 'Unknown'}'),
                          ],
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ));
        },
      ),
    );
  }
}
