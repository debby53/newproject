import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

/// Shared schedule-visit screen. Farmers request a vet visit; vets schedule a farm visit.
class ScheduleVisitScreen extends StatefulWidget {
  const ScheduleVisitScreen({super.key, required this.role});

  final String role;

  @override
  State<ScheduleVisitScreen> createState() => _ScheduleVisitScreenState();
}

class _ScheduleVisitScreenState extends State<ScheduleVisitScreen> {
  bool _loading = true;
  String? _error;
  List<VisitDTO> _visits = const [];
  String _search = '';
  UserSession? _session;
  UserDTO? _me;

  bool get _isVet => widget.role == 'veterinarian';

  @override
  void initState() {
    super.initState();
    _load();
  }

  ApiClient _client() => ApiClient(baseUrl: defaultApiBase, token: _session?.token);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _session ??= await SessionStore().get();
      if (_session == null) throw Exception('Not signed in');
      final client = _client();
      _me ??= await client.getUserById(_session!.userId);
      final visits = _isVet
          ? await client.getVisitsByVeterinarian(_session!.userId)
          : await client.getVisitsByFarmer(_session!.userId);
      final enriched = await _enrich(client, visits);
      if (!mounted) return;
      setState(() {
        _visits = enriched;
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

  Future<List<VisitDTO>> _enrich(ApiClient client, List<VisitDTO> visits) async {
    final users = <int, UserDTO>{};
    final animals = <int, AnimalDTO>{};
    final out = <VisitDTO>[];
    for (final v in visits) {
      String? farmerName = v.farmerName;
      String? vetName = v.veterinarianName;
      String? animalName = v.animalName;
      try {
        users[v.farmerId] ??= await client.getUserById(v.farmerId);
        farmerName = users[v.farmerId]?.name;
      } catch (_) {}
      try {
        users[v.veterinarianId] ??= await client.getUserById(v.veterinarianId);
        vetName = users[v.veterinarianId]?.name;
      } catch (_) {}
      if (v.animalId != null) {
        try {
          animals[v.animalId!] ??= await client.getAnimalById(v.animalId!);
          animalName = animals[v.animalId!]?.name;
        } catch (_) {}
      }
      out.add(VisitDTO(
        id: v.id,
        caseId: v.caseId,
        veterinarianId: v.veterinarianId,
        farmerId: v.farmerId,
        animalId: v.animalId,
        scheduledDate: v.scheduledDate,
        purpose: v.purpose,
        notes: v.notes,
        status: v.status,
        location: v.location,
        farmerName: farmerName,
        veterinarianName: vetName,
        animalName: animalName,
      ));
    }
    return out;
  }

  List<VisitDTO> get _filtered {
    if (_search.isEmpty) return _visits;
    final q = _search.toLowerCase();
    return _visits.where((v) =>
        (v.farmerName ?? '').toLowerCase().contains(q) ||
        (v.veterinarianName ?? '').toLowerCase().contains(q) ||
        (v.animalName ?? '').toLowerCase().contains(q) ||
        (v.purpose ?? '').toLowerCase().contains(q)).toList();
  }

  Future<void> _openForm() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _VisitForm(
        isVet: _isVet,
        me: _me!,
        client: _client(),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _complete(VisitDTO v) async {
    if (v.id == null) return;
    try {
      await _client().completeVisit(v.id!);
      await _load();
    } catch (e) {
      _err(e);
    }
  }

  Future<void> _cancel(VisitDTO v) async {
    if (v.id == null) return;
    try {
      await _client().cancelVisit(v.id!);
      await _load();
    } catch (e) {
      _err(e);
    }
  }

  Future<void> _delete(VisitDTO v) async {
    if (v.id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete visit?'),
        content: const Text('This will permanently remove the scheduled visit.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.destructive)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _client().deleteVisit(v.id!);
      await _load();
    } catch (e) {
      _err(e);
    }
  }

  void _err(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }

  Color _statusColor(String? status) {
    switch ((status ?? '').toUpperCase()) {
      case 'COMPLETED':
        return const Color(0xFF15803D);
      case 'CANCELLED':
        return AppColors.destructive;
      case 'SCHEDULED':
        return const Color(0xFF2563EB);
      default:
        return AppColors.textMuted;
    }
  }

  String _fmtDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final local = d.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Visit')),
      drawer: const AppDrawer(),
      floatingActionButton: _loading || _error != null || _me == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _openForm,
              icon: const Icon(Icons.add),
              label: const Text('Schedule'),
            ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading visits...');
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final filtered = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _search = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Search visits...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? ListView(children: const [
                    SizedBox(height: 80),
                    EmptyView(message: 'No visits scheduled yet.', icon: Icons.event_busy),
                  ])
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final v = filtered[index];
                      final isScheduled = (v.status ?? '').toUpperCase() == 'SCHEDULED';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _isVet ? (v.farmerName ?? 'Farmer') : (v.veterinarianName ?? 'Veterinarian'),
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _statusColor(v.status).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(v.status ?? 'SCHEDULED',
                                        style: TextStyle(color: _statusColor(v.status), fontWeight: FontWeight.w700, fontSize: 12)),
                                  ),
                                ],
                              ),
                              if ((v.animalName ?? '').isNotEmpty && v.animalName != 'Unknown')
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text('Animal: ${v.animalName}', style: const TextStyle(color: AppColors.textMuted)),
                                ),
                              if ((v.purpose ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(v.purpose!),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today, size: 14, color: AppColors.textMuted),
                                  const SizedBox(width: 6),
                                  Text(_fmtDate(v.scheduledDate), style: const TextStyle(fontSize: 13)),
                                ],
                              ),
                              if ((v.location ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.place_outlined, size: 14, color: AppColors.textMuted),
                                      const SizedBox(width: 6),
                                      Expanded(child: Text(v.location!, style: const TextStyle(fontSize: 13))),
                                    ],
                                  ),
                                ),
                              if ((v.notes ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text('Notes: ${v.notes}', style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                                ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (isScheduled) ...[
                                    TextButton.icon(
                                      onPressed: () => _complete(v),
                                      icon: const Icon(Icons.check, size: 18, color: Color(0xFF15803D)),
                                      label: const Text('Complete', style: TextStyle(color: Color(0xFF15803D))),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _cancel(v),
                                      icon: const Icon(Icons.block, size: 18, color: AppColors.destructive),
                                      label: const Text('Cancel', style: TextStyle(color: AppColors.destructive)),
                                    ),
                                  ],
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.textMuted),
                                    onPressed: () => _delete(v),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _VisitForm extends StatefulWidget {
  const _VisitForm({required this.isVet, required this.me, required this.client});

  final bool isVet;
  final UserDTO me;
  final ApiClient client;

  @override
  State<_VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<_VisitForm> {
  final _formKey = GlobalKey<FormState>();
  final _purpose = TextEditingController();
  final _notes = TextEditingController();
  final _location = TextEditingController();
  DateTime _date = DateTime.now();
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  bool _loadingPeople = true;
  List<UserDTO> _people = const []; // counterpart users (vets for farmer, farmers for vet)
  int? _counterpartId;
  List<AnimalDTO> _animals = const [];
  int? _animalId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _location.text = widget.me.locationId != null ? '' : '';
    _loadPeople();
  }

  @override
  void dispose() {
    _purpose.dispose();
    _notes.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _loadPeople() async {
    try {
      final users = await widget.client.getActiveUsers();
      final wantRole = widget.isVet ? 'farmer' : 'veterinarian';
      var people = users.where((u) => u.id != null && u.role.toLowerCase() == wantRole).toList();
      // Prefer same-location matches when known.
      if (widget.me.locationId != null) {
        final sameLoc = people.where((u) => u.locationId == widget.me.locationId).toList();
        if (sameLoc.isNotEmpty) people = sameLoc;
      }
      List<AnimalDTO> animals = const [];
      if (!widget.isVet) {
        try {
          animals = await widget.client.getAnimalsByFarmer(widget.me.id!);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _people = people;
        _animals = animals;
        _loadingPeople = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingPeople = false);
    }
  }

  Future<void> _loadFarmerAnimals(int farmerId) async {
    try {
      final animals = await widget.client.getAnimalsByFarmer(farmerId);
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _animalId = null;
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_counterpartId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.isVet ? 'Select a farmer.' : 'Select a veterinarian.')),
      );
      return;
    }
    setState(() => _saving = true);
    final scheduled = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    final visit = VisitDTO(
      veterinarianId: widget.isVet ? widget.me.id! : _counterpartId!,
      farmerId: widget.isVet ? _counterpartId! : widget.me.id!,
      animalId: _animalId,
      scheduledDate: scheduled.toUtc().toIso8601String(),
      purpose: _purpose.text.trim(),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      status: 'SCHEDULED',
    );
    try {
      await widget.client.createVisit(visit);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Schedule Visit', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (_loadingPeople)
                  const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
                else ...[
                  DropdownButtonFormField<int>(
                    initialValue: _counterpartId,
                    decoration: InputDecoration(
                      labelText: widget.isVet ? 'Farmer *' : 'Veterinarian *',
                      border: const OutlineInputBorder(),
                    ),
                    items: _people
                        .map((u) => DropdownMenuItem<int>(value: u.id, child: Text(u.name)))
                        .toList(),
                    onChanged: (id) {
                      setState(() => _counterpartId = id);
                      if (widget.isVet && id != null) _loadFarmerAnimals(id);
                    },
                  ),
                  if (_people.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        widget.isVet ? 'No farmers found.' : 'No veterinarians found in your sector.',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (_animals.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: _animalId,
                      decoration: const InputDecoration(labelText: 'Animal (optional)', border: OutlineInputBorder()),
                      items: _animals
                          .where((a) => a.id != null)
                          .map((a) => DropdownMenuItem<int>(value: a.id, child: Text('${a.name} (${a.type})')))
                          .toList(),
                      onChanged: (id) => setState(() => _animalId = id),
                    ),
                  if (_animals.isNotEmpty) const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime.now().subtract(const Duration(days: 1)),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) setState(() => _date = picked);
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Date *', border: OutlineInputBorder()),
                          child: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showTimePicker(context: context, initialTime: _time);
                          if (picked != null) setState(() => _time = picked);
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'Time *', border: OutlineInputBorder()),
                          child: Text(_time.format(context)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _purpose,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Purpose *', border: OutlineInputBorder(), alignLabelWithHint: true),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(labelText: 'Location', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Notes', border: OutlineInputBorder(), alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Schedule Visit'),
                ),
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
