import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';
import 'certificate_screen.dart';

class CahwCoursesScreen extends StatefulWidget {
  const CahwCoursesScreen({super.key});

  @override
  State<CahwCoursesScreen> createState() => _CahwCoursesScreenState();
}

class _CahwCoursesScreenState extends State<CahwCoursesScreen> {
  late Future<_CoursesData> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<_CoursesData> _loadData() async {
    final session = await SessionStore().get();
    if (session == null) return const _CoursesData();
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    final trainings = await client.getPublishedTrainings();
    final enrollments = await client.getUserTrainings(session.userId);
    final certs = await client.getCertificationsByUser(session.userId);
    return _CoursesData(
      trainings: trainings,
      enrollments: enrollments,
      certs: certs,
      userId: session.userId,
      token: session.token,
      name: session.name,
    );
  }

  Future<void> _enroll(_CoursesData data, TrainingDTO course) async {
    if (course.id == null || data.userId == null || data.token == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: data.token);
    await client.enrollInTraining(data.userId!, course.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Enrolled in ${course.title}')),
    );
    setState(() => _dataFuture = _loadData());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Training & Certificates')),
      drawer: const AppDrawer(),
      body: FutureBuilder<_CoursesData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading trainings...');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Failed to load trainings.\n${snapshot.error}',
              onRetry: () => setState(() => _dataFuture = _loadData()),
            );
          }
          final data = snapshot.data ?? const _CoursesData();
          final courses = data.trainings;
          final enrollmentsByTrainingId = <int, UserTrainingDTO>{
            for (final e in data.enrollments) e.trainingId: e,
          };
          return RefreshIndicator(
            onRefresh: () async => setState(() => _dataFuture = _loadData()),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'My Trainings',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (courses.isEmpty)
                  const EmptyView(
                    message: 'No published trainings yet.',
                    icon: Icons.school_outlined,
                  )
                else
                  ...courses.map((c) {
                    final enrollment = c.id == null ? null : enrollmentsByTrainingId[c.id!];
                    return _CourseCard(
                      title: c.title,
                      status: enrollment?.status ?? 'NOT_ENROLLED',
                      progress: ((enrollment?.progressPercentage ?? 0) / 100).clamp(0, 1).toDouble(),
                      onAction: () async {
                        if (enrollment == null) {
                          await _enroll(data, c);
                          return;
                        }
                        final enrollmentId = enrollment.id;
                        if (enrollmentId == null) return;
                        if (enrollment.status.toUpperCase() == 'COMPLETED') {
                          context.push('/cahw/review-course/$enrollmentId');
                        } else {
                          context.push('/cahw/learn/${enrollment.trainingId}/$enrollmentId');
                        }
                      },
                    );
                  }),
                const SizedBox(height: 22),
                Text(
                  'Certificates',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (data.certs.isEmpty)
                  const EmptyView(
                    message: 'No certificates yet. Complete a training and quiz to earn one.',
                    icon: Icons.workspace_premium_outlined,
                  )
                else
                  ...data.certs.map(
                    (cert) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.workspace_premium, color: AppColors.primary),
                        title: Text(cert.title),
                        subtitle: Text('Status: ${cert.status}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CertificateScreen(cert: cert, recipientName: data.name ?? 'Certificate Holder'),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  final String title;
  final String status;
  final double progress;
  final VoidCallback onAction;

  const _CourseCard({
    required this.title,
    required this.status,
    required this.progress,
    required this.onAction,
  });

  String _ctaLabel() {
    final normalized = status.toUpperCase();
    if (normalized == 'COMPLETED') return 'Review';
    if (normalized == 'IN_PROGRESS') return 'Resume';
    if (normalized == 'NOT_STARTED') return 'Start Learning';
    if (normalized == 'ENROLLED') return progress > 0 ? 'Resume' : 'Start Learning';
    if (progress > 0) return 'Resume';
    return 'Enroll';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Text('Status: $status', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress, backgroundColor: AppColors.border, color: AppColors.primary),
            const SizedBox(height: 8),
            Text('${(progress * 100).toInt()}% Completed', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: onAction,
                child: Text(_ctaLabel()),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _CoursesData {
  final List<TrainingDTO> trainings;
  final List<UserTrainingDTO> enrollments;
  final List<CertificationDTO> certs;
  final int? userId;
  final String? token;
  final String? name;

  const _CoursesData({
    this.trainings = const <TrainingDTO>[],
    this.enrollments = const <UserTrainingDTO>[],
    this.certs = const <CertificationDTO>[],
    this.userId,
    this.token,
    this.name,
  });
}
