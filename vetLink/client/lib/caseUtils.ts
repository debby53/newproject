import { parseDate, isValidDate } from '@/lib/dateUtils';

export const CASE_STATUS_FILTERS = [
  'OPEN',
  'RECEIVED',
  'IN_PROGRESS',
  'COMPLETED',
  'RESOLVED',
  'CLOSED',
] as const;

export type CaseTimeRange = 'week' | 'month' | 'year' | 'all';

export const normalizeCaseStatus = (status?: string) =>
  (status || '').toUpperCase().replace(/-/g, '_');

export function isResolvedCaseStatus(status?: string): boolean {
  const normalized = normalizeCaseStatus(status);
  return normalized === 'COMPLETED' || normalized === 'RESOLVED' || normalized === 'CLOSED';
}

export function isActiveCaseStatus(status?: string): boolean {
  const normalized = normalizeCaseStatus(status);
  return (
    normalized === 'OPEN' ||
    normalized === 'ASSIGNED' ||
    normalized === 'RECEIVED' ||
    normalized === 'IN_PROGRESS'
  );
}

export function matchesCaseStatusFilter(caseStatus?: string, filter?: string): boolean {
  if (!filter || filter === 'all') return true;
  const normalizedCase = normalizeCaseStatus(caseStatus);
  const normalizedFilter = normalizeCaseStatus(filter);
  if (normalizedFilter === 'RECEIVED') {
    return normalizedCase === 'RECEIVED' || normalizedCase === 'ASSIGNED';
  }
  return normalizedCase === normalizedFilter;
}

export function getCaseStatusDisplay(status?: string) {
  const normalized = normalizeCaseStatus(status);
  const displayStatus = normalized === 'ASSIGNED' ? 'RECEIVED' : normalized;

  switch (displayStatus) {
    case 'OPEN':
      return { label: 'Open', className: 'bg-yellow-100 text-yellow-800' };
    case 'RECEIVED':
      return { label: 'Received', className: 'bg-indigo-100 text-indigo-800' };
    case 'IN_PROGRESS':
      return { label: 'In Progress', className: 'bg-blue-100 text-blue-800' };
    case 'COMPLETED':
      return { label: 'Completed', className: 'bg-green-100 text-green-800' };
    case 'RESOLVED':
      return { label: 'Resolved', className: 'bg-green-100 text-green-800' };
    case 'CLOSED':
      return { label: 'Closed', className: 'bg-gray-100 text-gray-800' };
    default:
      return { label: status || 'Unknown', className: 'bg-gray-100 text-gray-800' };
  }
}

export function filterCasesByTimeRange<T extends { createdAt?: unknown }>(
  cases: T[],
  range: CaseTimeRange
): T[] {
  if (range === 'all') return cases;

  const now = new Date();
  let start: Date;

  if (range === 'week') {
    start = new Date(now);
    start.setDate(now.getDate() - 7);
    start.setHours(0, 0, 0, 0);
  } else if (range === 'month') {
    start = new Date(now.getFullYear(), now.getMonth(), 1);
  } else {
    start = new Date(now.getFullYear(), 0, 1);
  }

  return cases.filter((c) => {
    const date = parseDate(c.createdAt);
    return isValidDate(c.createdAt) && date >= start && date <= now;
  });
}

export function buildMonthlyTrendData(
  cases: Array<{ createdAt?: unknown; status?: string }>,
  monthCount = 6
) {
  const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const data: Array<{ name: string; total: number; resolved: number; active: number }> = [];

  for (let i = monthCount - 1; i >= 0; i--) {
    const date = new Date();
    date.setDate(1);
    date.setMonth(date.getMonth() - i);

    const monthStart = new Date(date.getFullYear(), date.getMonth(), 1);
    const monthEnd = new Date(date.getFullYear(), date.getMonth() + 1, 0, 23, 59, 59, 999);

    const monthlyCases = cases.filter((c) => {
      const caseDate = parseDate(c.createdAt);
      return isValidDate(c.createdAt) && caseDate >= monthStart && caseDate <= monthEnd;
    });

    const resolvedCount = monthlyCases.filter((c) => isResolvedCaseStatus(c.status)).length;

    data.push({
      name: `${monthNames[date.getMonth()]} ${date.getFullYear()}`,
      total: monthlyCases.length,
      resolved: resolvedCount,
      active: monthlyCases.length - resolvedCount,
    });
  }

  return data;
}

export function countCasesByStatus<T extends { status?: string }>(cases: T[]) {
  const counts: Record<string, number> = { all: cases.length };
  CASE_STATUS_FILTERS.forEach((status) => {
    counts[status] = cases.filter((c) => matchesCaseStatusFilter(c.status, status)).length;
  });
  return counts;
}
