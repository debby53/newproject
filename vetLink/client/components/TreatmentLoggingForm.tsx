import React, { useState, useEffect, useRef } from 'react';
import { caseAPI, healthRecordAPI, CaseDTO } from '@/lib/apiService';
import { useAuth } from '@/lib/AuthContext';
import { isResolvedCaseStatus } from '@/lib/caseUtils';
import { toast } from 'sonner';

const commonDrugs = [
    "Penicillin G", "Oxytetracycline", "Ivermectin", "Albendazole", "Multivitamin"
];

const conditions = [
    "Mastitis", "Tick Borne Disease", "Worms/Parasites", "Foot Rot", "Pneumonia"
];

export const TreatmentLoggingForm: React.FC = () => {
    const { user } = useAuth();
    const dropdownRef = useRef<HTMLDivElement>(null);

    const [formData, setFormData] = useState({
        caseId: '',
        diagnosis: '',
        drugName: '',
        batchNumber: '',
        dosage: '',
        notes: ''
    });

    const [cases, setCases] = useState<CaseDTO[]>([]);
    const [filteredCases, setFilteredCases] = useState<CaseDTO[]>([]);
    const [caseSearch, setCaseSearch] = useState('');
    const [showCaseDropdown, setShowCaseDropdown] = useState(false);
    const [suggestions, setSuggestions] = useState<string[]>([]);
    const [isOffline, setIsOffline] = useState(!navigator.onLine);
    const [isLoading, setIsLoading] = useState(false);
    const [isSubmitting, setIsSubmitting] = useState(false);

    useEffect(() => {
        const handleStatusChange = () => {
            setIsOffline(!navigator.onLine);
        };
        window.addEventListener('online', handleStatusChange);
        window.addEventListener('offline', handleStatusChange);
        return () => {
            window.removeEventListener('online', handleStatusChange);
            window.removeEventListener('offline', handleStatusChange);
        };
    }, []);

    useEffect(() => {
        loadCases();
    }, [user?.id, user?.role]);

    useEffect(() => {
        const handleClickOutside = (event: MouseEvent) => {
            if (dropdownRef.current && !dropdownRef.current.contains(event.target as Node)) {
                setShowCaseDropdown(false);
            }
        };

        document.addEventListener('mousedown', handleClickOutside);
        return () => document.removeEventListener('mousedown', handleClickOutside);
    }, []);

    const loadCases = async () => {
        if (!user?.id) return;
        setIsLoading(true);
        try {
            let casesData: CaseDTO[] = [];

            if (user.role === 'farmer') {
                casesData = await caseAPI.getCasesByFarmerId(user.id);
            } else if (user.role === 'cahw') {
                try {
                    casesData = await caseAPI.getCasesByCAHWLocation(user.id);
                } catch {
                    // fallback: try fetching by cahw id directly
                    try {
                        casesData = await caseAPI.getCasesByCAHWId(user.id);
                    } catch {
                        casesData = await caseAPI.getAllCases();
                    }
                }
            } else if (user.role === 'veterinarian') {
                try {
                    casesData = await caseAPI.getCasesByVeterinarianId(user.id);
                } catch {
                    casesData = await caseAPI.getAllCases();
                }
            } else {
                casesData = await caseAPI.getAllCases();
            }

            // Show all cases that are not yet fully resolved/closed so any
            // case in the system can have a treatment logged against it.
            const available = (casesData || []).filter(
                (c) => !isResolvedCaseStatus(c.status)
            );
            // If no non-resolved cases exist, fall back to showing everything
            const displayCases = available.length > 0 ? available : (casesData || []);
            setCases(displayCases);
            setFilteredCases(displayCases);
        } catch (err: any) {
            console.error('Error loading cases:', err);
            toast.error('Failed to load cases. Please try again.');
        } finally {
            setIsLoading(false);
        }
    };

    const handleCaseSearch = (value: string) => {
        setCaseSearch(value);
        setShowCaseDropdown(true);

        if (value.trim() === '') {
            setFilteredCases(cases);
        } else {
            const query = value.toLowerCase();
            const filtered = cases.filter((caseItem) =>
                (caseItem.title || '').toLowerCase().includes(query) ||
                (caseItem.animalName || '').toLowerCase().includes(query) ||
                (caseItem.farmerName || '').toLowerCase().includes(query) ||
                (caseItem.id?.toString() || '').includes(query)
            );
            setFilteredCases(filtered);
        }
    };

    const selectCase = (caseItem: CaseDTO) => {
        setFormData({ ...formData, caseId: caseItem.id?.toString() || '' });
        setCaseSearch(
            `#${caseItem.id} - ${caseItem.animalName || 'Unknown animal'} (${caseItem.farmerName || 'Farmer'})`
        );
        setShowCaseDropdown(false);
    };

    const selectedCase = cases.find((c) => c.id?.toString() === formData.caseId);

    const handleDrugInput = (e: React.ChangeEvent<HTMLInputElement>) => {
        const val = e.target.value;
        setFormData({ ...formData, drugName: val });
        if (val.length > 0) {
            const filtered = commonDrugs.filter(d => d.toLowerCase().includes(val.toLowerCase()));
            setSuggestions(filtered);
        } else {
            setSuggestions([]);
        }
    };

    const selectDrug = (drug: string) => {
        setFormData({ ...formData, drugName: drug });
        setSuggestions([]);
    };

    const handleSubmit = async (e: React.FormEvent) => {
        e.preventDefault();

        if (!formData.caseId || !selectedCase) {
            toast.error('Please select a case');
            return;
        }

        const treatmentSummary = [
            `Drug: ${formData.drugName}`,
            `Batch: ${formData.batchNumber}`,
            `Dosage: ${formData.dosage} ml`,
            formData.notes ? `Notes: ${formData.notes}` : '',
        ].filter(Boolean).join('. ');

        if (isOffline) {
            const pending = JSON.parse(localStorage.getItem('pendingTreatments') || '[]');
            pending.push({ ...formData, caseId: formData.caseId, timestamp: new Date().toISOString() });
            localStorage.setItem('pendingTreatments', JSON.stringify(pending));
            toast.warning("Offline mode: Treatment saved locally. Will sync when online.");
        } else {
            setIsSubmitting(true);
            try {
                await caseAPI.updateCase(Number(formData.caseId), {
                    ...selectedCase,
                    diagnosis: formData.diagnosis,
                    treatment: treatmentSummary,
                });

                if (selectedCase.animalId) {
                    await healthRecordAPI.createHealthRecord({
                        animalId: selectedCase.animalId,
                        recordType: 'TREATMENT',
                        details: treatmentSummary,
                        diagnosis: formData.diagnosis,
                        treatment: `${formData.drugName} (${formData.dosage} ml)`,
                    });
                }

                toast.success("Treatment logged successfully!");
            } catch (err: any) {
                toast.error(err?.message || 'Failed to log treatment');
                setIsSubmitting(false);
                return;
            } finally {
                setIsSubmitting(false);
            }
        }

        setFormData({ caseId: '', diagnosis: '', drugName: '', batchNumber: '', dosage: '', notes: '' });
        setCaseSearch('');
    };

    return (
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-8 max-w-2xl mx-auto">
            <div className="mb-6">
                <h2 className="text-3xl font-bold text-foreground flex items-center gap-3">
                    <div className="h-10 w-10 rounded-lg bg-primary flex items-center justify-center">
                        <svg className="h-6 w-6 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" />
                        </svg>
                    </div>
                    Log Treatment
                    {isOffline && (
                        <span className="text-sm font-normal text-destructive bg-destructive/10 px-3 py-1 rounded-full">
                            Offline Mode
                        </span>
                    )}
                </h2>
                <p className="text-muted-foreground mt-2">Select a case and record treatment details</p>
            </div>

            <form onSubmit={handleSubmit} className="space-y-5">
                <div className="relative" ref={dropdownRef}>
                    <label className="block text-sm font-semibold text-foreground mb-2">
                        Select Case <span className="text-destructive">*</span>
                    </label>
                    <div className="relative">
                        <input
                            type="text"
                            value={caseSearch}
                            onChange={(e) => handleCaseSearch(e.target.value)}
                            onFocus={() => setShowCaseDropdown(true)}
                            placeholder="Search by case ID, animal, or farmer..."
                            className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all"
                            required={!formData.caseId}
                        />
                    </div>

                    {showCaseDropdown && (
                        <div className="absolute z-20 w-full mt-2 bg-white border-2 border-gray-200 rounded-lg shadow-lg max-h-60 overflow-y-auto">
                            {isLoading ? (
                                <div className="p-4 text-center text-muted-foreground">Loading cases…</div>
                            ) : filteredCases.length > 0 ? (
                                filteredCases.map((caseItem) => {
                                    const statusColor =
                                        caseItem.status === 'OPEN' ? 'bg-yellow-100 text-yellow-800' :
                                        caseItem.status === 'IN_PROGRESS' ? 'bg-blue-100 text-blue-800' :
                                        caseItem.status === 'ASSIGNED' || caseItem.status === 'RECEIVED' ? 'bg-indigo-100 text-indigo-800' :
                                        'bg-gray-100 text-gray-700';
                                    return (
                                        <div
                                            key={caseItem.id}
                                            onClick={() => selectCase(caseItem)}
                                            className="px-4 py-3 hover:bg-primary/5 cursor-pointer border-b border-gray-100 last:border-0 transition-colors"
                                        >
                                            <div className="flex items-center justify-between gap-2">
                                                <div className="min-w-0">
                                                    <p className="font-semibold text-foreground truncate">
                                                        Case #{caseItem.id} — {caseItem.animalName || 'Unknown animal'}
                                                    </p>
                                                    <p className="text-sm text-muted-foreground truncate">
                                                        {caseItem.farmerName || 'Farmer'} · {caseItem.caseType || caseItem.title}
                                                    </p>
                                                </div>
                                                <span className={`text-xs font-medium px-2 py-1 rounded shrink-0 ${statusColor}`}>
                                                    {caseItem.status}
                                                </span>
                                            </div>
                                        </div>
                                    );
                                })
                            ) : (
                                <div className="p-4 text-center text-muted-foreground">
                                    No cases found in the system.
                                </div>
                            )}
                        </div>
                    )}
                </div>

                <div>
                    <label className="block text-sm font-semibold text-foreground mb-2">
                        Diagnosis <span className="text-destructive">*</span>
                    </label>
                    <select
                        value={formData.diagnosis}
                        onChange={e => setFormData({ ...formData, diagnosis: e.target.value })}
                        required
                        className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all"
                    >
                        <option value="">Select Condition</option>
                        {conditions.map(c => <option key={c} value={c}>{c}</option>)}
                    </select>
                </div>

                <div className="relative">
                    <label className="block text-sm font-semibold text-foreground mb-2">
                        Drug Administered <span className="text-destructive">*</span>
                    </label>
                    <input
                        type="text"
                        value={formData.drugName}
                        onChange={handleDrugInput}
                        required
                        placeholder="Search or type drug name..."
                        className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all"
                    />
                    {suggestions.length > 0 && (
                        <div className="absolute z-10 w-full mt-2 bg-white border-2 border-gray-200 rounded-lg shadow-lg max-h-48 overflow-y-auto">
                            {suggestions.map(s => (
                                <div
                                    key={s}
                                    onClick={() => selectDrug(s)}
                                    className="px-4 py-3 hover:bg-primary/5 cursor-pointer border-b border-gray-100 last:border-0 transition-colors"
                                >
                                    {s}
                                </div>
                            ))}
                        </div>
                    )}
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                    <div>
                        <label className="block text-sm font-semibold text-foreground mb-2">
                            Batch No. <span className="text-destructive">*</span>
                        </label>
                        <input
                            type="text"
                            value={formData.batchNumber}
                            onChange={e => setFormData({ ...formData, batchNumber: e.target.value })}
                            required
                            placeholder="e.g., BT-2024-001"
                            className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all"
                        />
                    </div>
                    <div>
                        <label className="block text-sm font-semibold text-foreground mb-2">
                            Dosage (ml) <span className="text-destructive">*</span>
                        </label>
                        <input
                            type="number"
                            step="0.1"
                            value={formData.dosage}
                            onChange={e => setFormData({ ...formData, dosage: e.target.value })}
                            required
                            placeholder="e.g., 5.0"
                            className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all"
                        />
                    </div>
                </div>

                <div>
                    <label className="block text-sm font-semibold text-foreground mb-2">
                        Additional Notes
                    </label>
                    <textarea
                        value={formData.notes}
                        onChange={e => setFormData({ ...formData, notes: e.target.value })}
                        placeholder="Any additional observations or instructions..."
                        rows={3}
                        className="w-full px-4 py-3 border-2 border-gray-200 rounded-lg focus:border-primary focus:ring-2 focus:ring-primary/20 outline-none transition-all resize-none"
                    />
                </div>

                <button
                    type="submit"
                    disabled={isSubmitting}
                    className="w-full bg-primary hover:bg-primary/90 text-white font-semibold py-4 rounded-lg transition-all shadow-md hover:shadow-lg flex items-center justify-center gap-2 disabled:opacity-50"
                >
                    {isSubmitting ? 'Saving...' : 'Record Treatment'}
                </button>
            </form>
        </div>
    );
};
