import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';

class VetCourseManageScreen extends StatefulWidget {
  final TrainingDTO training;
  const VetCourseManageScreen({super.key, required this.training});

  @override
  State<VetCourseManageScreen> createState() => _VetCourseManageScreenState();
}

class _VetCourseManageScreenState extends State<VetCourseManageScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  late TrainingDTO _training;
  ApiClient? _client;
  bool _loading = true;
  String? _error;
  List<LessonDTO> _lessons = [];
  List<UserTrainingDTO> _enrollments = [];

  @override
  void initState() {
    super.initState();
    _training = widget.training;
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await SessionStore().get();
      if (session == null) throw Exception('Not signed in');
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      _client = client;
      final id = _training.id!;
      final results = await Future.wait([
        client.getCourseLessons(id),
        client.getTrainingEnrollments(id),
      ]);
      if (!mounted) return;
      setState(() {
        _lessons = results[0] as List<LessonDTO>;
        _enrollments = results[1] as List<UserTrainingDTO>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _togglePublish() async {
    final client = _client;
    if (client == null) return;
    final next = _training.status.toUpperCase() == 'PUBLISHED' ? 'DRAFT' : 'PUBLISHED';
    try {
      final updated = await client.updateTraining(
        _training.id!,
        TrainingDTO(
          id: _training.id,
          title: _training.title,
          description: _training.description,
          category: _training.category,
          imageUrl: _training.imageUrl,
          instructorId: _training.instructorId,
          status: next,
        ),
      );
      setState(() => _training = updated);
      _toast('Course ${next == 'PUBLISHED' ? 'published' : 'set to draft'}');
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteTraining() async {
    final client = _client;
    if (client == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete course?'),
        content: const Text('This permanently removes the course and all its lessons.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await client.deleteTraining(_training.id!);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openLessonEditor({LessonDTO? existing}) async {
    final client = _client;
    if (client == null) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _LessonEditorScreen(
          client: client,
          trainingId: _training.id!,
          existing: existing,
          nextOrder: _lessons.length + 1,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _deleteLesson(LessonDTO lesson) async {
    final client = _client;
    if (client == null) return;
    final id = lesson.lessonId ?? lesson.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete lesson?'),
        content: Text('Remove "${lesson.title}" from this course?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await client.deleteLesson(id);
      _toast('Lesson deleted');
      _load();
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final published = _training.status.toUpperCase() == 'PUBLISHED';
    return Scaffold(
      appBar: AppBar(
        title: Text(_training.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: published ? 'Unpublish' : 'Publish',
            icon: Icon(published ? Icons.public : Icons.public_off),
            onPressed: _togglePublish,
          ),
          IconButton(
            tooltip: 'Delete course',
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleteTraining,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: 'Lessons (${_lessons.length})'),
            Tab(text: 'Enrollments (${_enrollments.length})'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: () => _openLessonEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Add lesson'),
            )
          : null,
      body: _loading
          ? const LoadingView(label: 'Loading course...')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: published ? AppColors.success.withValues(alpha: 0.12) : Colors.orange.withValues(alpha: 0.12),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          Icon(published ? Icons.check_circle : Icons.edit_note,
                              size: 18, color: published ? AppColors.success : Colors.orange.shade800),
                          const SizedBox(width: 8),
                          Text(published ? 'Published — visible to CAHWs' : 'Draft — not yet visible',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          const Spacer(),
                          Text(_training.category, style: const TextStyle(color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabs,
                        children: [_buildLessons(), _buildEnrollments()],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildLessons() {
    if (_lessons.isEmpty) {
      return const EmptyView(message: 'No lessons yet. Tap "Add lesson" to start.', icon: Icons.menu_book_outlined);
    }
    final sorted = [..._lessons]..sort((a, b) => (a.sequenceOrder ?? a.orderIndex ?? 0).compareTo(b.sequenceOrder ?? b.orderIndex ?? 0));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        itemCount: sorted.length,
        itemBuilder: (context, i) {
          final l = sorted[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${l.sequenceOrder ?? i + 1}')),
              title: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (l.description.isNotEmpty) Text(l.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if ((l.videoUrl ?? '').isNotEmpty) _chip('Video', Icons.play_circle_outline, AppColors.primary),
                      if ((l.documentUrl ?? '').isNotEmpty) _chip('Document', Icons.description_outlined, Colors.blueGrey),
                      if ((l.externalLink ?? '').isNotEmpty) _chip('Link', Icons.link, Colors.indigo),
                      if (l.hasQuiz) _chip('Quiz', Icons.quiz_outlined, Colors.deepPurple),
                    ],
                  ),
                ],
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') _openLessonEditor(existing: l);
                  if (v == 'delete') _deleteLesson(l);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit / Resources')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
              onTap: () => _openLessonEditor(existing: l),
            ),
          );
        },
      ),
    );
  }

  Widget _chip(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildEnrollments() {
    if (_enrollments.isEmpty) {
      return const EmptyView(message: 'No learners enrolled yet.', icon: Icons.people_outline);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _enrollments.length,
        itemBuilder: (context, i) {
          final e = _enrollments[i];
          final pct = e.progressPercentage.clamp(0, 100).toDouble();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Learner #${e.userId}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: e.status.toUpperCase() == 'COMPLETED' ? AppColors.success.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(e.status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: pct / 100, minHeight: 8),
                  ),
                  const SizedBox(height: 6),
                  Text('${pct.toStringAsFixed(0)}% complete${e.score != null ? ' • Score: ${e.score}' : ''}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LessonEditorScreen extends StatefulWidget {
  final ApiClient client;
  final int trainingId;
  final LessonDTO? existing;
  final int nextOrder;
  const _LessonEditorScreen({required this.client, required this.trainingId, this.existing, required this.nextOrder});

  @override
  State<_LessonEditorScreen> createState() => _LessonEditorScreenState();
}

class _LessonEditorScreenState extends State<_LessonEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _order;
  late final TextEditingController _link;
  late final TextEditingController _duration;
  LessonDTO? _lesson;
  bool _saving = false;
  bool _uploadingVideo = false;
  bool _uploadingDoc = false;

  @override
  void initState() {
    super.initState();
    _lesson = widget.existing;
    _title = TextEditingController(text: _lesson?.title ?? '');
    _desc = TextEditingController(text: _lesson?.description ?? '');
    _order = TextEditingController(text: (_lesson?.sequenceOrder ?? widget.nextOrder).toString());
    _link = TextEditingController(text: _lesson?.externalLink ?? '');
    _duration = TextEditingController(text: _lesson?.duration ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _order.dispose();
    _link.dispose();
    _duration.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  int? get _lessonId => _lesson?.lessonId ?? _lesson?.id;

  Map<String, dynamic> _payload() => {
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'sequenceOrder': int.tryParse(_order.text.trim()) ?? widget.nextOrder,
        'externalLink': _link.text.trim().isEmpty ? null : _link.text.trim(),
        'duration': _duration.text.trim().isEmpty ? null : _duration.text.trim(),
      };

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      if (_lessonId == null) {
        final created = await widget.client.createLesson(widget.trainingId, _payload());
        setState(() => _lesson = created);
        _toast('Lesson created — add a video, document or quiz below');
      } else {
        final updated = await widget.client.updateLesson(_lessonId!, _payload());
        setState(() => _lesson = updated);
        _toast('Lesson saved');
      }
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _ensureLessonExists() async {
    if (_lessonId != null) return;
    final created = await widget.client.createLesson(widget.trainingId, _payload());
    setState(() => _lesson = created);
  }

  Future<void> _uploadVideo() async {
    if (!_formKey.currentState!.validate()) return;
    final picked = await FilePicker.platform.pickFiles(type: FileType.video, withData: false);
    if (picked == null || picked.files.single.path == null) return;
    setState(() => _uploadingVideo = true);
    try {
      await _ensureLessonExists();
      final filename = await widget.client.uploadLessonVideo(_lessonId!, File(picked.files.single.path!));
      setState(() => _lesson = LessonDTO(
            id: _lesson?.id,
            lessonId: _lessonId,
            trainingId: widget.trainingId,
            title: _title.text.trim(),
            description: _desc.text.trim(),
            videoUrl: filename,
            documentUrl: _lesson?.documentUrl,
            externalLink: _lesson?.externalLink,
            sequenceOrder: _lesson?.sequenceOrder,
            hasQuiz: _lesson?.hasQuiz ?? false,
            quizId: _lesson?.quizId,
          ));
      _toast('Video uploaded');
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _uploadingVideo = false);
    }
  }

  Future<void> _uploadDocument() async {
    if (!_formKey.currentState!.validate()) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt'],
      withData: false,
    );
    if (picked == null || picked.files.single.path == null) return;
    setState(() => _uploadingDoc = true);
    try {
      await _ensureLessonExists();
      final filename = await widget.client.uploadLessonDocument(_lessonId!, File(picked.files.single.path!));
      setState(() => _lesson = LessonDTO(
            id: _lesson?.id,
            lessonId: _lessonId,
            trainingId: widget.trainingId,
            title: _title.text.trim(),
            description: _desc.text.trim(),
            videoUrl: _lesson?.videoUrl,
            documentUrl: filename,
            externalLink: _lesson?.externalLink,
            sequenceOrder: _lesson?.sequenceOrder,
            hasQuiz: _lesson?.hasQuiz ?? false,
            quizId: _lesson?.quizId,
          ));
      _toast('Document uploaded');
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _uploadingDoc = false);
    }
  }

  Future<void> _buildQuiz() async {
    if (!_formKey.currentState!.validate()) return;
    await _ensureLessonExists();
    if (_lessonId == null || !mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _QuizBuilderScreen(client: widget.client, lessonId: _lessonId!, lessonTitle: _title.text.trim()),
      ),
    );
    if (saved == true) {
      setState(() => _lesson = LessonDTO(
            id: _lesson?.id,
            lessonId: _lessonId,
            trainingId: widget.trainingId,
            title: _title.text.trim(),
            description: _desc.text.trim(),
            videoUrl: _lesson?.videoUrl,
            documentUrl: _lesson?.documentUrl,
            externalLink: _lesson?.externalLink,
            sequenceOrder: _lesson?.sequenceOrder,
            hasQuiz: true,
            quizId: _lesson?.quizId,
          ));
      _toast('Quiz saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_lessonId == null ? 'New lesson' : 'Edit lesson')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Lesson title *'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Title is required' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _order,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Order'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _duration,
                    decoration: const InputDecoration(labelText: 'Duration (e.g. 10 min)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _link,
              decoration: const InputDecoration(labelText: 'External link (optional)', hintText: 'https://...'),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving...' : (_lessonId == null ? 'Create lesson' : 'Save changes')),
            ),
            const Divider(height: 36),
            Text('Resources', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Save the lesson first, then attach a video, document or quiz.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            _resourceTile(
              icon: Icons.video_library_outlined,
              title: 'Video',
              status: (_lesson?.videoUrl ?? '').isNotEmpty ? 'Uploaded' : 'None',
              busy: _uploadingVideo,
              onTap: _uploadVideo,
            ),
            _resourceTile(
              icon: Icons.description_outlined,
              title: 'Document',
              status: (_lesson?.documentUrl ?? '').isNotEmpty ? 'Uploaded' : 'None',
              busy: _uploadingDoc,
              onTap: _uploadDocument,
            ),
            _resourceTile(
              icon: Icons.quiz_outlined,
              title: 'Quiz',
              status: (_lesson?.hasQuiz ?? false) ? 'Configured' : 'None',
              busy: false,
              onTap: _buildQuiz,
            ),
          ],
        ),
      ),
    );
  }

  Widget _resourceTile({
    required IconData icon,
    required String title,
    required String status,
    required bool busy,
    required VoidCallback onTap,
  }) {
    final done = status != 'None';
    return Card(
      child: ListTile(
        leading: Icon(icon, color: done ? AppColors.success : AppColors.primary),
        title: Text(title),
        subtitle: Text(status, style: TextStyle(color: done ? AppColors.success : AppColors.textMuted)),
        trailing: busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(done ? Icons.refresh : Icons.add_circle_outline),
        onTap: busy ? null : onTap,
      ),
    );
  }
}

class _QuizBuilderScreen extends StatefulWidget {
  final ApiClient client;
  final int lessonId;
  final String lessonTitle;
  const _QuizBuilderScreen({required this.client, required this.lessonId, required this.lessonTitle});

  @override
  State<_QuizBuilderScreen> createState() => _QuizBuilderScreenState();
}

class _QuizQuestionDraft {
  final TextEditingController question = TextEditingController();
  final List<TextEditingController> options = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  int correctIndex = 0;
}

class _QuizBuilderScreenState extends State<_QuizBuilderScreen> {
  late final TextEditingController _quizTitle;
  final TextEditingController _passingScore = TextEditingController(text: '70');
  final List<_QuizQuestionDraft> _questions = [_QuizQuestionDraft()];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _quizTitle = TextEditingController(text: '${widget.lessonTitle} Quiz');
  }

  @override
  void dispose() {
    _quizTitle.dispose();
    _passingScore.dispose();
    for (final q in _questions) {
      q.question.dispose();
      for (final o in q.options) {
        o.dispose();
      }
    }
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save() async {
    for (var i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      if (q.question.text.trim().isEmpty) {
        _toast('Question ${i + 1} text is empty');
        return;
      }
      if (q.options.any((o) => o.text.trim().isEmpty)) {
        _toast('All options for question ${i + 1} are required');
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final payload = {
        'title': _quizTitle.text.trim(),
        'passingScore': int.tryParse(_passingScore.text.trim()) ?? 70,
        'questions': _questions
            .map((q) => {
                  'questionText': q.question.text.trim(),
                  'options': q.options.map((o) => o.text.trim()).toList(),
                  'correctAnswerIndex': q.correctIndex,
                })
            .toList(),
      };
      await widget.client.createQuiz(widget.lessonId, payload);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz builder'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : 'Save', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => setState(() => _questions.add(_QuizQuestionDraft())),
        icon: const Icon(Icons.add),
        label: const Text('Question'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          TextField(controller: _quizTitle, decoration: const InputDecoration(labelText: 'Quiz title')),
          const SizedBox(height: 12),
          TextField(
            controller: _passingScore,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Passing score (%)'),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < _questions.length; i++) _questionCard(i),
        ],
      ),
    );
  }

  Widget _questionCard(int index) {
    final q = _questions[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Question ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_questions.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                    onPressed: () => setState(() => _questions.removeAt(index)),
                  ),
              ],
            ),
            TextField(controller: q.question, decoration: const InputDecoration(labelText: 'Question text')),
            const SizedBox(height: 10),
            const Text('Options (select the correct one)', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            for (var o = 0; o < q.options.length; o++)
              Row(
                children: [
                  Radio<int>(
                    value: o,
                    groupValue: q.correctIndex,
                    onChanged: (v) => setState(() => q.correctIndex = v ?? 0),
                  ),
                  Expanded(
                    child: TextField(
                      controller: q.options[o],
                      decoration: InputDecoration(labelText: 'Option ${o + 1}', isDense: true),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
