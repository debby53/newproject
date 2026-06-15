class Validation {
  static const int passwordMinLength = 8;

  static String? validatePassword(String? password) {
    if (password == null || password.length < passwordMinLength) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Password must contain at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Password must contain at least one lowercase letter';
    }
    if (!RegExp(r'\d').hasMatch(password)) {
      return 'Password must contain at least one number';
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Password must contain at least one special character';
    }
    return null;
  }

  static String? validateEmail(String? email) {
    final trimmed = email?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email is required';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePhone(String? phone, {bool required = false}) {
    final digits = phone?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.isEmpty) {
      return required ? 'Phone number is required' : null;
    }
    if (digits.length > 10) {
      return 'Phone number cannot exceed 10 digits';
    }
    if (digits.length < 9) {
      return 'Phone number must be at least 9 digits';
    }
    if (!RegExp(r'^(07|78|72|73)\d{7,8}$').hasMatch(digits)) {
      return 'Enter a valid Rwanda phone number (e.g. 0781234567)';
    }
    return null;
  }

  static String sanitizePhoneInput(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(0, 10) : digits;
  }

  static String normalizePhoneForStorage(String localDigits) {
    var digits = localDigits.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('250')) {
      digits = digits.substring(3);
    }
    if (digits.isEmpty) return '';
    final normalized = digits.startsWith('0') ? digits.substring(1) : digits;
    return '+250$normalized';
  }
}
