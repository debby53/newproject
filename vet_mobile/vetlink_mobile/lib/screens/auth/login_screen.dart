import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/validation.dart';

enum _LoginMode { email, phone }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _supportedRoles = {'farmer', 'cahw', 'veterinarian', 'admin', 'user'};
  final _emailFormKey = GlobalKey<FormState>();
  final _phoneFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  _LoginMode _mode = _LoginMode.email;
  bool _loading = false;
  bool _showPassword = false;
  bool _otpSent = false;
  String _selectedRole = 'user';
  String? _appliedRouteRole;
  String? _routeMessage;
  String? _error;
  String? _info;

  String _friendlyMessage(Object error, {String fallback = 'Something went wrong. Please try again.'}) {
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    if (raw.isEmpty) return fallback;
    final lc = raw.toLowerCase();
    if (lc.contains('401') || lc.contains('unauthorized')) {
      return 'Login failed. Check your email/phone and password or code, then try again.';
    }
    if (lc.contains('timeout') || lc.contains('network') || lc.contains('socket')) {
      return 'Unable to connect. Please check your internet connection and try again.';
    }
    return raw;
  }

  @override
  void initState() {
    super.initState();
    _loadPreferredRole();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final extra = GoRouterState.of(context).extra;
    if (extra is Map) {
      final roleValue = extra['role'];
      if (roleValue is String) {
        final normalized = _normalizeRole(roleValue);
        if (_supportedRoles.contains(normalized) && _appliedRouteRole != normalized) {
          _appliedRouteRole = normalized;
          _selectedRole = normalized;
          SessionStore().savePreferredRole(normalized);
          if (mounted) {
            setState(() {});
          }
        }
      }

      final messageValue = extra['message'];
      if (messageValue is String && messageValue.isNotEmpty) {
        _routeMessage = messageValue;
      }
      return;
    }

    if (extra is String) {
      final normalized = _normalizeRole(extra);
      if (_supportedRoles.contains(normalized) && _appliedRouteRole != normalized) {
        _appliedRouteRole = normalized;
        _selectedRole = normalized;
        SessionStore().savePreferredRole(normalized);
        if (mounted) {
          setState(() {});
        }
      } else if (extra.isNotEmpty) {
        _routeMessage = extra;
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferredRole() async {
    final storedRole = await SessionStore().getPreferredRole();
    if (!mounted) return;
    if (_appliedRouteRole != null || storedRole == null) {
      return;
    }
    setState(() {
      _selectedRole = storedRole;
    });
  }

  String _dashboardPath(String role) {
    switch (role) {
      case 'cahw':
        return '/cahw';
      case 'veterinarian':
        return '/vet';
      case 'farmer':
      default:
        return '/farmer';
    }
  }

  int _parseUserId(Map<String, dynamic> response) {
    final rawId = response['id'] ?? response['userId'] ?? response['user']?['id'] ?? 0;
    if (rawId is int) return rawId;
    return int.tryParse(rawId.toString()) ?? 0;
  }

  String _normalizeRole(String? role) {
    final normalized = (role ?? 'farmer').trim().toLowerCase();
    if (!_supportedRoles.contains(normalized)) return 'farmer';
    if (normalized == 'user') return 'farmer';
    return normalized;
  }

  Future<void> _saveSessionAndNavigate({
    required Map<String, dynamic> response,
    required String fallbackIdentifier,
    required String fallbackRole,
  }) async {
    // Admin accounts are managed on the web only — block them on mobile.
    final rawRole = (response['role'] ?? response['user']?['role'] ?? '').toString().trim().toLowerCase();
    if (rawRole == 'admin') {
      const adminMessage =
          'Admin accounts can only be used on the web dashboard. Please sign in with a farmer, veterinarian, or CAHW account.';
      if (!mounted) return;
      setState(() {
        _error = adminMessage;
        _info = null;
        _routeMessage = null;
      });
      return;
    }

    final status = (response['status'] ?? response['user']?['status'] ?? '').toString().toUpperCase();
    final requiresApproval = response['requiresApproval'] == true || (status.isNotEmpty && status != 'ACTIVE');
    if (requiresApproval) {
      final pendingMessage = (response['message'] ??
              'Your account is pending approval. Please wait for activation.')
          .toString();
      if (!mounted) return;
      setState(() {
        _routeMessage = pendingMessage;
        _error = null;
        _info = pendingMessage;
      });
      return;
    }

    final token = (response['token'] ?? response['accessToken'] ?? '').toString();
    if (token.isEmpty) {
      throw Exception('Server did not return a token.');
    }

    final normalizedRole = _normalizeRole(response['role']?.toString() ?? fallbackRole);
    final session = UserSession(
      token: token,
      role: normalizedRole,
      name: (response['name'] ?? response['user']?['name'] ?? 'User').toString(),
      email: (response['email'] ?? fallbackIdentifier).toString(),
      userId: _parseUserId(response),
    );

    await SessionStore().save(
      token: session.token,
      role: session.role,
      name: session.name,
      email: session.email,
      userId: session.userId,
    );
    await SessionStore().savePreferredRole(session.role);

    if (!mounted) return;

    final message = response['message']?.toString();
    if (message != null && message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
        ),
      );
    }

    context.go(_dashboardPath(session.role), extra: session);
  }

  Future<void> _loginWithEmail() async {
    if (!_emailFormKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    try {
      final response = await ApiClient(baseUrl: defaultApiBase).login(
        _emailController.text,
        _passwordController.text,
        'user',
      );
      await _saveSessionAndNavigate(
        response: response,
        fallbackIdentifier: _emailController.text,
        fallbackRole: _selectedRole,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = _friendlyMessage(e, fallback: 'Login failed. Please try again.'));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _sendOtp() async {
    if (!_phoneFormKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    try {
      final response = await ApiClient(baseUrl: defaultApiBase).sendOtp(
        Validation.normalizePhoneForStorage(_phoneController.text),
      );
      if (!mounted) return;

      setState(() {
        _otpSent = true;
        _info = (response['message'] ?? 'OTP sent successfully').toString();
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = _friendlyMessage(e, fallback: 'Unable to send verification code. Please try again.'));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (!_phoneFormKey.currentState!.validate()) return;
    if (_otpController.text.trim().isEmpty) {
      setState(() => _error = 'Verification code is required.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    try {
      final response = await ApiClient(baseUrl: defaultApiBase).verifyOtp(
        Validation.normalizePhoneForStorage(_phoneController.text),
        _otpController.text,
      );
      await _saveSessionAndNavigate(
        response: response,
        fallbackIdentifier: _phoneController.text,
        fallbackRole: _selectedRole,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = _friendlyMessage(e, fallback: 'Code verification failed. Please try again.'));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingMessage = _routeMessage;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF0FFF8), Color(0xFFF8FBFF), Color(0xFFFFFFFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.65)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A0F172A),
                        blurRadius: 40,
                        offset: Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => context.go('/landing'),
                              icon: const Icon(Icons.arrow_back_rounded),
                              tooltip: 'Back to landing',
                            ),
                            const SizedBox(width: 4),
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Center(
                                child: Image.asset(
                                  'assets/logo.png',
                                  width: 34,
                                  height: 34,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'VetLink',
                                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.4,
                                        ),
                                  ),
                                  Text(
                                    'Sign in to your account',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: AppColors.textMuted,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Welcome back',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.8,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Use email/password or phone OTP to access the mobile app.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.textMuted,
                                height: 1.45,
                              ),
                        ),
                        const SizedBox(height: 18),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _ModeButton(
                                  label: 'Email',
                                  selected: _mode == _LoginMode.email,
                                  onTap: () => setState(() {
                                    _mode = _LoginMode.email;
                                    _otpSent = false;
                                    _error = null;
                                    _info = null;
                                  }),
                                ),
                              ),
                              Expanded(
                                child: _ModeButton(
                                  label: 'Phone OTP',
                                  selected: _mode == _LoginMode.phone,
                                  onTap: () => setState(() {
                                    _mode = _LoginMode.phone;
                                    _error = null;
                                    _info = null;
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (pendingMessage != null && pendingMessage.isNotEmpty) ...[
                          _NoticeBanner(text: pendingMessage, tone: _BannerTone.info),
                          const SizedBox(height: 12),
                        ],
                        if (_info != null) ...[
                          _NoticeBanner(text: _info!, tone: _BannerTone.success),
                          const SizedBox(height: 12),
                        ],
                        if (_error != null) ...[
                          _NoticeBanner(text: _error!, tone: _BannerTone.error),
                          const SizedBox(height: 12),
                        ],
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _mode == _LoginMode.email ? _buildEmailForm() : _buildPhoneForm(),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Need an account?'),
                            TextButton(
                              onPressed: () => context.go('/signup'),
                              child: const Text(
                                'Create one',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailForm() {
    return Form(
      key: _emailFormKey,
      child: Column(
        key: const ValueKey('email-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Email is required' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passwordController,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              ),
            ),
            validator: (value) => (value == null || value.isEmpty) ? 'Password is required' : null,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.go('/forgot-password'),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _loading ? null : _loginWithEmail,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Sign in'),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneForm() {
    return Form(
      key: _phoneFormKey,
      child: Column(
        key: const ValueKey('phone-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              prefixIcon: Icon(Icons.phone_outlined),
              counterText: '',
            ),
            validator: (value) => Validation.validatePhone(value, required: true),
          ),
          const SizedBox(height: 14),
          if (_otpSent) ...[
            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Verification code',
                prefixIcon: Icon(Icons.numbers_outlined),
              ),
              validator: (value) => (value == null || value.trim().isEmpty) ? 'Verification code is required' : null,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : _verifyOtp,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Verify and sign in'),
            ),
            TextButton(
              onPressed: _loading
                  ? null
                  : () async {
                      await _sendOtp();
                    },
              child: const Text('Resend code'),
            ),
          ] else ...[
            FilledButton(
              onPressed: _loading ? null : _sendOtp,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Send verification code'),
            ),
          ],
        ],
      ),
    );
  }

}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x120F172A),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: selected ? AppColors.textMain : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

enum _BannerTone { info, success, error }

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.text,
    required this.tone,
  });

  final String text;
  final _BannerTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = switch (tone) {
      _BannerTone.info => (
          const Color(0xFFEFF6FF),
          const Color(0xFF1D4ED8),
          Icons.info_outline,
        ),
      _BannerTone.success => (
          const Color(0xFFEAFBF3),
          const Color(0xFF15803D),
          Icons.check_circle_outline,
        ),
      _BannerTone.error => (
          const Color(0xFFFFF1F2),
          const Color(0xFFB91C1C),
          Icons.error_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: foreground.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: foreground,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
