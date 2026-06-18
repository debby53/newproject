import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';
import 'vet_course_manage_screen.dart';

class VetMyCoursesScreen extends StatefulWidget {
  const VetMyCoursesScreen({super.key});

  @override
  State<VetMyCoursesScreen> createState() => _VetMyCoursesScreenState();
}

class _VetMyCoursesScreenState extends State<VetMyCoursesScreen> {
  late Future<List<TrainingDTO>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<TrainingDTO>> _load() async {
    final session = await SessionStore().get();
    if (session == null) return <TrainingDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getTrainingsByInstructor(session.userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Courses')),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<TrainingDTO>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading courses...');
          }
          if (snapshot.hasError) {
            return ErrorView(message: 'Failed to load courses.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
          }
          final list = snapshot.data ?? <TrainingDTO>[];
          if (list.isEmpty) {
            return const EmptyView(message: 'No courses found. Create one from Upload Training.', icon: Icons.school_outlined);
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final t = list[i];
              return Card(
                child: ListTile(
                  title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${t.category} • ${t.status}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final deleted = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(builder: (_) => VetCourseManageScreen(training: t)),
                    );
                    if (deleted == true || mounted) setState(() => _future = _load());
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
