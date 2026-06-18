import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';

class RequestVetScreen extends StatefulWidget {
  const RequestVetScreen({super.key});

  @override
  State<RequestVetScreen> createState() => _RequestVetScreenState();
}

class _RequestVetScreenState extends State<RequestVetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _issueController = TextEditingController();
  final _descController = TextEditingController();

  bool _isSubmitting = false;
  bool _isLoadingAnimals = true;

  String _duration = '';
  String _severity = 'medium';

  List<AnimalDTO> _animals = <AnimalDTO>[];
  AnimalDTO? _selectedAnimal;

  // Each entry: {'file': File, 'isVideo': bool}
  final List<Map<String, dynamic>> _mediaFiles = [];

  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadAnimals();
  }

  @override
  void dispose() {
    _issueController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _loadAnimals() async {
    final session = await SessionStore().get();
    if (session == null) return;
    final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
    try {
      final animals = await client.getAnimalsByFarmer(session.userId);
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _selectedAnimal = animals.isNotEmpty ? animals.first : null;
        _isLoadingAnimals = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingAnimals = false);
    }
  }

  double _mapSeverityToValue(String severity) {
    switch (severity) {
      case 'low': return 2.5;
      case 'high': return 7.5;
      case 'critical': return 10;
      case 'medium':
      default: return 5;
    }
  }

  bool _isVideoPath(String path) {
    final ext = path.toLowerCase().split('.').last;
    return ['mp4', 'mov', 'avi', 'webm', 'mkv', '3gp'].contains(ext);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _addFiles(List<File> files) {
    final added = files.map((f) => {'file': f, 'isVideo': _isVideoPath(f.path)}).toList();
    setState(() => _mediaFiles.addAll(added));
  }

  Future<void> _pickFromCamera() async {
    final picked = await _imagePicker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (picked == null) return;
    _addFiles([File(picked.path)]);
  }

  Future<void> _pickFromGallery() async {
    final picked = await _imagePicker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;
    _addFiles(picked.map((x) => File(x.path)).toList());
  }

  Future<void> _pickVideos() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: const ['mp4', 'mov', 'avi', 'webm', 'mkv', '3gp'],
    );
    if (result == null) return;
    _addFiles(result.paths.whereType<String>().map((p) => File(p)).toList());
  }

  void _removeMedia(int index) {
    setState(() => _mediaFiles.removeAt(index));
  }

  Future<void> _submitCase() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAnimal?.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an animal first.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final session = await SessionStore().get();
    if (session == null) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      return;
    }

    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);

      final descriptionParts = <String>[
        _descController.text.trim(),
        if (_duration.isNotEmpty) 'Duration: $_duration',
      ]..removeWhere((p) => p.isEmpty);

      final created = await client.createCase(
        CaseDTO(
          farmerId: session.userId,
          animalId: _selectedAnimal!.id!,
          title: _issueController.text.trim(),
          description: descriptionParts.join('\n\n'),
          caseType: _selectedAnimal!.type,
          severity: _mapSeverityToValue(_severity),
          status: 'OPEN',
        ),
      );

      final caseId = created.id;
      if (caseId == null) {
        throw Exception('Case was created but no case ID was returned');
      }

      for (final entry in List<Map<String, dynamic>>.from(_mediaFiles)) {
        final file = entry['file'] as File;
        await client.uploadCaseMedia(caseId: caseId, file: file, userId: session.userId);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _mediaFiles.isEmpty
                ? 'Case submitted successfully'
                : 'Case submitted with ${_mediaFiles.length} photo${_mediaFiles.length == 1 ? '' : 's/videos'} attached',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showAddMediaSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Text(
                'Add Photos or Videos',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _SheetOption(
                icon: Icons.camera_alt,
                color: AppColors.primary,
                title: 'Take a photo',
                subtitle: 'Use camera to capture now',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFromCamera();
                },
              ),
              const SizedBox(height: 10),
              _SheetOption(
                icon: Icons.photo_library,
                color: Colors.indigo,
                title: 'Choose from gallery',
                subtitle: 'Select photos from your device',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFromGallery();
                },
              ),
              const SizedBox(height: 10),
              _SheetOption(
                icon: Icons.videocam,
                color: Colors.purple,
                title: 'Add a video',
                subtitle: 'Select video file (MP4, MOV, etc.)',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickVideos();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report a Case')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Animal selection
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Animal Details',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      if (_isLoadingAnimals)
                        const LinearProgressIndicator()
                      else
                        DropdownButtonFormField<AnimalDTO>(
                          initialValue: _selectedAnimal,
                          decoration: const InputDecoration(labelText: 'Select animal', border: OutlineInputBorder()),
                          items: _animals
                              .map((animal) => DropdownMenuItem(
                                    value: animal,
                                    child: Text('${animal.name} (${animal.type})'),
                                  ))
                              .toList(),
                          onChanged: (value) => setState(() => _selectedAnimal = value),
                          validator: (v) => v == null ? 'Please select an animal' : null,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Issue Details
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Issue Details',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _issueController,
                        decoration: const InputDecoration(
                          labelText: 'Main issue *',
                          hintText: 'E.g., Cow not eating',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter the main issue' : null,
                      ),
                      const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                        key: ValueKey('duration-$_duration'),
                        initialValue: _duration.isEmpty ? null : _duration,
                        decoration: const InputDecoration(
                          labelText: 'Duration *',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'less-than-24h', child: Text('Less than 24 hours')),
                          DropdownMenuItem(value: '1-3-days', child: Text('1–3 days')),
                          DropdownMenuItem(value: '3-7-days', child: Text('3–7 days')),
                          DropdownMenuItem(value: 'more-than-week', child: Text('More than a week')),
                        ],
                        onChanged: (v) => setState(() => _duration = v ?? ''),
                        validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('severity-$_severity'),
                        initialValue: _severity,
                        decoration: const InputDecoration(
                          labelText: 'Severity',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'low', child: Text('Low')),
                          DropdownMenuItem(value: 'medium', child: Text('Medium')),
                          DropdownMenuItem(value: 'high', child: Text('High')),
                          DropdownMenuItem(value: 'critical', child: Text('Critical')),
                        ],
                        onChanged: (v) => setState(() => _severity = v ?? 'medium'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descController,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Detailed description *',
                          hintText: 'Describe what you are observing...',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Please provide a description' : null,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Media upload card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Photos & Videos',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: const Text(
                              'Optional',
                              style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Attach photos or videos to help the vet understand the issue better. All media is submitted together with the case.',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 14),

                      // Upload zone tap target
                      GestureDetector(
                        onTap: _isSubmitting ? null : _showAddMediaSheet,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              width: 1.5,
                              strokeAlign: BorderSide.strokeAlignInside,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.add_photo_alternate_outlined, size: 38, color: AppColors.primary.withValues(alpha: 0.7)),
                              const SizedBox(height: 8),
                              const Text(
                                'Tap to add photos or videos',
                                style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Camera · Gallery · Video files',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Image/video previews
                      if (_mediaFiles.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildMediaGrid(),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Submit button
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _submitCase,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  _isSubmitting
                      ? (_mediaFiles.isEmpty ? 'Submitting...' : 'Uploading media...')
                      : (_mediaFiles.isEmpty ? 'Submit Case' : 'Submit Case with ${_mediaFiles.length} photo${_mediaFiles.length == 1 ? '' : 's/videos'}'),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_mediaFiles.length} file${_mediaFiles.length == 1 ? '' : 's'} selected',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1,
          ),
          itemCount: _mediaFiles.length,
          itemBuilder: (context, index) {
            final entry = _mediaFiles[index];
            final file = entry['file'] as File;
            final isVideo = entry['isVideo'] as bool;
            final name = file.path.split(Platform.pathSeparator).last;
            int fileSize = 0;
            try {
              fileSize = file.lengthSync();
            } catch (_) {}

            return Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: isVideo
                      ? Container(
                          color: Colors.purple.shade50,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.videocam, color: Colors.purple, size: 32),
                              const SizedBox(height: 4),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 9, color: Colors.purple),
                                ),
                              ),
                              if (fileSize > 0)
                                Text(
                                  _formatBytes(fileSize),
                                  style: TextStyle(fontSize: 9, color: Colors.purple.shade300),
                                ),
                            ],
                          ),
                        )
                      : Image.file(
                          file,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Container(
                            color: Colors.blue.shade50,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.image_outlined, color: Colors.blue, size: 32),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 9, color: Colors.blue),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
                // File size badge bottom-left
                if (!isVideo && fileSize > 0)
                  Positioned(
                    bottom: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _formatBytes(fileSize),
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                // Remove button top-right
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: _isSubmitting ? null : () => _removeMedia(index),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, color: Colors.white, size: 14),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SheetOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}
