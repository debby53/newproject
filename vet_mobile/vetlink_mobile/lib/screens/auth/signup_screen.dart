import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/validation.dart';
import '../../widgets/location_selector.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const _supportedRoles = {'farmer', 'cahw', 'veterinarian'};
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _specializationController = TextEditingController();
  final _licenseController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final ApiClient _publicApi = ApiClient(baseUrl: defaultApiBase);

  String _role = 'farmer';
  String? _appliedRouteRole;
  bool _loading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  String? _error;
  LocationSelection? _locationSelection;

  @override
  void initState() {
    super.initState();
    _loadPreferredRole();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final extra = GoRouterState.of(context).extra;
    String? roleValue;
    if (extra is Map) {
      final rawRole = extra['role'];
      if (rawRole is String) {
        roleValue = rawRole;
      }
    } else if (extra is String) {
      roleValue = extra;
    }

    if (roleValue != null) {
      final normalized = roleValue.trim().toLowerCase();
      if (_supportedRoles.contains(normalized) && _appliedRouteRole != normalized) {
        _appliedRouteRole = normalized;
        _role = normalized;
        SessionStore().savePreferredRole(normalized);
        if (mounted) {
          setState(() {});
        }
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _specializationController.dispose();
    _licenseController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferredRole() async {
    final storedRole = await SessionStore().getPreferredRole();
    if (!mounted) return;
    if (_appliedRouteRole != null || storedRole == null) {
      return;
    }
    setState(() {
      _role = storedRole;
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await ApiClient(baseUrl: defaultApiBase).signup(
        _nameController.text,
        _emailController.text,
        _passwordController.text,
        _role,
        locationId: _locationSelection?.locationId,
        sector: _locationSelection?.sectorName,
        district: _locationSelection?.districtName,
        phone: _phoneController.text.trim().isNotEmpty
            ? Validation.normalizePhoneForStorage(_phoneController.text)
            : null,
        specialization: _specializationController.text,
        licenseNumber: _licenseController.text,
      );

      final normalizedRole = (response['role'] ?? _role).toString().trim().toLowerCase();
      await SessionStore().savePreferredRole(normalizedRole);
      final requiresApproval = response['requiresApproval'] == true;
      final token = (response['token'] ?? response['accessToken'] ?? '').toString();
      final message = (response['message'] ?? (requiresApproval
              ? 'Your account request has been received. Please wait for approval.'
              : 'Account created successfully.'))
          .toString();

      if (requiresApproval || token.isEmpty) {
        if (!mounted) return;
        context.go('/login', extra: message);
        return;
      }

      final session = UserSession(
        token: token,
        role: normalizedRole,
        name: (response['name'] ?? _nameController.text).toString(),
        email: (response['email'] ?? _emailController.text).toString(),
        userId: _parseUserId(response),
      );

      await SessionStore().save(
        token: session.token,
        role: session.role,
        name: session.name,
        email: session.email,
        userId: session.userId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
        ),
      );
      context.go(_dashboardPath(session.role), extra: session);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
                constraints: const BoxConstraints(maxWidth: 500),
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
                    child: Form(
                      key: _formKey,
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
                                      'Create your account',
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
                            'Join the VetLink community',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.8,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Create a mobile account for farmers, CAHWs, and veterinarians.',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textMuted,
                                  height: 1.45,
                                ),
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _RoleChip(
                                label: 'Farmer',
                                selected: _role == 'farmer',
                                onTap: () => _setRole('farmer'),
                              ),
                              _RoleChip(
                                label: 'CAHW',
                                selected: _role == 'cahw',
                                onTap: () => _setRole('cahw'),
                              ),
                              _RoleChip(
                                label: 'Veterinarian',
                                selected: _role == 'veterinarian',
                                onTap: () => _setRole('veterinarian'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (_error != null) ...[
                            _NoticeBanner(text: _error!, tone: _BannerTone.error),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) => (value == null || value.trim().isEmpty) ? 'Name is required' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: (value) => Validation.validateEmail(value),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            maxLength: 10,
                            decoration: const InputDecoration(
                              labelText: 'Phone number',
                              prefixIcon: Icon(Icons.phone_outlined),
                              counterText: '',
                            ),
                            onChanged: (value) {
                              final sanitized = Validation.sanitizePhoneInput(value);
                              if (sanitized != value) {
                                _phoneController.value = TextEditingValue(
                                  text: sanitized,
                                  selection: TextSelection.collapsed(offset: sanitized.length),
                                );
                              }
                            },
                            validator: (value) => Validation.validatePhone(value),
                          ),
                          const SizedBox(height: 14),
                          LocationSelector(
                            apiClient: _publicApi,
                            onChanged: (value) => _locationSelection = value,
                          ),
                          const SizedBox(height: 14),
                          if (_role == 'veterinarian') ...[
                            TextFormField(
                              controller: _specializationController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Specialization',
                                prefixIcon: Icon(Icons.medical_services_outlined),
                              ),
                              validator: (value) {
                                if (_role != 'veterinarian') return null;
                                return value == null || value.trim().isEmpty ? 'Specialization is required' : null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _licenseController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'License number',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              validator: (value) {
                                if (_role != 'veterinarian') return null;
                                return value == null || value.trim().isEmpty ? 'License number is required' : null;
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _passwordController,
                            obscureText: !_showPassword,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _showPassword = !_showPassword),
                                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              ),
                            ),
                            validator: (value) => Validation.validatePassword(value),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _confirmPasswordController,
                            obscureText: !_showConfirmPassword,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: 'Confirm password',
                              prefixIcon: const Icon(Icons.lock_reset_outlined),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                                icon: Icon(_showConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) return 'Please confirm your password';
                              if (value != _passwordController.text) return 'Passwords do not match';
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Text('Create account'),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Already have an account? '),
                              TextButton(
                                onPressed: () => context.go('/login'),
                                child: const Text('Sign in', style: TextStyle(fontWeight: FontWeight.w800)),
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
      ),
    );
  }

  Future<void> _setRole(String role) async {
    final normalized = role.trim().toLowerCase();
    if (!_supportedRoles.contains(normalized)) {
      return;
    }
    setState(() {
      _role = normalized;
      _error = null;
    });
    await SessionStore().savePreferredRole(normalized);
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primary.withValues(alpha: 0.12),
      checkmarkColor: AppColors.primary,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      labelStyle: TextStyle(
        color: selected ? AppColors.primary : AppColors.textMuted,
        fontWeight: FontWeight.w700,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

enum _BannerTone { error }

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.text,
    required this.tone,
  });

  final String text;
  final _BannerTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFB91C1C).withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB91C1C), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFB91C1C),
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
