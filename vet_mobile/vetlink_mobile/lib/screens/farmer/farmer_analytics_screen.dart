import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class FarmerAnalyticsScreen extends StatefulWidget {
  const FarmerAnalyticsScreen({super.key});

  @override
  State<FarmerAnalyticsScreen> createState() => _FarmerAnalyticsScreenState();
}

class _FarmerAnalyticsScreenState extends State<FarmerAnalyticsScreen> {
  late Future<(List<AnimalDTO>, List<CaseDTO>)> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<(List<AnimalDTO>, List<CaseDTO>)> _load() async {
    final session = await SessionStore().get();
    if (session == null) return (<AnimalDTO>[], <CaseDTO>[]);
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    final animals = await client.getAnimalsByFarmer(session.userId);
    final cases = await client.getCasesByFarmer(session.userId);
    return (animals, cases);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Farmer Analytics')),
      drawer: const AppDrawer(),
      body: FutureBuilder<(List<AnimalDTO>, List<CaseDTO>)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading analytics...');
          if (snapshot.hasError) return ErrorView(message: 'Failed to load analytics.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
          final (animals, cases) = snapshot.data ?? (<AnimalDTO>[], <CaseDTO>[]);
          final openCases = cases.where((c) => (c.status ?? '').toUpperCase() != 'COMPLETED').length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _tile('Total Animals', animals.length.toString()),
              _tile('Total Cases', cases.length.toString()),
              _tile('Open Cases', openCases.toString()),
              _tile('Resolved Cases', (cases.length - openCases).toString()),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(String label, String value) => Card(child: ListTile(title: Text(label), trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.w700))));
}
