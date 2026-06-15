import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/language_provider.dart';
import '../services/session_store.dart';
import '../theme/app_colors.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  static const _supportedRoles = {'farmer', 'cahw', 'veterinarian'};
  String _selectedRole = 'farmer';

  @override
  void initState() {
    super.initState();
    _loadPreferredRole();
  }

  Future<void> _loadPreferredRole() async {
    final storedRole = await SessionStore().getPreferredRole();
    if (!mounted) return;

    if (storedRole != null && _supportedRoles.contains(storedRole)) {
      setState(() {
        _selectedRole = storedRole;
      });
    }
  }

  void _openLogin() {
    context.push('/login', extra: {'role': _selectedRole});
  }

  void _openSignup() {
    context.push('/signup', extra: {'role': _selectedRole});
  }

  void _showLanguagePicker() {
    showModalBottomSheet<void>(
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
                    leading: const Icon(Icons.language),
                    title: const Text('English'),
                    trailing: currentLang == 'en' ? const Icon(Icons.check, color: AppColors.primary) : null,
                    onTap: () {
                      languageProvider.setLanguage('en');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: const Text('Français'),
                    trailing: currentLang == 'fr' ? const Icon(Icons.check, color: AppColors.primary) : null,
                    onTap: () {
                      languageProvider.setLanguage('fr');
                      Navigator.pop(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.language),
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

  @override
  Widget build(BuildContext context) {
    final t = languageProvider.t;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildTopBar(t),
              _buildHeroSection(t),
              _buildFeaturesSection(),
              _buildStatsSection(t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(String Function(String) t) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      color: Colors.white,
      child: Row(
        children: [
          Image.asset(
            'assets/logo.png',
            height: 32,
            errorBuilder: (context, error, stackTrace) => const Icon(Icons.pets, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'VetLink',
              style: TextStyle(
                color: AppColors.textMain,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ),
          TextButton(
            onPressed: _openLogin,
            child: Text(
              t('log_in'),
              style: const TextStyle(color: AppColors.textMain, fontWeight: FontWeight.bold),
            ),
          ),
          ListenableBuilder(
            listenable: languageProvider,
            builder: (context, _) => IconButton(
              tooltip: '${t('change_language')} (${languageProvider.currentLanguage.toUpperCase()})',
              onPressed: _showLanguagePicker,
              icon: const Icon(Icons.language),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection(String Function(String) t) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0E7A57), Color(0xFF14936C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 4,
                  backgroundColor: Colors.white,
                ),
                SizedBox(width: 8),
                Text(
                  t('landing_badge'),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            t('landing_title'),
            style: TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t('landing_subtitle'),
            style: TextStyle(color: Colors.white70, fontSize: 16, height: 1.5),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _openSignup,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(t('landing_get_started')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _openLogin,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(t('landing_sign_in')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: const [
                Expanded(child: _HeroStat(value: '24/7', label: 'SUPPORT')),
                SizedBox(width: 8),
                Expanded(child: _HeroStat(value: '3X', label: 'FASTER')),
                SizedBox(width: 8),
                Expanded(child: _HeroStat(value: '100%', label: 'MOBILE')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          const Text(
            'Everything you need to succeed',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          _featureCard(
            Icons.message,
            languageProvider.t('landing_feature_1_title'),
            languageProvider.t('landing_feature_1_desc'),
          ),
          const SizedBox(height: 16),
          _featureCard(
            Icons.smartphone,
            languageProvider.t('landing_feature_2_title'),
            languageProvider.t('landing_feature_2_desc'),
          ),
          const SizedBox(height: 16),
          _featureCard(
            Icons.groups_2_outlined,
            languageProvider.t('landing_feature_3_title'),
            languageProvider.t('landing_feature_3_desc'),
          ),
        ],
      ),
    );
  }

  Widget _featureCard(IconData icon, String title, String desc) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: AppColors.textMain,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection(String Function(String) t) {
    return Container(
      width: double.infinity,
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
      child: Column(
        children: [
          _Stat(value: '10,000+', label: t('landing_stat_1').toUpperCase()),
          const SizedBox(height: 24),
          _Stat(value: '500+', label: t('landing_stat_2').toUpperCase()),
          const SizedBox(height: 24),
          _Stat(value: '98%', label: t('landing_stat_3').toUpperCase()),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white70,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}
