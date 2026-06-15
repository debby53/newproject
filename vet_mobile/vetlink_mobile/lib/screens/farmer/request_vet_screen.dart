import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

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
  String _severity = 'medium'; // low|medium|high|critical

  List<AnimalDTO> _animals = <AnimalDTO>[];
  AnimalDTO? _selectedAnimal;

  final List<File> _pickedFiles = <File>[];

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

  int _mapSeverityToInt(String severity) {
    switch (severity) {
      case 'low':
        return 3;
      case 'high':
        return 8;
      case 'critical':
        return 10;
      case 'medium':
      default:
        return 5;
    }
  }

  Future<void> _pickMedia() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'mp4', 'mov', 'avi', 'webm'],
    );
    if (result == null) return;
    final files = result.paths.whereType<String>().map((p) => File(p)).toList();
    if (!mounted) return;
    setState(() => _pickedFiles.addAll(files));
  }

  void _removeFile(int index) {
    setState(() => _pickedFiles.removeAt(index));
  }

  Future<void> _submitCase() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAnimal?.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select an animal first.')));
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
      ]..removeWhere((part) => part.isEmpty);

      final created = await client.createCase(
        CaseDTO(
          farmerId: session.userId,
          animalId: _selectedAnimal!.id!,
          title: _issueController.text.trim(),
          description: descriptionParts.join('\n\n'),
          caseType: _selectedAnimal!.type,
          severity: _mapSeverityToInt(_severity),
          status: 'OPEN',
        ),
      );

      final caseId = created.id;
      if (caseId == null) {
        throw Exception('Case was created but no case ID was returned');
      }

      for (final file in List<File>.from(_pickedFiles)) {
        await client.uploadCaseMedia(caseId: caseId, file: file, userId: session.userId);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _pickedFiles.isEmpty
                ? 'Case submitted successfully'
                : 'Case submitted with photos/videos attached',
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
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report a Case')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isLoadingAnimals)
                    const LinearProgressIndicator()
                  else
                    DropdownButtonFormField<AnimalDTO>(
                      initialValue: _selectedAnimal,
                      decoration: const InputDecoration(labelText: 'Animal'),
                      items: _animals
                          .map((animal) => DropdownMenuItem(value: animal, child: Text('${animal.name} (${animal.type})')))
                          .toList(),
                      onChanged: (value) => setState(() => _selectedAnimal = value),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _issueController,
                    decoration: const InputDecoration(labelText: 'Main issue', hintText: 'E.g., Cow not eating'),
                    validator: (value) => (value == null || value.trim().isEmpty) ? 'Please enter the main issue' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('duration-$_duration'),
                    initialValue: _duration.isEmpty ? null : _duration,
                    decoration: const InputDecoration(labelText: 'Duration'),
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
                    decoration: const InputDecoration(labelText: 'Severity'),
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
                    decoration: const InputDecoration(labelText: 'Detailed description', hintText: 'Describe what you are observing...'),
                    validator: (value) => (value == null || value.trim().isEmpty) ? 'Please provide a description' : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Photos & Videos (optional)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Add media now. Everything is submitted together as one case report.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _pickMedia,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Add photos/videos'),
                  ),
                  if (_pickedFiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...List.generate(_pickedFiles.length, (index) {
                      final file = _pickedFiles[index];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.insert_drive_file_outlined),
                        title: Text(file.path.split(Platform.pathSeparator).last),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: _isSubmitting ? null : () => _removeFile(index),
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isSubmitting ? null : _submitCase,
                    child: _isSubmitting
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text(_pickedFiles.isEmpty ? 'Submit Case' : 'Submit Case with Media'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
