package com.vetLiink.Backend.util;

import com.vetLiink.Backend.repository.UserRepository;

public final class ValidationUtils {

    private static final int PASSWORD_MIN_LENGTH = 8;

    private ValidationUtils() {
    }

    public static void validatePassword(String password) {
        if (password == null || password.trim().length() < PASSWORD_MIN_LENGTH) {
            throw new RuntimeException("Password must be at least 8 characters");
        }
        if (!password.matches(".*[A-Z].*")) {
            throw new RuntimeException("Password must contain at least one uppercase letter");
        }
        if (!password.matches(".*[a-z].*")) {
            throw new RuntimeException("Password must contain at least one lowercase letter");
        }
        if (!password.matches(".*\\d.*")) {
            throw new RuntimeException("Password must contain at least one number");
        }
        if (!password.matches(".*[^A-Za-z0-9].*")) {
            throw new RuntimeException("Password must contain at least one special character");
        }
    }

    public static void validateEmail(String email) {
        if (email == null || email.trim().isEmpty()) {
            throw new RuntimeException("Email is required");
        }
        if (!email.trim().matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) {
            throw new RuntimeException("Please enter a valid email address");
        }
    }

    public static void validatePhone(String phone, boolean required) {
        if (phone == null || phone.trim().isEmpty()) {
            if (required) {
                throw new RuntimeException("Phone number is required");
            }
            return;
        }

        String localDigits = extractLocalPhoneDigits(phone);
        if (localDigits.length() > 10) {
            throw new RuntimeException("Phone number cannot exceed 10 digits");
        }
        if (localDigits.length() < 9) {
            throw new RuntimeException("Phone number must be at least 9 digits");
        }
        if (!localDigits.matches("^(07|78|72|73)\\d{7,8}$")) {
            throw new RuntimeException("Enter a valid Rwanda phone number");
        }
    }

    private static String extractLocalPhoneDigits(String phone) {
        String digits = phone.replaceAll("\\D", "");
        if (digits.startsWith("250") && digits.length() >= 12) {
            return "0" + digits.substring(3);
        }
        if (!digits.startsWith("0") && digits.length() == 9) {
            return "0" + digits;
        }
        return digits;
    }

    public static String normalizePhoneForStorage(String phone) {
        if (phone == null || phone.trim().isEmpty()) {
            return null;
        }
        String digits = phone.replaceAll("\\D", "");
        if (digits.startsWith("250") && digits.length() >= 12) {
            digits = digits.substring(3);
        }
        if (digits.startsWith("0")) {
            digits = digits.substring(1);
        }
        return "+250" + digits;
    }

    public static boolean phoneNumberExists(UserRepository userRepository, String phone) {
        if (phone == null || phone.trim().isEmpty()) {
            return false;
        }

        String normalized = normalizePhoneForStorage(phone);
        if (normalized != null && userRepository.findByPhoneNumber(normalized).isPresent()) {
            return true;
        }

        String localDigits = extractLocalPhoneDigits(phone);
        if (userRepository.findByPhoneNumber(localDigits).isPresent()) {
            return true;
        }

        String digitsOnly = phone.replaceAll("\\D", "");
        return userRepository.findByPhoneNumber(digitsOnly).isPresent();
    }
}
