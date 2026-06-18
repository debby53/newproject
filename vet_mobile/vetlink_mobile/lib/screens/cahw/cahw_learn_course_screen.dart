import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

class CahwLearnCourseScreen extends StatefulWidget {
  final int trainingId;
  final int enrollmentId;
  final bool reviewMode;

  const CahwLearnCourseScreen({
    super.key,
    required this.trainingId,
    required this.enrollmentId,
    this.reviewMode = false,
  });

  @override
  State<CahwLearnCourseScreen> createState() => _CahwLearnCourseScreenState();
}

class _CahwLearnCourseScreenState extends State<CahwLearnCourseScreen> {
  late Future<List<LessonDTO>> _future;
  late Future<List<UserTrainingDTO>> _enrollmentsFuture;
  bool _marking = false;
  bool _quizBusy = false;
  final Set<int> _locallyWatched = <int>{};

  bool _videoReady(LessonDTO l) {
    if (widget.reviewMode) return true;
    final hasVideo = (l.videoUrl ?? '').trim().isNotEmpty;
    final id = l.lessonId ?? l.id;
    return !hasVideo || l.videoWatched || (id != null && _locallyWatched.contains(id));
  }

  bool _canComplete(LessonDTO l) {
    return _videoReady(l) &&
        !l.completed &&
        (!l.hasQuiz || l.quizPassed) &&
        (!l.hasMandatoryResources || l.resourcesCompleted);
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
    _enrollmentsFuture = _loadEnrollments();
  }

  Future<List<UserTrainingDTO>> _loadEnrollments() async {
    final session = await SessionStore().get();
    if (session == null) return <UserTrainingDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    return client.getUserTrainings(session.userId);
  }

  Future<List<LessonDTO>> _load() async {
    final session = await SessionStore().get();
    if (session == null) return <LessonDTO>[];
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    if (widget.enrollmentId > 0) {
      try {
        final lessons = await client.getEnrollmentLessons(widget.enrollmentId);
        if (lessons.isNotEmpty) return lessons;
      } catch (_) {
        // Fallback to training-level lessons for legacy/incomplete backends.
      }
    }
    var trainingId = widget.trainingId;
    if (trainingId <= 0) {
      final enrollment = await client.getEnrollmentById(widget.enrollmentId);
      trainingId = int.tryParse((enrollment['trainingId'] ?? '').toString()) ?? 0;
    }
    if (trainingId <= 0) return <LessonDTO>[];
    return client.getCourseLessons(trainingId);
  }

  Uri? _resolveResourceUri(String url, {required String folder}) {
    final raw = url.trim();
    if (raw.isEmpty) return null;
    final base = defaultApiBase.endsWith('/api') ? defaultApiBase.substring(0, defaultApiBase.length - 4) : defaultApiBase;
    final resolved = raw.startsWith('http://') || raw.startsWith('https://')
        ? raw
        : '$base/api/$folder/${raw.startsWith('/') ? raw.substring(1) : raw}';
    Uri? uri = Uri.tryParse(resolved);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      final segs = uri.pathSegments.map(Uri.encodeComponent).toList();
      uri = uri.replace(pathSegments: segs);
    }
    return uri;
  }

  Uri? _resolveVideoUri(String url) => _resolveResourceUri(url, folder: 'videos');
  Uri? _resolveDocumentUri(String url) => _resolveResourceUri(url, folder: 'documents');

  Future<void> _openVideo(LessonDTO lesson) async {
    final url = lesson.videoUrl ?? '';
    final uri = _resolveVideoUri(url);
    if (uri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid video URL.')));
      return;
    }
    final lessonId = lesson.lessonId ?? lesson.id;
    final session = await SessionStore().get();
    final client = session == null ? null : ApiClient(baseUrl: defaultApiBase, token: session.token);
    final alreadyWatched = _videoReady(lesson);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog.fullscreen(
        child: _LessonVideoPlayer(
          uri: uri,
          blockSeek: !widget.reviewMode && !alreadyWatched,
          onProgress: (widget.reviewMode || client == null || lessonId == null)
              ? null
              : (seconds) => client.updateVideoProgress(widget.enrollmentId, lessonId, seconds),
          onWatched: widget.reviewMode
              ? null
              : () {
                  if (lessonId != null && mounted) {
                    setState(() => _locallyWatched.add(lessonId));
                  }
                },
        ),
      ),
    );
    if (!widget.reviewMode && mounted) {
      setState(() {
        _future = _load();
        _enrollmentsFuture = _loadEnrollments();
      });
    }
  }

  Future<void> _openDocument(String url) async {
    final uri = _resolveDocumentUri(url);
    if (uri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid document URL.')));
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open document.')));
    }
  }

  Future<void> _openExternalLink(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid external link.')));
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open link.')));
    }
  }

  Future<void> _markComplete(int lessonId) async {
    if (widget.reviewMode) return;
    setState(() => _marking = true);
    try {
      final session = await SessionStore().get();
      if (session == null) return;
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.completeLesson(enrollmentId: widget.enrollmentId, lessonId: lessonId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lesson marked complete')));
      setState(() => _future = _load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  Future<void> _checkCompletion() async {
    try {
      final session = await SessionStore().get();
      if (session == null) return;
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final result = await client.checkEnrollmentCompletion(widget.enrollmentId);
      if (!mounted) return;
      final msg = (result['message'] ?? result['status'] ?? 'Checked').toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openQuizForLesson(int lessonId) async {
    setState(() => _quizBusy = true);
    try {
      final session = await SessionStore().get();
      if (session == null) return;
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      final quiz = await client.getQuizByLesson(lessonId);
      if (!mounted) return;
      final answers = <int, int>{};
      final submitted = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (context) {
          return StatefulBuilder(
            builder: (context, setSheetState) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(quiz.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        ...quiz.questions.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final q = entry.value;
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${idx + 1}. ${q.question}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: q.options.asMap().entries.map((opt) {
                                      final selected = answers[idx] == opt.key;
                                      return ChoiceChip(
                                        label: Text(opt.value),
                                        selected: selected,
                                        onSelected: (_) => setSheetState(() => answers[idx] = opt.key),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () async {
                            final payload = List<int>.generate(quiz.questions.length, (i) => answers[i] ?? -1);
                            await client.submitQuiz(
                              lessonId: lessonId,
                              quizId: quiz.id ?? 0,
                              answers: payload,
                              enrollmentId: widget.reviewMode ? null : widget.enrollmentId,
                            );
                            if (!context.mounted) return;
                            Navigator.of(context).pop(true);
                          },
                          child: const Text('Submit Quiz'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );
      if (submitted == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.reviewMode
                  ? 'Quiz retake submitted. Certificate will not be changed in review mode.'
                  : 'Quiz submitted successfully',
            ),
          ),
        );
        setState(() {
          _future = _load();
          _enrollmentsFuture = _loadEnrollments();
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _quizBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reviewMode ? 'Review Course' : 'Learn Course'),
        actions: [
          IconButton(
            onPressed: _checkCompletion,
            icon: const Icon(Icons.check_circle_outline),
            tooltip: 'Check completion',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: FutureBuilder<List<LessonDTO>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(label: 'Loading lessons...');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Failed to load lessons.\n${snapshot.error}',
              onRetry: () => setState(() => _future = _load()),
            );
          }
          final lessons = snapshot.data ?? <LessonDTO>[];
          if (lessons.isEmpty) {
            return const EmptyView(message: 'No lessons found for this course.');
          }
          return FutureBuilder<List<UserTrainingDTO>>(
            future: _enrollmentsFuture,
            builder: (context, enrollmentSnapshot) {
              final enrollments = enrollmentSnapshot.data ?? const <UserTrainingDTO>[];
              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: lessons.length + 1,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return _EnrolledCoursesCard(
                      enrollments: enrollments,
                      currentEnrollmentId: widget.enrollmentId,
                    );
                  }
                  final lesson = lessons[i - 1];
                  final lessonId = lesson.lessonId ?? lesson.id;
                  final videoUrl = lesson.videoUrl;
                  final ready = _videoReady(lesson);
                  final canComplete = _canComplete(lesson);
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lesson.title.isEmpty ? 'Lesson #${lessonId ?? '-'}' : lesson.title,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(lesson.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (videoUrl != null && videoUrl.trim().isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: () => _openVideo(lesson),
                                  icon: Icon(ready ? Icons.replay_outlined : Icons.play_circle_outline),
                                  label: Text(ready ? 'Replay Video' : 'Watch Video'),
                                ),
                              if (lesson.documentUrl != null && lesson.documentUrl!.trim().isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: ready ? () => _openDocument(lesson.documentUrl!) : null,
                                  icon: const Icon(Icons.description_outlined),
                                  label: const Text('Document'),
                                ),
                              if (lesson.externalLink != null && lesson.externalLink!.trim().isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: ready ? () => _openExternalLink(lesson.externalLink!) : null,
                                  icon: const Icon(Icons.link_outlined),
                                  label: const Text('Reference Link'),
                                ),
                              if (lesson.hasQuiz)
                                OutlinedButton.icon(
                                  onPressed: (_quizBusy || lessonId == null || !ready) ? null : () => _openQuizForLesson(lessonId),
                                  icon: const Icon(Icons.quiz_outlined),
                                  label: Text(widget.reviewMode
                                      ? 'Retake Quiz'
                                      : (lesson.quizPassed ? 'Review Quiz' : 'Take Quiz')),
                                ),
                              if (!widget.reviewMode)
                                FilledButton.tonalIcon(
                                  onPressed: (_marking || lessonId == null || (!lesson.completed && !canComplete))
                                      ? null
                                      : () => _markComplete(lessonId),
                                  icon: Icon(lesson.completed ? Icons.check_circle : Icons.done),
                                  label: Text(lesson.completed ? 'Completed' : 'Mark Complete'),
                                ),
                              if (!widget.reviewMode && lesson.hasMandatoryResources && !lesson.resourcesCompleted && lessonId != null)
                                OutlinedButton.icon(
                                  onPressed: !ready ? null : () async {
                                    try {
                                      final session = await SessionStore().get();
                                      if (session == null) return;
                                      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
                                      await client.markLessonResourcesComplete(
                                        enrollmentId: widget.enrollmentId,
                                        lessonId: lessonId,
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Resources marked as reviewed')),
                                      );
                                      setState(() => _future = _load());
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Mark Resources Reviewed'),
                                ),
                            ],
                          ),
                          if (!widget.reviewMode && !ready) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: const [
                                Icon(Icons.lock_outline, size: 14, color: Colors.orange),
                                SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Watch the full video to unlock the quiz, resources and completion.',
                                    style: TextStyle(fontSize: 12, color: Colors.orange),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (!widget.reviewMode && lesson.hasQuiz && !lesson.quizPassed && !lesson.completed) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: const [
                                Icon(Icons.info_outline, size: 14, color: Colors.deepPurple),
                                SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Pass the quiz to finish this lesson.',
                                    style: TextStyle(fontSize: 12, color: Colors.deepPurple),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (lesson.transcript != null && lesson.transcript!.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: const Text('Transcript / Notes'),
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    lesson.transcript!,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _EnrolledCoursesCard extends StatelessWidget {
  final List<UserTrainingDTO> enrollments;
  final int currentEnrollmentId;

  const _EnrolledCoursesCard({
    required this.enrollments,
    required this.currentEnrollmentId,
  });

  bool _isCompleted(UserTrainingDTO item) => item.status.toUpperCase() == 'COMPLETED';

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Enrolled Courses',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text('Open any enrolled course to resume learning or review and retake quizzes.'),
            const SizedBox(height: 10),
            if (enrollments.isEmpty)
              const Text('No enrolled courses found.')
            else
              ...enrollments.map((item) {
                final enrollmentId = item.id;
                final current = enrollmentId != null && enrollmentId == currentEnrollmentId;
                final completed = _isCompleted(item);
                final title = item.trainingTitle ?? 'Training #${item.trainingId}';
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(
                      completed ? Icons.workspace_premium_outlined : Icons.menu_book_outlined,
                      color: completed ? Colors.green : null,
                    ),
                    title: Text(title),
                    subtitle: Text('Status: ${item.status} • ${(item.progressPercentage).toStringAsFixed(0)}%'),
                    trailing: current
                        ? const Chip(label: Text('Current'))
                        : FilledButton.tonal(
                            onPressed: enrollmentId == null
                                ? null
                                : () {
                                    if (completed) {
                                      context.push('/cahw/review-course/$enrollmentId');
                                    } else {
                                      context.push('/cahw/learn/${item.trainingId}/$enrollmentId');
                                    }
                                  },
                            child: Text(completed ? 'Review' : 'Resume'),
                          ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _LessonVideoPlayer extends StatefulWidget {
  final Uri uri;
  final bool blockSeek;
  final Future<void> Function(int seconds)? onProgress;
  final VoidCallback? onWatched;

  const _LessonVideoPlayer({
    required this.uri,
    this.blockSeek = false,
    this.onProgress,
    this.onWatched,
  });

  @override
  State<_LessonVideoPlayer> createState() => _LessonVideoPlayerState();
}

class _LessonVideoPlayerState extends State<_LessonVideoPlayer> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;
  int _maxWatched = 0;
  int _lastReported = 0;
  bool _watchedFired = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.networkUrl(widget.uri);
      await c.initialize();
      await c.setLooping(false);
      c.addListener(_onTick);
      setState(() {
        _controller = c;
        _loading = false;
      });
      await c.play();
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _onTick() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final current = c.value.position.inSeconds;
    final duration = c.value.duration.inSeconds;

    // Block forward seeking past the furthest watched point (2s tolerance).
    if (widget.blockSeek && current > _maxWatched + 2) {
      c.seekTo(Duration(seconds: _maxWatched));
      return;
    }
    if (current > _maxWatched) _maxWatched = current;

    // Report progress at ~4s intervals.
    if (widget.onProgress != null && current - _lastReported >= 4) {
      _lastReported = current;
      widget.onProgress!.call(current);
    }

    // Mark watched when within last 2 seconds (or ended).
    if (!_watchedFired && duration > 0 && (duration - current) <= 2) {
      _watchedFired = true;
      widget.onProgress?.call(duration);
      widget.onWatched?.call();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lesson Video'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Could not play this video.\n$_error\n\nURL: ${widget.uri}',
                      textAlign: TextAlign.center,
                    ),
                  )
                : c == null || !c.value.isInitialized
                    ? const Text('Video unavailable.')
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AspectRatio(
                            aspectRatio: c.value.aspectRatio == 0 ? (16 / 9) : c.value.aspectRatio,
                            child: VideoPlayer(c),
                          ),
                          const SizedBox(height: 12),
                          VideoProgressIndicator(c, allowScrubbing: !widget.blockSeek),
                          if (widget.blockSeek)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text('Seeking forward is disabled until you finish watching.',
                                  style: TextStyle(fontSize: 11, color: Colors.white70)),
                            ),
                          const SizedBox(height: 12),
                          IconButton(
                            iconSize: 40,
                            icon: Icon(c.value.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill),
                            onPressed: () {
                              if (c.value.isPlaying) {
                                c.pause();
                              } else {
                                c.play();
                              }
                              setState(() {});
                            },
                          ),
                        ],
                      ),
      ),
    );
  }
}

