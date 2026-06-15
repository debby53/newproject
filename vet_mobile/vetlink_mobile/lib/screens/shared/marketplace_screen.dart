import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ui_state_views.dart';
import '../../widgets/app_drawer.dart';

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

  Future<void> _openListingForm({MarketListingDTO? initial}) async {
    final session = _session ?? await SessionStore().get();
    if (session == null) return;
    if (!mounted) return;
    final titleCtrl = TextEditingController(text: initial?.title ?? '');
    final descCtrl = TextEditingController(text: initial?.description ?? '');
    final priceCtrl = TextEditingController(text: initial == null ? '' : initial.price.toStringAsFixed(2));
    final categoryCtrl = TextEditingController(text: initial?.category ?? '');
    final formKey = GlobalKey<FormState>();
    final isEdit = initial?.id != null;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEdit ? 'Edit Listing' : 'Create Listing'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: categoryCtrl,
                  decoration: const InputDecoration(labelText: 'Category'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Category is required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price'),
                  validator: (v) {
                    final p = double.tryParse((v ?? '').trim());
                    if (p == null || p <= 0) return 'Enter valid price';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 3,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Description is required' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
              try {
                if (isEdit) {
                  await client.updateMarketListing(initial!.id!, <String, dynamic>{
                    'title': titleCtrl.text.trim(),
                    'description': descCtrl.text.trim(),
                    'category': categoryCtrl.text.trim(),
                    'price': double.parse(priceCtrl.text.trim()),
                  });
                } else {
                  await client.createMarketListing(
                    MarketListingDTO(
                      title: titleCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      price: double.parse(priceCtrl.text.trim()),
                      category: categoryCtrl.text.trim(),
                      sellerId: session.userId,
                      status: 'ACTIVE',
                    ),
                  );
                }
                if (!context.mounted) return;
                Navigator.of(context).pop(true);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                );
              }
            },
            child: Text(isEdit ? 'Save' : 'Create'),
          ),
        ],
      ),
    );

    if (submitted == true && mounted) {
      setState(() => _future = _load());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isEdit ? 'Listing updated.' : 'Listing created.')),
      );
    }
  }

  Future<void> _deleteListing(MarketListingDTO item) async {
    final session = _session;
    if (session == null || item.id == null) return;
    if (item.sellerId != session.userId) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You can delete only your own listings.')));
      return;
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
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
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _future = _load()),
                  icon: const Icon(Icons.arrow_forward),
                ),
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
                ChoiceChip(
                  label: const Text('All'),
                  selected: _type.isEmpty,
                  onSelected: (_) => setState(() {
                    _type = '';
                    _future = _load();
                  }),
                ),
                ChoiceChip(
                  label: const Text('Feed'),
                  selected: _type == 'feed',
                  onSelected: (_) => setState(() {
                    _type = 'feed';
                    _future = _load();
                  }),
                ),
                ChoiceChip(
                  label: const Text('Medicine'),
                  selected: _type == 'medicine',
                  onSelected: (_) => setState(() {
                    _type = 'medicine';
                    _future = _load();
                  }),
                ),
                ChoiceChip(
                  label: const Text('Tools'),
                  selected: _type == 'tools',
                  onSelected: (_) => setState(() {
                    _type = 'tools';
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
                  return ErrorView(
                    message: 'Failed to load marketplace.\n${snapshot.error}',
                    onRetry: () => setState(() => _future = _load()),
                  );
                }
                final items = snapshot.data ?? <MarketListingDTO>[];
                if (items.isEmpty) {
                  return const EmptyView(message: 'No marketplace listings found.');
                }
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Container(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              child: const Icon(Icons.shopping_bag, size: 52, color: AppColors.primary),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                Text(item.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                const SizedBox(height: 4),
                                Text('\$${item.price.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: () {
                                      showDialog<void>(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          title: Text(item.title),
                                          content: Text(item.description),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(context).pop(),
                                              child: const Text('Close'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    child: const Text('View'),
                                  ),
                                ),
                                if (_session != null && item.sellerId == _session!.userId) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _openListingForm(initial: item),
                                          child: const Text('Edit'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => _deleteListing(item),
                                          child: const Text('Delete'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ]
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
