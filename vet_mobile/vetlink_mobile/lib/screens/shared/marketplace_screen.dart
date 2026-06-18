import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';
import '../../widgets/app_drawer.dart';

const Map<String, String> _kMarketTypes = {
  'ANIMAL': 'Animal',
  'PRODUCE': 'Produce',
  'INPUT': 'Input',
};

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late Future<List<MarketListingDTO>> _future;
  final TextEditingController _searchCtrl = TextEditingController();
  String _type = '';
  UserSession? _session;
  bool _mineOnly = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<List<MarketListingDTO>> _load() async {
    final session = await SessionStore().get();
    _session = session;
    final client = ApiClient(baseUrl: defaultApiBase, token: session?.token);
    return client.getMarketListings(
      status: 'ACTIVE',
      type: _type.isEmpty ? null : _type,
      q: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      sellerId: _mineOnly ? session?.userId : null,
    );
  }

  String _imageUrl(String fileUrl) {
    if (fileUrl.startsWith('http')) return fileUrl;
    final host = defaultApiBase.replaceFirst(RegExp(r'/api/?$'), '');
    return fileUrl.startsWith('/') ? '$host$fileUrl' : '$host/$fileUrl';
  }

  Future<void> _openListingForm({MarketListingDTO? initial}) async {
    final session = _session ?? await SessionStore().get();
    if (session == null || !mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ListingForm(
        initial: initial,
        session: session,
        client: ApiClient(baseUrl: defaultApiBase, token: session.token),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _future = _load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(initial?.id != null ? 'Listing updated.' : 'Listing created.')),
      );
    }
  }

  Future<void> _deleteListing(MarketListingDTO item) async {
    final session = _session;
    if (session == null || item.id == null) return;
    final sure = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete listing'),
            content: Text('Delete "${item.title}"?'),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
            ],
          ),
        ) ??
        false;
    if (!sure) return;
    try {
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      await client.deleteMarketListing(item.id!);
      if (!mounted) return;
      setState(() => _future = _load());
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _launch(String scheme) async {
    final uri = Uri.parse(scheme);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No app available to handle this action.')));
    }
  }

  void _contactSeller(MarketListingDTO item) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Contact ${item.sellerName ?? 'Seller'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            ListTile(
              leading: const Icon(Icons.message, color: AppColors.primary),
              title: const Text('Send a message'),
              onTap: () {
                Navigator.pop(ctx);
                final role = _session?.role ?? 'farmer';
                context.push('/$role/messages');
              },
            ),
            if ((item.sellerPhone ?? '').isNotEmpty)
              ListTile(
                leading: const Icon(Icons.call, color: Color(0xFF15803D)),
                title: Text('Call ${item.sellerPhone}'),
                onTap: () {
                  Navigator.pop(ctx);
                  _launch('tel:${item.sellerPhone}');
                },
              ),
            if ((item.sellerEmail ?? '').isNotEmpty)
              ListTile(
                leading: const Icon(Icons.email_outlined, color: Color(0xFF2563EB)),
                title: Text(item.sellerEmail!),
                onTap: () {
                  Navigator.pop(ctx);
                  _launch('mailto:${item.sellerEmail}?subject=${Uri.encodeComponent('Inquiry: ${item.title}')}');
                },
              ),
            if ((item.sellerPhone ?? '').isEmpty && (item.sellerEmail ?? '').isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No contact details available for this seller.', style: TextStyle(color: AppColors.textMuted)),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _viewDetails(MarketListingDTO item) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((item.imageUrl ?? '').isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(_imageUrl(item.imageUrl!), height: 160, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (c, e, s) => const SizedBox.shrink()),
                ),
              const SizedBox(height: 8),
              if (item.category.isNotEmpty) Text('Category: ${_kMarketTypes[item.category] ?? item.category}'),
              Text('Price: RWF ${item.price.toStringAsFixed(0)}'),
              if (item.quantityAvailable != null) Text('Quantity available: ${item.quantityAvailable}'),
              if ((item.location ?? '').isNotEmpty) Text('Location: ${item.location}'),
              if ((item.sellerName ?? '').isNotEmpty) Text('Seller: ${item.sellerName}'),
              const SizedBox(height: 8),
              Text(item.description),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              _contactSeller(item);
            },
            child: const Text('Contact Seller'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Marketplace')),
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openListingForm(),
        icon: const Icon(Icons.add),
        label: const Text('Create Listing'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _future = _load()),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _searchCtrl,
              onSubmitted: (_) => setState(() => _future = _load()),
              decoration: InputDecoration(
                hintText: 'Search listings...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(onPressed: () => setState(() => _future = _load()), icon: const Icon(Icons.arrow_forward)),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('My Listings'),
                  selected: _mineOnly,
                  onSelected: (v) => setState(() {
                    _mineOnly = v;
                    _future = _load();
                  }),
                ),
                ChoiceChip(label: const Text('All'), selected: _type.isEmpty, onSelected: (_) => setState(() {
                      _type = '';
                      _future = _load();
                    })),
                for (final e in _kMarketTypes.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _type == e.key,
                    onSelected: (_) => setState(() {
                      _type = e.key;
                      _future = _load();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<MarketListingDTO>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingView(label: 'Loading marketplace...');
                }
                if (snapshot.hasError) {
                  return ErrorView(message: 'Failed to load marketplace.\n${snapshot.error}', onRetry: () => setState(() => _future = _load()));
                }
                final items = snapshot.data ?? <MarketListingDTO>[];
                if (items.isEmpty) return const EmptyView(message: 'No marketplace listings found.');
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.62,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) => _card(items[index]),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(MarketListingDTO item) {
    final mine = _session != null && item.sellerId == _session!.userId;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: (item.imageUrl ?? '').isNotEmpty
                ? Image.network(
                    _imageUrl(item.imageUrl!),
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => Container(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      child: const Icon(Icons.shopping_bag, size: 48, color: AppColors.primary),
                    ),
                  )
                : Container(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    child: const Icon(Icons.shopping_bag, size: 48, color: AppColors.primary),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (item.category.isNotEmpty)
                  Text(_kMarketTypes[item.category] ?? item.category,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text('RWF ${item.price.toStringAsFixed(0)}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.w800)),
                if (item.quantityAvailable != null)
                  Text('Qty: ${item.quantityAvailable}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: mine
                      ? Row(
                          children: [
                            Expanded(child: OutlinedButton(onPressed: () => _openListingForm(initial: item), child: const Text('Edit'))),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.destructive),
                              onPressed: () => _deleteListing(item),
                            ),
                          ],
                        )
                      : FilledButton(onPressed: () => _viewDetails(item), child: const Text('View')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ListingForm extends StatefulWidget {
  const _ListingForm({required this.initial, required this.session, required this.client});

  final MarketListingDTO? initial;
  final UserSession session;
  final ApiClient client;

  @override
  State<_ListingForm> createState() => _ListingFormState();
}

class _ListingFormState extends State<_ListingForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _unitPrice;
  late final TextEditingController _quantity;
  late final TextEditingController _location;
  late String _type;
  String? _imageUrl;
  File? _pickedImage;
  bool _uploading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _title = TextEditingController(text: i?.title ?? '');
    _desc = TextEditingController(text: i?.description ?? '');
    _unitPrice = TextEditingController(text: i?.unitPrice?.toString() ?? (i != null && i.quantityAvailable != null && i.quantityAvailable! > 0 ? (i.price / i.quantityAvailable!).toStringAsFixed(2) : (i?.price.toStringAsFixed(2) ?? '')));
    _quantity = TextEditingController(text: i?.quantityAvailable?.toString() ?? '1');
    _location = TextEditingController(text: i?.location ?? '');
    _type = _kMarketTypes.containsKey(i?.category) ? i!.category : 'ANIMAL';
    _imageUrl = i?.imageUrl;
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _unitPrice.dispose();
    _quantity.dispose();
    _location.dispose();
    super.dispose();
  }

  double get _total {
    final p = double.tryParse(_unitPrice.text.trim()) ?? 0;
    final q = int.tryParse(_quantity.text.trim()) ?? 0;
    return p * q;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;
    setState(() {
      _pickedImage = File(picked.path);
      _uploading = true;
    });
    try {
      final url = await widget.client.uploadMarketImage(File(picked.path));
      if (!mounted) return;
      setState(() {
        _imageUrl = url;
        _uploading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Image upload failed: ${e.toString().replaceFirst('Exception: ', '')}')));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final unit = double.tryParse(_unitPrice.text.trim()) ?? 0;
    final qty = int.tryParse(_quantity.text.trim()) ?? 1;
    final payload = MarketListingDTO(
      id: widget.initial?.id,
      title: _title.text.trim(),
      description: _desc.text.trim(),
      price: unit * qty,
      unitPrice: unit,
      quantityAvailable: qty,
      category: _type,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      imageUrl: _imageUrl,
      sellerId: widget.session.userId,
      status: 'ACTIVE',
    );
    try {
      if (widget.initial?.id != null) {
        await widget.client.updateMarketListing(widget.initial!.id!, payload.toJson());
      } else {
        await widget.client.createMarketListing(payload);
      }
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
    final isEdit = widget.initial?.id != null;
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
                Text(isEdit ? 'Edit Listing' : 'Create Listing',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _uploading ? null : _pickImage,
                  child: Container(
                    height: 140,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _uploading
                        ? const Center(child: CircularProgressIndicator())
                        : (_pickedImage != null
                            ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(_pickedImage!, fit: BoxFit.cover, width: double.infinity))
                            : ((_imageUrl ?? '').isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      _imageUrl!.startsWith('http') ? _imageUrl! : '${defaultApiBase.replaceFirst(RegExp(r'/api/?$'), '')}${_imageUrl!.startsWith('/') ? '' : '/'}$_imageUrl',
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      errorBuilder: (c, e, s) => const Center(child: Icon(Icons.add_a_photo, size: 36, color: AppColors.textMuted)),
                                    ),
                                  )
                                : const Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.add_a_photo, size: 36, color: AppColors.textMuted),
                                        SizedBox(height: 6),
                                        Text('Tap to add a photo', style: TextStyle(color: AppColors.textMuted)),
                                      ],
                                    ),
                                  ))),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Title *', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                  items: _kMarketTypes.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _unitPrice,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Unit price (RWF) *', border: OutlineInputBorder()),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final p = double.tryParse((v ?? '').trim());
                          return (p == null || p <= 0) ? 'Enter valid price' : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _quantity,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Quantity *', border: OutlineInputBorder()),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final q = int.tryParse((v ?? '').trim());
                          return (q == null || q <= 0) ? 'Enter qty' : null;
                        },
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Total value: RWF ${_total.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.secondary)),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(labelText: 'Location', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description *', border: OutlineInputBorder(), alignLabelWithHint: true),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: (_saving || _uploading) ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isEdit ? 'Save Changes' : 'Create Listing'),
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
