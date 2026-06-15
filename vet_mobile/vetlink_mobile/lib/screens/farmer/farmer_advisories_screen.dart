import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class FarmerAdvisoriesScreen extends StatefulWidget {
  const FarmerAdvisoriesScreen({super.key});

  @override
  State<FarmerAdvisoriesScreen> createState() => _FarmerAdvisoriesScreenState();
}

class _FarmerAdvisoriesScreenState extends State<FarmerAdvisoriesScreen> {
  late Future<List<Map<String, dynamic>>> _catalogFuture;

  @override
  void initState() {
    super.initState();
    _catalogFuture = _loadCatalog();
  }

  Future<List<Map<String, dynamic>>> _loadCatalog() async {
    final session = await SessionStore().get();
    final client = ApiClient(baseUrl: defaultApiBase, token: session?.token);
    return client.getForageCatalog();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advisories')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _catalogFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading advisories...');
          if (snapshot.hasError) return ErrorView(message: 'Failed to load advisories.\n${snapshot.error}', onRetry: () => setState(() => _catalogFuture = _loadCatalog()));
          final items = snapshot.data ?? <Map<String, dynamic>>[];
          if (items.isEmpty) return const EmptyView(message: 'No advisories available now.');
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return Card(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: ListTile(
                  title: Text((item['name'] ?? 'Advisory').toString()),
                  subtitle: Text((item['description'] ?? '').toString()),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
