export const PASSWORD_MIN_LENGTH = 8;

export function validatePassword(password: string): string | null {
  if (!password || password.length < PASSWORD_MIN_LENGTH) {
    return 'Password must be at least 8 characters';
  }
  if (!/[A-Z]/.test(password)) {
    return 'Password must contain at least one uppercase letter';
  }
  if (!/[a-z]/.test(password)) {
    return 'Password must contain at least one lowercase letter';
  }
  if (!/\d/.test(password)) {
    return 'Password must contain at least one number';
  }
  if (!/[^A-Za-z0-9]/.test(password)) {
    return 'Password must contain at least one special character';
  }
  return null;
}

export function validateEmail(email: string): string | null {
  const trimmed = email.trim();
  if (!trimmed) return 'Email is required';
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(trimmed)) {
    return 'Please enter a valid email address';
  }
  return null;
}

export function validatePhoneLocal(phone: string, required = false): string | null {
  const digits = phone.replace(/\D/g, '');
  if (!digits) {
    return required ? 'Phone number is required' : null;
  }
  if (digits.length > 10) {
    return 'Phone number cannot exceed 10 digits';
  }
  if (digits.length < 9) {
    return 'Phone number must be at least 9 digits';
  }
  if (!/^(07|78|72|73)\d{7,8}$/.test(digits)) {
    return 'Enter a valid Rwanda phone number (e.g. 0781234567)';
  }
  return null;
}

export function sanitizePhoneInput(value: string): string {
  return value.replace(/\D/g, '').slice(0, 10);
}

export function normalizePhoneForStorage(localDigits: string): string {
  let digits = localDigits.replace(/\D/g, '');
  if (digits.startsWith('250')) {
    digits = digits.slice(3);
  }
  if (!digits) return '';
  const normalized = digits.startsWith('0') ? digits.slice(1) : digits;
  return `+250${normalized}`;
}
