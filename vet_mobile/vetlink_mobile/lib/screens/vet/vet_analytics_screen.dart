import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class VetAnalyticsScreen extends StatefulWidget {
  const VetAnalyticsScreen({super.key});

  @override
  State<VetAnalyticsScreen> createState() => _VetAnalyticsScreenState();
}

class _VetAnalyticsScreenState extends State<VetAnalyticsScreen> {
  late Future<List<CaseDTO>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<CaseDTO>> _load() async {
    final session = await SessionStore().get();
    if (session == null) return <CaseDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getCasesByVet(session.userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<CaseDTO>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading analytics...');
          }
          if (snapshot.hasError) {
            return ErrorView(message: 'Failed to load.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
          }
          final cases = snapshot.data ?? <CaseDTO>[];
          final total = cases.length;
          final resolved = cases.where((c) {
            final s = (c.status ?? '').toUpperCase();
            return s == 'RESOLVED' || s == 'COMPLETED' || s == 'CLOSED';
          }).length;
          final rate = total == 0 ? 0 : ((resolved / total) * 100).round();
          String avgHours = 'N/A';
          if (cases.isNotEmpty) {
            double sum = 0;
            var n = 0;
            for (final c in cases) {
              final created = DateTime.tryParse(c.createdAt ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
              final updated = DateTime.tryParse(c.updatedAt ?? '') ?? created;
              if (c.createdAt != null && c.createdAt!.isNotEmpty) {
                sum += updated.difference(created).inHours.clamp(0, 10000).toDouble();
                n++;
              }
            }
            if (n > 0) avgHours = (sum / n).toStringAsFixed(1);
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatTile(label: 'Total cases (assigned to you)', value: '$total'),
              _StatTile(label: 'Resolved / completed', value: '$resolved'),
              _StatTile(label: 'Success rate', value: '$rate%'),
              _StatTile(label: 'Avg. hours (created → updated)', value: avgHours == 'N/A' ? avgHours : '${avgHours}h'),
            ],
          );
        },
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(title: Text(label), trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
    );
  }
}
