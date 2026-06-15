import { useState, useEffect } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import SidebarLayout from '@/components/SidebarLayout';
import { useLanguage } from '@/lib/LanguageContext';
import { useAuth } from '@/lib/AuthContext';
import { Plus, Search, Filter, Eye, CheckCircle, Clock, AlertCircle, Trash2 } from 'lucide-react';
import { toast } from 'sonner';
import { caseAPI, animalAPI, userAPI, CaseDTO, AnimalDTO, UserDTO } from '@/lib/apiService';
import { CustomAlert } from '@/components/CustomAlert';
import CaseCompletionDialog from '@/components/CaseCompletionDialog';
import CaseStatusFilters from '@/components/CaseStatusFilters';
import {
  countCasesByStatus,
  getCaseStatusDisplay,
  matchesCaseStatusFilter,
  normalizeCaseStatus,
} from '@/lib/caseUtils';

export default function VeterinarianCases() {
  const navigate = useNavigate();
  const location = useLocation();
  const { t } = useLanguage();
  const { user } = useAuth();
  const [searchQuery, setSearchQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [showNewCase, setShowNewCase] = useState(false);
  const [cases, setCases] = useState<CaseDTO[]>([]);
  const [sectorCases, setSectorCases] = useState<CaseDTO[]>([]);
  const [escalatedCases, setEscalatedCases] = useState<CaseDTO[]>([]);
  const [showSectorCases, setShowSectorCases] = useState(true);
  const [showEscalatedCases, setShowEscalatedCases] = useState(false);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [showDeleteConfirm, setShowDeleteConfirm] = useState(false);
  const [caseToDelete, setCaseToDelete] = useState<number | null>(null);
  const [showCompleteDialog, setShowCompleteDialog] = useState(false);
  const [caseToComplete, setCaseToComplete] = useState<CaseDTO | null>(null);
  const [isCompleting, setIsCompleting] = useState(false);
  const tr = (key: string, fallback: string) => {
    const value = t(key);
    return value && value !== key ? value : fallback;
  };

  useEffect(() => {
    const params = new URLSearchParams(location.search);
    if (params.get('action') === 'new') {
      setShowNewCase(true);
    }
  }, [location.search]);

  useEffect(() => {
    if (!user?.id) return;

    loadCases();
    const interval = setInterval(() => loadCases(true), 30000);
    const handleFocus = () => loadCases(true);
    window.addEventListener('focus', handleFocus);

    return () => {
      clearInterval(interval);
      window.removeEventListener('focus', handleFocus);
    };
  }, [user?.id]);

  const loadCases = async (silent = false) => {
    if (!user?.id) return;

    if (!silent) {
      setIsLoading(true);
      setError(null);
    }
    try {
      // Load cases assigned to this veterinarian
      const casesData = await caseAPI.getCasesByVeterinarianId(user.id);

      // Load cases in the same sector/location
      let sectorCasesData: CaseDTO[] = [];
      let escalatedCasesData: CaseDTO[] = [];

      try {
        sectorCasesData = await caseAPI.getCasesByVeterinarianLocation(user.id);
        // Keep the full sector list visible in the sector view
        escalatedCasesData = sectorCasesData.filter((c: CaseDTO) => c.isEscalated);
      } catch (err) {
        console.warn('Failed to load sector cases:', err);
      }


      // Fallback: Enrich cases with names if missing from backend
      // This handles the case where backend hasn't been restarted to include new fields
      const allCasesForEnrichment = [...casesData, ...sectorCasesData, ...escalatedCasesData];

      // 1. Enrich Farmer Names
      try {
        const farmersList = await userAPI.getUsersByRole('farmer');
        if (farmersList) {
          const farmerMap = new Map(farmersList.map((f: any) => [f.id, f]));

          // Enrich all cases
          allCasesForEnrichment.forEach(c => {
            if (!c.farmerName && c.farmerId && farmerMap.has(c.farmerId)) {
              c.farmerName = farmerMap.get(c.farmerId).name;
            }
          });
        }
      } catch (e) {
        console.warn('Failed to enrich farmer names', e);
      }

      // 2. Enrich Animal Names (Fetch only missing)
      const missingAnimalIds = new Set(
        allCasesForEnrichment
          .filter(c => !c.animalName && c.animalId)
          .map(c => c.animalId)
      );

      if (missingAnimalIds.size > 0) {
        try {
          await Promise.all(Array.from(missingAnimalIds).map(async (id) => {
            try {
              const animal = await animalAPI.getAnimalById(id);
              // Update all cases
              allCasesForEnrichment.forEach(c => {
                if (c.animalId === id && !c.animalName) {
                  c.animalName = animal.name;
                }
              });
            } catch (e) {
              console.warn(`Failed to fetch animal ${id}`, e);
            }
          }));
        } catch (e) {
          console.warn('Error fetching missing animals', e);
        }
      }

      // Set state with enriched data
      setCases(casesData);
      setSectorCases(sectorCasesData);
      setEscalatedCases(escalatedCasesData);

    } catch (err: any) {
      console.error('Failed to load cases:', err);
      setError(err.message || 'Failed to load cases');
      toast.error('Failed to load cases');
    } finally {
      if (!silent) setIsLoading(false);
    }
  };

  const handleMarkAsInProgress = async (caseId: number) => {
    try {
      const updatedCase = await caseAPI.updateCase(caseId, { status: 'IN_PROGRESS' });
      const updateList = (list: CaseDTO[]) => list.map((c) => (c.id === caseId ? updatedCase : c));
      setCases(updateList(cases));
      setSectorCases(updateList(sectorCases));
      setEscalatedCases(updateList(escalatedCases));
      toast.success('Case marked as in progress');
    } catch (err: any) {
      toast.error(err.message || 'Failed to update case status');
    }
  };

  const handleDeleteCase = async (caseId: number) => {
    setCaseToDelete(caseId);
    setShowDeleteConfirm(true);
  };

  const confirmDeleteCase = async () => {
    if (!caseToDelete) return;
    try {
      await caseAPI.deleteCase(caseToDelete);
      setCases(cases.filter(c => c.id !== caseToDelete));
      setSectorCases(sectorCases.filter(c => c.id !== caseToDelete));
      setEscalatedCases(escalatedCases.filter(c => c.id !== caseToDelete));
      toast.success(t('caseDeleted') || 'Case deleted successfully');
      setShowDeleteConfirm(false);
      setCaseToDelete(null);
    } catch (err: any) {
      toast.error(err.message || 'Failed to delete case');
      setShowDeleteConfirm(false);
    }
  };

  const handleMarkAsReceived = async (caseId: number) => {
    try {
      const updatedCase = await caseAPI.markCaseAsReceived(caseId, user?.id);
      setCases(cases.map(c => c.id === caseId ? updatedCase : c));
      setSectorCases(sectorCases.map(c => c.id === caseId ? updatedCase : c));
      setEscalatedCases(escalatedCases.map(c => c.id === caseId ? updatedCase : c));
      toast.success('Case marked as received');
    } catch (err: any) {
      toast.error(err.message || 'Failed to mark case as received');
    }
  };

  const handleOpenCompleteDialog = (caze: CaseDTO) => {
    setCaseToComplete(caze);
    setShowCompleteDialog(true);
  };

  const handleMarkAsCompleted = async (payload: {
    diagnosis: string;
    treatment: string;
    resolution?: string;
  }) => {
    if (!caseToComplete?.id) return;
    setIsCompleting(true);
    try {
      const updatedCase = await caseAPI.markCaseAsCompleted(caseToComplete.id, {
        diagnosis: payload.diagnosis,
        treatment: payload.treatment,
        resolution: payload.resolution,
        veterinarianId: user?.role === 'veterinarian' ? user.id : undefined,
        cahwId: user?.role === 'cahw' ? user.id : undefined
      });
      setCases(cases.map(c => c.id === caseToComplete.id ? updatedCase : c));
      setSectorCases(sectorCases.map(c => c.id === caseToComplete.id ? updatedCase : c));
      setEscalatedCases(escalatedCases.map(c => c.id === caseToComplete.id ? updatedCase : c));
      toast.success('Case marked as completed and farmer notified');
      setShowCompleteDialog(false);
      setCaseToComplete(null);
    } catch (err: any) {
      toast.error(err.message || 'Failed to mark case as completed');
      throw err;
    } finally {
      setIsCompleting(false);
    }
  };

  const displayCases = showEscalatedCases ? escalatedCases : (showSectorCases ? sectorCases : cases);

  const filteredCases = displayCases.filter((c) => {
    const matchesSearch =
      (c.farmerName || '').toLowerCase().includes(searchQuery.toLowerCase()) ||
      (c.animalName || '').toLowerCase().includes(searchQuery.toLowerCase()) ||
      c.caseType.toLowerCase().includes(searchQuery.toLowerCase());
    const matchesStatus = matchesCaseStatusFilter(c.status, statusFilter);
    return matchesSearch && matchesStatus;
  });

  const statusCounts = countCasesByStatus(displayCases);

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-6">
        {/* Header */}
        <div className="rounded-2xl border border-gray-100 bg-white px-6 py-5 shadow-sm">
          <h1 className="text-3xl md:text-4xl font-extrabold tracking-tight text-foreground">
            {tr('caseManagement', 'Case Management')}
          </h1>
          <p className="mt-2 text-sm md:text-base text-muted-foreground">
            {tr('caseManagementSubtitle', 'Track and manage farmer cases in your care')}
          </p>
        </div>

        {/* View Options */}
        <div className="flex gap-2 flex-wrap">
          {/* 'My Assigned Cases' button removed as requested */}
          <button
            onClick={() => {
              setShowSectorCases(true);
              setShowEscalatedCases(false);
              setStatusFilter('all');
            }}
            className={`px-4 py-2 rounded-lg font-medium text-sm transition-all ${showSectorCases && !showEscalatedCases
              ? 'bg-primary text-white'
              : 'bg-gray-200 text-foreground hover:bg-gray-300'
              }`}
          >
            Cases in My Sector ({sectorCases.length})
          </button>
          <button
            onClick={() => {
              setShowEscalatedCases(true);
              setShowSectorCases(false);
              setStatusFilter('all');
            }}
            className={`px-4 py-2 rounded-lg font-medium text-sm transition-all ${showEscalatedCases
              ? 'bg-red-600 text-white'
              : 'bg-gray-200 text-foreground hover:bg-gray-300'
              }`}
          >
            Escalated Cases ({escalatedCases.length})
          </button>
        </div>

        {/* Filters */}
        <div className="bg-white rounded-2xl shadow-sm border border-gray-100 p-4 md:p-5 space-y-4">
          <div className="flex gap-4 flex-col md:flex-row">
            <div className="flex-1 relative">
              <Search className="absolute left-4 top-1/2 -translate-y-1/2 h-4 w-4 text-gray-500" />
              <input
                type="text"
                placeholder={tr('searchPlaceholderCases', 'Search by farmer, animal, or case type...')}
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full h-11 pl-11 pr-4 border border-gray-300 rounded-xl bg-gray-50/50 text-sm focus:bg-white focus:ring-2 focus:ring-primary/30 focus:border-primary outline-none transition-all"
              />
            </div>
          </div>

          <CaseStatusFilters
            statusFilter={statusFilter}
            onStatusFilterChange={setStatusFilter}
            statusCounts={statusCounts}
            totalCount={displayCases.length}
            filteredCount={filteredCases.length}
          />
        </div>

        {/* Loading State */}
        {isLoading && (
          <div className="text-center py-12 bg-white rounded-lg">
            <p className="text-muted-foreground">{t('loading') || 'Loading cases...'}</p>
          </div>
        )}

        {/* Error State */}
        {error && !isLoading && (
          <div className="bg-red-50 border border-red-200 rounded-lg p-4 flex items-center gap-2">
            <AlertCircle className="h-5 w-5 text-red-500" />
            <p className="text-red-700">{error}</p>
          </div>
        )}

        {/* Cases Table */}
        {!isLoading && filteredCases.length > 0 && (
          <div className="bg-white rounded-lg shadow-sm border border-gray-100 overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full">
                <thead className="bg-gray-50 border-b border-gray-100">
                  <tr>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('caseId')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('farmer')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('animal')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('type')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('status')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('action')}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {filteredCases.map((c) => {
                    return (
                      <tr key={c.id} className="hover:bg-gray-50 transition-colors">
                        <td className="px-6 py-4 font-semibold text-foreground text-sm">#{c.id}</td>
                        <td className="px-6 py-4 text-sm text-foreground">{c.farmerName || 'Unknown'}</td>
                        <td className="px-6 py-4 text-sm text-foreground">{c.animalName || 'Unknown'}</td>
                        <td className="px-6 py-4 text-sm text-foreground">{c.caseType}</td>
                        <td className="px-6 py-4 text-sm">
                          <span className={`inline-flex items-center gap-1 px-3 py-1 rounded-full font-semibold text-xs ${getCaseStatusDisplay(c.status).className}`}>
                            {getCaseStatusDisplay(c.status).label}
                          </span>
                        </td>
                        <td className="px-6 py-4 text-sm space-x-2">
                          {normalizeCaseStatus(c.status) === 'OPEN' && (
                            <button
                              onClick={() => handleMarkAsReceived(c.id!)}
                              className="text-blue-600 font-semibold hover:underline"
                            >
                              Mark Received
                            </button>
                          )}
                          {normalizeCaseStatus(c.status) === 'RECEIVED' && (
                            <button
                              onClick={() => handleMarkAsInProgress(c.id!)}
                              className="text-indigo-600 font-semibold hover:underline"
                            >
                              Start Treatment
                            </button>
                          )}
                          {['OPEN', 'RECEIVED', 'IN_PROGRESS'].includes(normalizeCaseStatus(c.status)) && (
                            <button
                              onClick={() => handleOpenCompleteDialog(c)}
                              className="text-green-600 font-semibold hover:underline"
                            >
                              Mark Completed
                            </button>
                          )}
                          <button
                            onClick={() => navigate(`/veterinarian/cases/${c.id}`)}
                            className="text-primary font-semibold hover:underline"
                          >
                            <Eye className="h-4 w-4 inline" /> View
                          </button>
                          <button
                            onClick={() => handleDeleteCase(c.id!)}
                            className="text-red-600 font-semibold hover:underline"
                          >
                            <Trash2 className="h-4 w-4 inline" /> Delete
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {!isLoading && filteredCases.length === 0 && !error && (
          <div className="text-center py-12 bg-white rounded-lg">
            <p className="text-muted-foreground">{t('noCasesFound')}</p>
          </div>
        )}
      </div>

      {/* Delete Confirmation Dialog */}
      <CustomAlert
        open={showDeleteConfirm}
        onOpenChange={setShowDeleteConfirm}
        title="Delete Case"
        description="Are you sure you want to delete this case? This action cannot be undone and will remove all associated data."
        icon={Trash2}
        iconColor="text-red-500"
        actionLabel="Delete"
        actionColor="bg-red-600 hover:bg-red-700"
        onAction={confirmDeleteCase}
        cancelLabel="Cancel"
        showCancel={true}
      />

      <CaseCompletionDialog
        open={showCompleteDialog}
        onOpenChange={(open) => {
          setShowCompleteDialog(open);
          if (!open) {
            setCaseToComplete(null);
          }
        }}
        caseId={caseToComplete?.id}
        caseTitle={caseToComplete?.title}
        isSubmitting={isCompleting}
        onSubmit={handleMarkAsCompleted}
      />
    </SidebarLayout>
  );
}
