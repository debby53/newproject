import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

/// Advisory categories shared with the web app (`AdvisoryCategory`).
const List<String> kAdvisoryCategories = ['RATION', 'TREATMENT', 'TIPS', 'OUTBREAK'];

String advisoryCategoryLabel(String category) {
  switch (category.toUpperCase()) {
    case 'TREATMENT':
      return 'Treatment Guide';
    case 'TIPS':
      return 'Health Tips';
    case 'OUTBREAK':
      return 'Outbreaks';
    case 'RATION':
      return 'Feed & Rations';
    default:
      return category;
  }
}

/// Shared advisories experience used by farmer, CAHW, and veterinarian.
///
/// Mirrors the web `Advisories` page: a tabbed view over the real advisory feed
/// (RATION / TREATMENT / TIPS / OUTBREAK) plus derived disease-outbreak cases.
/// Veterinarians get full create/edit/delete management.
class AdvisoriesView extends StatefulWidget {
  const AdvisoriesView({super.key, required this.role});

  final String role;

  @override
  State<AdvisoriesView> createState() => _AdvisoriesViewState();
}

class _AdvisoriesViewState extends State<AdvisoriesView> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  String? _error;
  String _search = '';
  List<AdvisoryDTO> _advisories = const [];
  List<CaseDTO> _outbreakCases = const [];
  UserSession? _session;

  bool get _canManage => widget.role.toLowerCase() == 'veterinarian' || widget.role.toLowerCase() == 'admin';
  bool get _isFarmer => widget.role.toLowerCase() == 'farmer';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  ApiClient _client() => ApiClient(baseUrl: defaultApiBase, token: _session?.token);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _session ??= await SessionStore().get();
      final client = _client();
      final advisories = await client.getAdvisories();
      List<CaseDTO> outbreaks = const [];
      try {
        outbreaks = await _loadOutbreakCases(client);
      } catch (_) {
        outbreaks = const [];
      }
      if (!mounted) return;
      setState(() {
        _advisories = advisories;
        _outbreakCases = outbreaks;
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

  Future<List<CaseDTO>> _loadOutbreakCases(ApiClient client) async {
    final userId = _session?.userId ?? 0;
    List<CaseDTO> cases;
    final role = widget.role.toLowerCase();
    if (role == 'farmer' && userId != 0) {
      cases = await client.getCasesByFarmer(userId);
    } else if (role == 'cahw' && userId != 0) {
      cases = await client.getCasesByCAHWLocation(userId);
    } else {
      cases = await client.getAllCases();
    }
    return cases.where((c) {
      final status = (c.status ?? '').toUpperCase();
      final active = !['COMPLETED', 'RESOLVED', 'CLOSED'].contains(status);
      return c.severity >= 8 && active;
    }).toList();
  }

  List<AdvisoryDTO> _byCategory(String category) =>
      _advisories.where((a) => a.category.toUpperCase() == category.toUpperCase()).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Advisories'),
        bottom: _loading || _error != null
            ? null
            : TabBar(
                controller: _tabs,
                isScrollable: true,
                tabs: [
                  const Tab(text: 'Feed & Rations'),
                  const Tab(text: 'Treatment Guide'),
                  const Tab(text: 'Health Tips'),
                  Tab(text: 'Outbreaks (${_byCategory('OUTBREAK').length + _outbreakCases.length})'),
                ],
              ),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: _canManage && !_loading && _error == null
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Add Advisory'),
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading advisories...');
    if (_error != null) return ErrorView(message: 'Failed to load advisories.\n$_error', onRetry: _load);
    return TabBarView(
      controller: _tabs,
      children: [
        _buildRationTab(),
        _buildTreatmentTab(),
        _buildTipsTab(),
        _buildOutbreakTab(),
      ],
    );
  }

  Widget _buildRationTab() {
    final items = _byCategory('RATION');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_isFarmer)
            Card(
              color: const Color(0xFFFFF8E1),
              child: ListTile(
                title: const Text('Smart Feed Advisor', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('Calculate tailored feed rations for your animals.'),
                trailing: OutlinedButton(
                  onPressed: () => context.push('/shared/rations'),
                  child: const Text('Open'),
                ),
              ),
            ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: Text('No feed & ration advisories yet.')),
            )
          else
            ...items.map((a) => _advisoryCard(
                  a,
                  accent: const Color(0xFFF59E0B),
                  body: Text(a.content ?? ''),
                )),
        ],
      ),
    );
  }

  Widget _buildTreatmentTab() {
    final filtered = _byCategory('TREATMENT').where((a) {
      if (_search.isEmpty) return true;
      return a.title.toLowerCase().contains(_search) || (a.symptoms ?? '').toLowerCase().contains(_search);
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Search treatments by name or symptom...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyView(message: 'No treatment guides found.')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) {
                      final a = filtered[i];
                      return _advisoryCard(
                        a,
                        accent: AppColors.primary,
                        body: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _labeledBlock('Symptoms', a.symptoms, const Color(0xFFB91C1C), const Color(0xFFFFF1F2)),
                            const SizedBox(height: 8),
                            _labeledBlock('Recommended Treatment', a.treatment, const Color(0xFF15803D), const Color(0xFFEAFBF3)),
                            const SizedBox(height: 8),
                            _labeledBlock('Prevention', a.prevention, const Color(0xFF1D4ED8), const Color(0xFFEFF6FF)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildTipsTab() {
    final items = _byCategory('TIPS');
    if (items.isEmpty) return const EmptyView(message: 'No health tips yet.');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        itemBuilder: (context, i) => _advisoryCard(
          items[i],
          accent: const Color(0xFF7C3AED),
          leading: const Icon(Icons.favorite_outline, color: Color(0xFF7C3AED)),
          body: Text(items[i].content ?? ''),
        ),
      ),
    );
  }

  Widget _buildOutbreakTab() {
    final advisories = _byCategory('OUTBREAK');
    if (advisories.isEmpty && _outbreakCases.isEmpty) {
      return const EmptyView(message: 'No active outbreaks. All clear!');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ...advisories.map((a) => _advisoryCard(
                a,
                accent: const Color(0xFFDC2626),
                leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626)),
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((a.location ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Chip(label: Text(a.location!), visualDensity: VisualDensity.compact),
                      ),
                    Text(a.content ?? ''),
                  ],
                ),
              )),
          ..._outbreakCases.map((c) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFEA580C)),
                  title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${c.description}\nReported in: ${c.locationName ?? 'Unknown'}'),
                  isThreeLine: true,
                  trailing: Chip(label: Text('Severity ${c.severityDisplay}')),
                ),
              )),
        ],
      ),
    );
  }

  Widget _labeledBlock(String label, String? value, Color fg, Color bg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: fg)),
          const SizedBox(height: 4),
          Text((value ?? '').isEmpty ? '—' : value!, style: TextStyle(color: fg)),
        ],
      ),
    );
  }

  Widget _advisoryCard(AdvisoryDTO a, {required Color accent, Widget? leading, required Widget body}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (leading != null) ...[leading, const SizedBox(width: 8)],
                Expanded(
                  child: Text(a.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            body,
            if ((a.createdByName ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('By ${a.createdByName}', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ),
            if (_canManage)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _openForm(existing: a),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit'),
                    ),
                    TextButton.icon(
                      onPressed: () => _confirmDelete(a),
                      icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.destructive),
                      label: const Text('Delete', style: TextStyle(color: AppColors.destructive)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(AdvisoryDTO a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete advisory?'),
        content: Text('This will permanently remove "${a.title}".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.destructive)),
          ),
        ],
      ),
    );
    if (ok != true || a.id == null) return;
    try {
      await _client().deleteAdvisory(a.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Advisory removed')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openForm({AdvisoryDTO? existing}) async {
    final initialCategory = existing?.category.toUpperCase() ??
        (_tabs.index == 0
            ? 'RATION'
            : _tabs.index == 2
                ? 'TIPS'
                : _tabs.index == 3
                    ? 'OUTBREAK'
                    : 'TREATMENT');
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _AdvisoryForm(
        existing: existing,
        initialCategory: initialCategory,
        createdById: _session?.userId,
        client: _client(),
      ),
    );
    if (saved == true) await _load();
  }
}

class _AdvisoryForm extends StatefulWidget {
  const _AdvisoryForm({
    required this.existing,
    required this.initialCategory,
    required this.createdById,
    required this.client,
  });

  final AdvisoryDTO? existing;
  final String initialCategory;
  final int? createdById;
  final ApiClient client;

  @override
  State<_AdvisoryForm> createState() => _AdvisoryFormState();
}

class _AdvisoryFormState extends State<_AdvisoryForm> {
  final _formKey = GlobalKey<FormState>();
  late String _category;
  late final TextEditingController _title;
  late final TextEditingController _content;
  late final TextEditingController _symptoms;
  late final TextEditingController _treatment;
  late final TextEditingController _prevention;
  late final TextEditingController _location;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _category = (e?.category ?? widget.initialCategory).toUpperCase();
    _title = TextEditingController(text: e?.title ?? '');
    _content = TextEditingController(text: e?.content ?? '');
    _symptoms = TextEditingController(text: e?.symptoms ?? '');
    _treatment = TextEditingController(text: e?.treatment ?? '');
    _prevention = TextEditingController(text: e?.prevention ?? '');
    _location = TextEditingController(text: e?.location ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _symptoms.dispose();
    _treatment.dispose();
    _prevention.dispose();
    _location.dispose();
    super.dispose();
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final payload = AdvisoryDTO(
      id: widget.existing?.id,
      category: _category,
      title: _title.text.trim(),
      content: _content.text.trim().isEmpty ? null : _content.text.trim(),
      symptoms: _symptoms.text.trim().isEmpty ? null : _symptoms.text.trim(),
      treatment: _treatment.text.trim().isEmpty ? null : _treatment.text.trim(),
      prevention: _prevention.text.trim().isEmpty ? null : _prevention.text.trim(),
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      createdById: widget.createdById,
    );
    try {
      if (widget.existing?.id != null) {
        await widget.client.updateAdvisory(widget.existing!.id!, payload);
      } else {
        await widget.client.createAdvisory(payload);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing?.id != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEditing ? 'Edit Advisory' : 'Add Advisory',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                  items: kAdvisoryCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(advisoryCategoryLabel(c))))
                      .toList(),
                  onChanged: isEditing ? null : (v) => setState(() => _category = v ?? _category),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title *', border: OutlineInputBorder()),
                  validator: _req,
                ),
                const SizedBox(height: 12),
                if (_category == 'TREATMENT') ...[
                  _multiline(_symptoms, 'Symptoms *', validator: _req),
                  _multiline(_treatment, 'Recommended Treatment *', validator: _req),
                  _multiline(_prevention, 'Prevention *', validator: _req),
                ] else if (_category == 'OUTBREAK') ...[
                  _multiline(_content, 'Description *', validator: _req),
                  _multiline(_location, 'Location (optional)', maxLines: 1),
                ] else ...[
                  _multiline(_content, 'Content *', validator: _req),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isEditing ? 'Save Changes' : 'Publish Advisory'),
                ),
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _multiline(TextEditingController c, String label, {String? Function(String?)? validator, int maxLines = 3}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), alignLabelWithHint: true),
        validator: validator,
      ),
    );
  }
}
