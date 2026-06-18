import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import 'vet_course_manage_screen.dart';

class VetTrainingUploadScreen extends StatefulWidget {
  const VetTrainingUploadScreen({super.key});

  @override
  State<VetTrainingUploadScreen> createState() => _VetTrainingUploadScreenState();
}

class _VetTrainingUploadScreenState extends State<VetTrainingUploadScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController(text: 'GENERAL');
  bool _loading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _publishTraining() async {
    final session = await SessionStore().get();
    if (session == null) return;
    setState(() => _loading = true);
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final created = await client.createTraining(
        TrainingDTO(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          category: _categoryController.text.trim(),
          instructorId: session.userId,
          status: 'DRAFT',
        ),
      );
      if (!mounted) return;
      setState(() => _loading = false);
      _titleController.clear();
      _descriptionController.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Course created — add lessons, then publish')));
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VetCourseManageScreen(training: created)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload CAHW Training')),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border, style: BorderStyle.none),
                borderRadius: BorderRadius.circular(12),
                color: Colors.grey.shade100,
              ),
              child: const Column(
                children: [
                   Icon(Icons.cloud_upload, size: 48, color: AppColors.primary),
                   SizedBox(height: 16),
                   Text('Tap to select video/PDF files', style: TextStyle(fontWeight: FontWeight.bold)),
                   Text('Max size: 50MB per file', style: TextStyle(color: AppColors.textMuted))
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Course Title'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description / Curriculum'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _categoryController,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _loading ? null : _publishTraining,
              child: _loading ? const Text('Creating...') : const Text('Create Course & Add Lessons'),
            )
          ],
        ),
      ),
    );
  }
}
