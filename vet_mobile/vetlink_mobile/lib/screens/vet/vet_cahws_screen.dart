import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class VetCahwsScreen extends StatefulWidget {
  const VetCahwsScreen({super.key});

  @override
  State<VetCahwsScreen> createState() => _VetCahwsScreenState();
}

class _VetCahwsScreenState extends State<VetCahwsScreen> {
  late Future<List<UserDTO>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<UserDTO>> _load() async {
    final session = await SessionStore().get();
    if (session == null) return <UserDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    final vet = await client.getUserById(session.userId);
    final vetLocationId = vet.locationId;
    final allCahws = await client.getUsersByRole('cahw');
    if (vetLocationId == null) return allCahws;
    return allCahws.where((c) => c.locationId == vetLocationId).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('CAHWs in your sector')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<UserDTO>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading CAHWs...');
          }
          if (snapshot.hasError) {
            return ErrorView(message: 'Failed to load CAHWs.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
          }
          final list = snapshot.data ?? <UserDTO>[];
          if (list.isEmpty) {
            return const EmptyView(message: 'No CAHWs found for your location.', icon: Icons.groups_outlined);
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final u = list[i];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${u.email}${u.phone != null ? ' • ${u.phone}' : ''}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
