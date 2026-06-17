/**
 * Date utility functions for handling Java LocalDateTime array format
 * and other date formats from the backend
 */

/**
 * Parse date value that could be in various formats:
 * - Java LocalDateTime array: [year, month, day, hour, minute, second, nano]
 * - ISO string
 * - Timestamp number
 */
const INVALID_DATE = new Date(Number.NaN);

export const parseDate = (dateValue: any): Date => {
    if (dateValue === null || dateValue === undefined || dateValue === '') {
        return INVALID_DATE;
    }

    // Handle array format from Java LocalDateTime: [year, month, day, hour, minute, second, nano]
    if (Array.isArray(dateValue)) {
        if (dateValue.length < 3) return INVALID_DATE;
        const [year, month, day, hour = 0, minute = 0, second = 0] = dateValue;
        if (!year || year < 1970) return INVALID_DATE;
        // month is 1-indexed in the array, but Date constructor expects 0-indexed
        return new Date(year, month - 1, day, hour, minute, second);
    }

    // Reject numeric zero (epoch placeholder used by some backends to mean "no date")
    if (dateValue === 0) return INVALID_DATE;

    // Handle string or number format
    const parsed = new Date(dateValue);
    const t = parsed.getTime();
    if (isNaN(t) || !isFinite(t)) return INVALID_DATE;
    // Reject very old dates (year < 1970) which usually mean "unset" in backend data
    if (parsed.getFullYear() < 1970) return INVALID_DATE;
    return parsed;
};

export const isValidDate = (dateValue: any): boolean => {
    const date = parseDate(dateValue);
    return !Number.isNaN(date.getTime());
};

/**
 * Format date for display (short format)
 */
export const formatDate = (dateValue: any): string => {
    try {
        const date = parseDate(dateValue);
        const t = date.getTime();
        // Guard against NaN, Infinity, and epoch-zero placeholder dates from bad backends
        if (!isFinite(t) || isNaN(t)) return 'N/A';
        const formatted = date.toLocaleDateString('en-US', {
            year: 'numeric',
            month: 'short',
            day: 'numeric'
        });
        // Some browsers return the string "Invalid Date" instead of throwing
        if (!formatted || formatted === 'Invalid Date') return 'N/A';
        return formatted;
    } catch (err) {
        console.error('Error formatting date:', err);
        return 'N/A';
    }
};

/**
 * Format date and time for display (long format)
 */
export const formatDateTime = (dateValue: any): string => {
    try {
        const date = parseDate(dateValue);
        const t = date.getTime();
        if (!isFinite(t) || isNaN(t)) return 'N/A';
        const formatted = date.toLocaleString('en-US', {
            year: 'numeric',
            month: 'short',
            day: 'numeric',
            hour: '2-digit',
            minute: '2-digit'
        });
        if (!formatted || formatted === 'Invalid Date') return 'N/A';
        return formatted;
    } catch (err) {
        console.error('Error formatting date time:', err);
        return 'N/A';
    }
};

/**
 * Format date for input fields (YYYY-MM-DD)
 */
export const formatDateForInput = (dateValue: any): string => {
    try {
        const date = parseDate(dateValue);
        if (isNaN(date.getTime())) return '';
        return date.toISOString().split('T')[0];
    } catch (err) {
        console.error('Error formatting date for input:', err);
        return '';
    }
};

/**
 * Get relative time string (e.g., "2 hours ago")
 */
export const getRelativeTime = (dateValue: any): string => {
    try {
        const date = parseDate(dateValue);
        if (isNaN(date.getTime())) return 'N/A';

        const now = new Date();
        const diffMs = now.getTime() - date.getTime();
        const diffSec = Math.floor(diffMs / 1000);
        const diffMin = Math.floor(diffSec / 60);
        const diffHour = Math.floor(diffMin / 60);
        const diffDay = Math.floor(diffHour / 24);

        if (diffSec < 60) return 'just now';
        if (diffMin < 60) return `${diffMin} minute${diffMin > 1 ? 's' : ''} ago`;
        if (diffHour < 24) return `${diffHour} hour${diffHour > 1 ? 's' : ''} ago`;
        if (diffDay < 7) return `${diffDay} day${diffDay > 1 ? 's' : ''} ago`;

        return formatDate(dateValue);
    } catch (err) {
        console.error('Error getting relative time:', err);
        return 'N/A';
    }
};
