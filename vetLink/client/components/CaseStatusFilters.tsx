import { useLanguage } from '@/lib/LanguageContext';
import {
  CASE_STATUS_FILTERS,
  getCaseStatusDisplay,
} from '@/lib/caseUtils';

type CaseStatusFiltersProps = {
  statusFilter: string;
  onStatusFilterChange: (status: string) => void;
  statusCounts?: Record<string, number>;
  totalCount?: number;
  filteredCount?: number;
};

export default function CaseStatusFilters({
  statusFilter,
  onStatusFilterChange,
  statusCounts,
  totalCount,
  filteredCount,
}: CaseStatusFiltersProps) {
  const { t } = useLanguage();

  const tr = (key: string, fallback: string) => {
    const value = t(key);
    return value && value !== key ? value : fallback;
  };

  const filters = ['all', ...CASE_STATUS_FILTERS];
  const activeLabel =
    statusFilter === 'all'
      ? tr('allCases', 'All Cases')
      : getCaseStatusDisplay(statusFilter).label;

  return (
    <div className="space-y-3">
      <div className="flex gap-2 flex-wrap">
        {filters.map((status) => {
          const count = statusCounts?.[status];
          const label =
            status === 'all'
              ? tr('allCases', 'All Cases')
              : getCaseStatusDisplay(status).label;

          return (
            <button
              key={status}
              onClick={() => onStatusFilterChange(status)}
              className={`px-4 py-2 rounded-lg font-medium text-sm transition-all ${
                statusFilter === status
                  ? 'bg-primary text-white'
                  : 'bg-gray-100 text-foreground hover:bg-gray-200'
              }`}
            >
              {label}
              {typeof count === 'number' ? ` (${count})` : ''}
            </button>
          );
        })}
      </div>

      {statusFilter !== 'all' && typeof totalCount === 'number' && typeof filteredCount === 'number' && (
        <div className="flex flex-wrap items-center gap-3 text-sm text-muted-foreground">
          <span>
            Showing {filteredCount} of {totalCount} cases with status &quot;{activeLabel}&quot;
          </span>
          {filteredCount === 0 && (
            <button
              type="button"
              onClick={() => onStatusFilterChange('all')}
              className="font-semibold text-primary hover:underline"
            >
              Show all cases
            </button>
          )}
        </div>
      )}
    </div>
  );
}
