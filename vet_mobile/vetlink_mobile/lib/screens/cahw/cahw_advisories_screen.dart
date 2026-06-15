import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class CahwAdvisoriesScreen extends StatefulWidget {
  const CahwAdvisoriesScreen({super.key});

  @override
  State<CahwAdvisoriesScreen> createState() => _CahwAdvisoriesScreenState();
}

class _CahwAdvisoriesScreenState extends State<CahwAdvisoriesScreen> with SingleTickerProviderStateMixin {
  late Future<List<CaseDTO>> _outbreakFuture;
  late Future<List<Map<String, String>>> _guidesFuture;
  final TextEditingController _searchCtrl = TextEditingController();
  late TabController _tabs;
  String _search = '';

  static const List<Map<String, String>> _guides = <Map<String, String>>[
    {
      'name': 'Mastitis',
      'symptoms': 'Swollen udder, reduced milk output, clots in milk.',
      'treatment': 'Isolate cow, clean udder, administer approved intramammary antibiotic.',
      'prevention': 'Milking hygiene, dry cow therapy, disinfect teats.',
    },
    {
      'name': 'Foot and Mouth Disease',
      'symptoms': 'Fever, mouth sores, excessive salivation, lameness.',
      'treatment': 'Supportive care, fluids, anti-inflammatory medication.',
      'prevention': 'Vaccination, movement control, quarantine new animals.',
    },
    {
      'name': 'Worm Infestation',
      'symptoms': 'Weight loss, rough coat, diarrhea, poor growth.',
      'treatment': 'Administer broad-spectrum dewormer by weight.',
      'prevention': 'Rotational grazing and routine deworming schedule.',
    },
  ];

  static const List<Map<String, String>> _healthTips = <Map<String, String>>[
    {'title': 'Clean Water Access', 'content': 'Ensure constant access to clean water to reduce digestive and kidney issues.'},
    {'title': 'Vaccination Schedule', 'content': 'Follow vaccination plans strictly and maintain vaccination records.'},
    {'title': 'Hygiene and Housing', 'content': 'Keep shelters dry, clean, and ventilated to prevent infections.'},
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _outbreakFuture = _loadOutbreaks();
    _guidesFuture = Future.value(_guides);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<List<CaseDTO>> _loadOutbreaks() async {
    final session = await SessionStore().get();
    final client = ApiClient(baseUrl: defaultApiBase, token: session?.token);
    final cases = await client.getAllCases();
    return cases.where((c) {
      final sev = c.severity >= 4;
      final status = (c.status ?? '').toUpperCase();
      return sev && (status == 'OPEN' || status == 'PENDING' || status == 'IN_PROGRESS' || status == 'RECEIVED');
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advisories')),
      drawer: const AppDrawer(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Search treatment guides...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'Treatment Guide'),
              Tab(text: 'Health Tips'),
              Tab(text: 'Outbreak Alerts'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                FutureBuilder<List<Map<String, String>>>(
                  future: _guidesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading treatment guides...');
                    final guides = (snapshot.data ?? const <Map<String, String>>[]).where((g) {
                      if (_search.isEmpty) return true;
                      return (g['name'] ?? '').toLowerCase().contains(_search) || (g['symptoms'] ?? '').toLowerCase().contains(_search);
                    }).toList();
                    if (guides.isEmpty) return const EmptyView(message: 'No treatment guide matches your search.');
                    return ListView.builder(
                      itemCount: guides.length,
                      itemBuilder: (context, i) {
                        final g = guides[i];
                        return Card(
                          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g['name'] ?? '', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Text('Symptoms: ${g['symptoms'] ?? ''}'),
                                const SizedBox(height: 6),
                                Text('Treatment: ${g['treatment'] ?? ''}'),
                                const SizedBox(height: 6),
                                Text('Prevention: ${g['prevention'] ?? ''}'),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                ListView.builder(
                  itemCount: _healthTips.length,
                  itemBuilder: (context, i) {
                    final tip = _healthTips[i];
                    return Card(
                      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: ListTile(
                        leading: const Icon(Icons.favorite_outline),
                        title: Text(tip['title'] ?? ''),
                        subtitle: Text(tip['content'] ?? ''),
                      ),
                    );
                  },
                ),
                FutureBuilder<List<CaseDTO>>(
                  future: _outbreakFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView(label: 'Loading outbreak alerts...');
                    if (snapshot.hasError) {
                      return ErrorView(
                        message: 'Failed to load outbreak alerts.\n${snapshot.error}',
                        onRetry: () => setState(() => _outbreakFuture = _loadOutbreaks()),
                      );
                    }
                    final outbreaks = snapshot.data ?? <CaseDTO>[];
                    if (outbreaks.isEmpty) return const EmptyView(message: 'No active outbreak alerts.');
                    return ListView.builder(
                      itemCount: outbreaks.length,
                      itemBuilder: (context, i) {
                        final c = outbreaks[i];
                        return Card(
                          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: ListTile(
                            leading: const Icon(Icons.warning_amber_rounded, color: Colors.red),
                            title: Text(c.title),
                            subtitle: Text('${c.description}\nLocation: ${c.locationName ?? 'Unknown'}'),
                            isThreeLine: true,
                            trailing: Chip(label: Text('Severity ${c.severity}')),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

