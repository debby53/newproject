import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../services/language_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  UserSession? _session;
  UserDTO? _me;
  bool _loadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  ApiClient _client() => ApiClient(baseUrl: defaultApiBase, token: _session?.token);

  Future<void> _loadProfile() async {
    try {
      _session = await SessionStore().get();
      if (_session != null) {
        _me = await _client().getUserById(_session!.userId);
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingProfile = false);
  }

  void _showLanguagePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return ListenableBuilder(
          listenable: languageProvider,
          builder: (context, _) {
            final currentLang = languageProvider.currentLanguage;
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('English'),
                    trailing: currentLang == 'en' ? const Icon(Icons.check, color: AppColors.primary) : null,
                    onTap: () {
                      languageProvider.setLanguage('en');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    title: const Text('Français'),
                    trailing: currentLang == 'fr' ? const Icon(Icons.check, color: AppColors.primary) : null,
                    onTap: () {
                      languageProvider.setLanguage('fr');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    title: const Text('Kinyarwanda'),
                    trailing: currentLang == 'rw' ? const Icon(Icons.check, color: AppColors.primary) : null,
                    onTap: () {
                      languageProvider.setLanguage('rw');
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editProfile() async {
    if (_me == null || _session == null) return;
    final nameCtrl = TextEditingController(text: _me!.name);
    final phoneCtrl = TextEditingController(text: _me!.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      final updated = await _client().updateOwnProfile(_session!.userId, {
        'name': nameCtrl.text.trim(),
        if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
      });
      await SessionStore().save(
        token: _session!.token,
        role: _session!.role,
        name: updated.name,
        email: _session!.email,
        userId: _session!.userId,
      );
      if (!mounted) return;
      setState(() => _me = updated);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _changePassword() async {
    if (_session == null) return;
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(languageProvider.t('change_password')),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: currentCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Current password'),
                  validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                ),
                TextFormField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                  validator: (v) => (v == null || v.length < 6) ? 'Min 6 characters' : null,
                ),
                TextFormField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirm new password'),
                  validator: (v) => v != newCtrl.text ? 'Passwords do not match' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await _client().changePassword(_session!.userId, currentCtrl.text, newCtrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed successfully')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(languageProvider.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(languageProvider.t('account'), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
          const SizedBox(height: 8),
          if (_loadingProfile)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
          else if (_me != null)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: Text(_me!.name.isNotEmpty ? _me!.name[0].toUpperCase() : 'U',
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                ),
                title: Text(_me!.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([
                  _me!.email,
                  if ((_me!.phone ?? '').isNotEmpty) _me!.phone!,
                  _me!.role,
                ].where((e) => e.isNotEmpty).join(' • ')),
                trailing: TextButton(onPressed: _editProfile, child: const Text('Edit')),
              ),
            ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(languageProvider.t('language')),
            trailing: Text(
              languageProvider.currentLanguage == 'en'
                  ? 'English'
                  : languageProvider.currentLanguage == 'fr'
                      ? 'Français'
                      : 'Kinyarwanda',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            onTap: () => _showLanguagePicker(context),
          ),
          ListTile(
            leading: const Icon(Icons.lock),
            title: Text(languageProvider.t('change_password')),
            trailing: const Icon(Icons.chevron_right),
            onTap: _changePassword,
          ),
        ],
      ),
    );
  }
}
