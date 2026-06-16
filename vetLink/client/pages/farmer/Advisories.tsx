import { useState, useEffect, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import SidebarLayout from '@/components/SidebarLayout';
import { useLanguage } from '@/lib/LanguageContext';
import { useAuth } from '@/lib/AuthContext';
import {
  Zap,
  Stethoscope,
  Heart,
  AlertTriangle,
  Pill,
  ShieldCheck,
  Search,
  Plus,
  Pencil,
  Trash2,
  Loader2,
} from 'lucide-react';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Badge } from '@/components/ui/badge';
import { Textarea } from '@/components/ui/textarea';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from '@/components/ui/alert-dialog';
import { advisoryAPI, caseAPI, AdvisoryCategory, AdvisoryDTO } from '@/lib/apiService';
import { formatDate } from '@/lib/dateUtils';
import { toast } from 'sonner';

type AdvisoryFormState = {
  category: AdvisoryCategory;
  title: string;
  content: string;
  symptoms: string;
  treatment: string;
  prevention: string;
  location: string;
};

const emptyForm = (category: AdvisoryCategory): AdvisoryFormState => ({
  category,
  title: '',
  content: '',
  symptoms: '',
  treatment: '',
  prevention: '',
  location: '',
});

export default function Advisories() {
  const { t } = useLanguage();
  const { user } = useAuth();
  const navigate = useNavigate();
  const canManage = user?.role === 'admin' || user?.role === 'veterinarian';

  const [advisories, setAdvisories] = useState<AdvisoryDTO[]>([]);
  const [outbreakCases, setOutbreakCases] = useState<any[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isSaving, setIsSaving] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [activeTab, setActiveTab] = useState('treatment');
  const [formOpen, setFormOpen] = useState(false);
  const [editingAdvisory, setEditingAdvisory] = useState<AdvisoryDTO | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<AdvisoryDTO | null>(null);
  const [formState, setFormState] = useState<AdvisoryFormState>(emptyForm('TREATMENT'));

  const rationPath =
    user?.role === 'farmer' ? '/farmer/rations' : null;

  useEffect(() => {
    void loadData();
    const onFocus = () => void loadData(true);
    window.addEventListener('focus', onFocus);
    return () => window.removeEventListener('focus', onFocus);
  }, [user?.id, user?.role]);

  const loadOutbreakCases = async (): Promise<any[]> => {
    try {
      let cases: any[] = [];
      if (user?.role === 'farmer' && user.id) {
        cases = await caseAPI.getCasesByFarmerId(user.id);
      } else if (user?.role === 'cahw' && user.id) {
        cases = await caseAPI.getCasesByCAHWLocation(user.id);
      } else if (user?.role === 'admin' || user?.role === 'veterinarian') {
        cases = await caseAPI.getAllCases();
      }
      return (cases || []).filter(
        (c: any) =>
          (c.severity >= 8 || c.severity === 'HIGH' || c.severity === 'CRITICAL') &&
          !['COMPLETED', 'RESOLVED', 'CLOSED'].includes((c.status || '').toUpperCase())
      );
    } catch {
      return [];
    }
  };

  const loadData = async (silent = false) => {
    if (!silent) setIsLoading(true);
    try {
      const [advisoryResult, outbreakResult] = await Promise.allSettled([
        advisoryAPI.getAdvisories(),
        loadOutbreakCases(),
      ]);

      if (advisoryResult.status === 'fulfilled') {
        setAdvisories(Array.isArray(advisoryResult.value) ? advisoryResult.value : []);
      } else {
        console.error('Failed to load advisories:', advisoryResult.reason);
        if (!silent) toast.error('Failed to load advisories');
        setAdvisories([]);
      }

      if (outbreakResult.status === 'fulfilled') {
        setOutbreakCases(outbreakResult.value);
      } else {
        setOutbreakCases([]);
      }
    } catch (error) {
      console.error('Failed to load advisories:', error);
      if (!silent) toast.error('Failed to load advisories');
    } finally {
      if (!silent) setIsLoading(false);
    }
  };

  const byCategory = useMemo(() => {
    const grouped: Record<AdvisoryCategory, AdvisoryDTO[]> = {
      TREATMENT: [],
      TIPS: [],
      OUTBREAK: [],
      RATION: [],
    };
    advisories.forEach((item) => {
      const key = (item.category || '').toUpperCase() as AdvisoryCategory;
      if (grouped[key]) grouped[key].push(item);
    });
    return grouped;
  }, [advisories]);

  const filteredTreatments = byCategory.TREATMENT.filter(
    (item) =>
      item.title.toLowerCase().includes(searchTerm.toLowerCase()) ||
      (item.symptoms || '').toLowerCase().includes(searchTerm.toLowerCase())
  );

  const openCreateForm = (category: AdvisoryCategory) => {
    setEditingAdvisory(null);
    setFormState(emptyForm(category));
    setFormOpen(true);
  };

  const openEditForm = (advisory: AdvisoryDTO) => {
    setEditingAdvisory(advisory);
    setFormState({
      category: (advisory.category as AdvisoryCategory) || 'TREATMENT',
      title: advisory.title || '',
      content: advisory.content || '',
      symptoms: advisory.symptoms || '',
      treatment: advisory.treatment || '',
      prevention: advisory.prevention || '',
      location: advisory.location || '',
    });
    setFormOpen(true);
  };

  const handleSave = async (event: React.FormEvent) => {
    event.preventDefault();
    setIsSaving(true);
    try {
      const payload: AdvisoryDTO = {
        category: formState.category,
        title: formState.title.trim(),
        content: formState.content.trim() || undefined,
        symptoms: formState.symptoms.trim() || undefined,
        treatment: formState.treatment.trim() || undefined,
        prevention: formState.prevention.trim() || undefined,
        location: formState.location.trim() || undefined,
      };

      if (editingAdvisory?.id) {
        await advisoryAPI.updateAdvisory(editingAdvisory.id, payload);
        toast.success('Advisory updated');
      } else {
        await advisoryAPI.createAdvisory(payload);
        toast.success('Advisory published');
      }

      setFormOpen(false);
      setEditingAdvisory(null);
      await loadData();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Failed to save advisory');
    } finally {
      setIsSaving(false);
    }
  };

  const handleDelete = async () => {
    if (!deleteTarget?.id) return;
    try {
      await advisoryAPI.deleteAdvisory(deleteTarget.id);
      toast.success('Advisory removed');
      setDeleteTarget(null);
      await loadData();
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Failed to delete advisory');
    }
  };

  const ManageActions = ({ advisory }: { advisory: AdvisoryDTO }) =>
    canManage ? (
      <div className="flex gap-2 mt-3 pt-3 border-t border-gray-100">
        <button
          type="button"
          onClick={() => openEditForm(advisory)}
          className="inline-flex items-center gap-1 text-xs font-medium text-primary hover:underline"
        >
          <Pencil className="h-3.5 w-3.5" />
          Edit
        </button>
        <button
          type="button"
          onClick={() => setDeleteTarget(advisory)}
          className="inline-flex items-center gap-1 text-xs font-medium text-red-600 hover:underline"
        >
          <Trash2 className="h-3.5 w-3.5" />
          Delete
        </button>
      </div>
    ) : null;

  const categoryLabel = (category: AdvisoryCategory) => {
    switch (category) {
      case 'TREATMENT':
        return t('treatmentGuide');
      case 'TIPS':
        return t('healthTips');
      case 'OUTBREAK':
        return t('outbreaks');
      case 'RATION':
        return t('feedAndRations');
      default:
        return category;
    }
  };

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-8">
        <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
          <div>
            <h1 className="text-4xl font-bold text-foreground mb-2 flex items-center gap-3">
              <ShieldCheck className="h-10 w-10 text-primary" />
              {t('advisoryTitle')}
            </h1>
            <p className="text-muted-foreground">{t('advisorySubtitle')}</p>
          </div>
          {canManage && (
            <Button
              onClick={() => openCreateForm(
                activeTab === 'tips'
                  ? 'TIPS'
                  : activeTab === 'outbreaks'
                    ? 'OUTBREAK'
                    : activeTab === 'ration'
                      ? 'RATION'
                      : 'TREATMENT'
              )}
              className="gap-2"
            >
              <Plus className="h-4 w-4" />
              Add Advisory
            </Button>
          )}
        </div>

        {isLoading ? (
          <div className="flex items-center justify-center py-20 text-muted-foreground">
            <Loader2 className="h-6 w-6 animate-spin mr-2" />
            Loading advisories...
          </div>
        ) : (
          <Tabs value={activeTab} onValueChange={setActiveTab} className="w-full">
            <TabsList className="grid w-full grid-cols-1 md:grid-cols-4 h-auto">
              <TabsTrigger value="ration" className="py-3">
                <Zap className="mr-2 h-4 w-4" /> {t('feedAndRations')}
              </TabsTrigger>
              <TabsTrigger value="treatment" className="py-3">
                <Pill className="mr-2 h-4 w-4" /> {t('treatmentGuide')}
              </TabsTrigger>
              <TabsTrigger value="tips" className="py-3">
                <Heart className="mr-2 h-4 w-4" /> {t('healthTips')}
              </TabsTrigger>
              <TabsTrigger value="outbreaks" className="py-3">
                <AlertTriangle className="mr-2 h-4 w-4" /> {t('outbreaks')} ({byCategory.OUTBREAK.length + outbreakCases.length})
              </TabsTrigger>
            </TabsList>

            <TabsContent value="ration" className="mt-6 space-y-6">
              {rationPath && (
                <div className="bg-amber-50 border border-amber-100 rounded-xl p-5 flex flex-col md:flex-row md:items-center md:justify-between gap-4">
                  <div>
                    <h3 className="font-bold text-amber-900">{t('feedAndRations')}</h3>
                    <p className="text-sm text-amber-800 mt-1">Calculate tailored feed rations for your animals.</p>
                  </div>
                  <Button variant="outline" onClick={() => navigate(rationPath)}>
                    Open Feed Calculator
                  </Button>
                </div>
              )}

              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                {byCategory.RATION.map((item) => (
                  <Card key={item.id} className="border-l-4 border-l-amber-500">
                    <CardHeader>
                      <CardTitle className="text-amber-800">{item.title}</CardTitle>
                    </CardHeader>
                    <CardContent>
                      <p className="text-gray-600 leading-relaxed">{item.content}</p>
                      {item.createdByName && (
                        <p className="text-xs text-muted-foreground mt-3">By {item.createdByName}</p>
                      )}
                      <ManageActions advisory={item} />
                    </CardContent>
                  </Card>
                ))}
                {byCategory.RATION.length === 0 && (
                  <div className="col-span-full text-center py-10 text-muted-foreground">
                    No feed & ration advisories yet.
                  </div>
                )}
              </div>
            </TabsContent>

            <TabsContent value="treatment" className="mt-6 space-y-6">
              <div className="flex flex-col md:flex-row gap-4 items-center justify-between bg-blue-50 p-6 rounded-xl border border-blue-100">
                <div>
                  <h3 className="text-lg font-bold text-blue-900">{t('commonTreatmentsDatabase')}</h3>
                  <p className="text-blue-700">{t('searchTreatmentsDesc')}</p>
                </div>
                <div className="relative w-full md:w-96">
                  <Search className="absolute left-3 top-3 h-4 w-4 text-blue-500" />
                  <Input
                    placeholder={t('searchPlaceholderTreatments')}
                    className="pl-10 bg-white border-blue-200"
                    value={searchTerm}
                    onChange={(e) => setSearchTerm(e.target.value)}
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 gap-4">
                {filteredTreatments.map((item) => (
                  <div key={item.id} className="bg-white p-6 rounded-xl border border-gray-100 shadow-sm">
                    <h4 className="text-xl font-bold text-gray-900 mb-2 flex items-center gap-2">
                      <Stethoscope className="h-5 w-5 text-primary" />
                      {item.title}
                    </h4>
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mt-4">
                      <div className="bg-red-50 p-4 rounded-lg">
                        <span className="font-semibold text-red-700 block mb-1">{t('symptoms')}</span>
                        <p className="text-sm text-red-600">{item.symptoms}</p>
                      </div>
                      <div className="bg-green-50 p-4 rounded-lg">
                        <span className="font-semibold text-green-700 block mb-1">{t('recommendedTreatment')}</span>
                        <p className="text-sm text-green-600">{item.treatment}</p>
                      </div>
                      <div className="bg-blue-50 p-4 rounded-lg">
                        <span className="font-semibold text-blue-700 block mb-1">{t('prevention')}</span>
                        <p className="text-sm text-blue-600">{item.prevention}</p>
                      </div>
                    </div>
                    <ManageActions advisory={item} />
                  </div>
                ))}
                {filteredTreatments.length === 0 && (
                  <div className="text-center py-10 text-muted-foreground">
                    {t('noTreatmentsFound')} "{searchTerm}"
                  </div>
                )}
              </div>
            </TabsContent>

            <TabsContent value="tips" className="mt-6">
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                {byCategory.TIPS.map((item) => (
                  <Card key={item.id} className="border-l-4 border-l-purple-500">
                    <CardHeader>
                      <CardTitle className="flex items-center gap-2 text-purple-700">
                        <Heart className="h-5 w-5" />
                        {item.title}
                      </CardTitle>
                    </CardHeader>
                    <CardContent>
                      <p className="text-gray-600 leading-relaxed">{item.content}</p>
                      <ManageActions advisory={item} />
                    </CardContent>
                  </Card>
                ))}
                {byCategory.TIPS.length === 0 && (
                  <div className="col-span-full text-center py-10 text-muted-foreground">
                    No health tips yet.
                  </div>
                )}
              </div>
            </TabsContent>

            <TabsContent value="outbreaks" className="mt-6 space-y-6">
              <div className="bg-red-50 border border-red-200 rounded-xl p-6">
                <h3 className="text-lg font-bold text-red-800 flex items-center gap-2">
                  <AlertTriangle className="h-5 w-5" />
                  {t('activeDiseaseAlerts')}
                </h3>
                <p className="text-red-600 mt-1">{t('activeDiseaseAlertsDesc')}</p>
              </div>

              <div className="space-y-4">
                {byCategory.OUTBREAK.map((item) => (
                  <div key={item.id} className="flex items-start gap-4 bg-white p-6 rounded-xl border border-red-100 shadow-sm">
                    <div className="bg-red-100 p-3 rounded-full shrink-0">
                      <AlertTriangle className="h-6 w-6 text-red-600" />
                    </div>
                    <div className="flex-1">
                      <h4 className="text-lg font-bold text-gray-900">{item.title}</h4>
                      <div className="flex gap-2 mt-1 mb-2">
                        <Badge variant="destructive">{t('criticalAlert')}</Badge>
                        {item.location && <Badge variant="outline">{item.location}</Badge>}
                      </div>
                      <p className="text-gray-600">{item.content}</p>
                      <ManageActions advisory={item} />
                    </div>
                  </div>
                ))}

                {outbreakCases.map((outbreak) => (
                  <div key={`case-${outbreak.id}`} className="flex items-start gap-4 bg-white p-6 rounded-xl border border-orange-100 shadow-sm">
                    <div className="bg-orange-100 p-3 rounded-full shrink-0">
                      <AlertTriangle className="h-6 w-6 text-orange-600" />
                    </div>
                    <div>
                      <h4 className="text-lg font-bold text-gray-900">{outbreak.title}</h4>
                      <div className="flex gap-2 mt-1 mb-2">
                        <Badge variant="destructive">{t('criticalAlert')}</Badge>
                        <Badge variant="outline">{outbreak.caseType || outbreak.animalType}</Badge>
                        <span className="text-xs text-muted-foreground flex items-center self-center">
                          {formatDate(outbreak.createdAt)}
                        </span>
                      </div>
                      <p className="text-gray-600">{outbreak.description}</p>
                      {outbreak.locationName && (
                        <p className="text-sm text-gray-500 mt-2">📍 {t('reportedIn')}: {outbreak.locationName}</p>
                      )}
                    </div>
                  </div>
                ))}

                {byCategory.OUTBREAK.length === 0 && outbreakCases.length === 0 && (
                  <div className="text-center py-12 bg-green-50 rounded-xl border border-green-100">
                    <ShieldCheck className="h-12 w-12 text-green-500 mx-auto mb-3" />
                    <h3 className="text-lg font-bold text-green-900">{t('noActiveOutbreaks')}</h3>
                    <p className="text-green-700">{t('noActiveOutbreaksDesc')}</p>
                  </div>
                )}
              </div>
            </TabsContent>
          </Tabs>
        )}
      </div>

      <Dialog open={formOpen} onOpenChange={setFormOpen}>
        <DialogContent className="sm:max-w-lg max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{editingAdvisory ? 'Edit Advisory' : 'Add Advisory'}</DialogTitle>
            <DialogDescription>
              Publish advice under {categoryLabel(formState.category)}.
            </DialogDescription>
          </DialogHeader>

          <form onSubmit={handleSave} className="space-y-4">
            <div>
              <label className="block text-sm font-medium mb-1">Category</label>
              <select
                value={formState.category}
                onChange={(e) => setFormState({ ...formState, category: e.target.value as AdvisoryCategory })}
                className="w-full rounded-lg border border-gray-300 px-3 py-2 bg-white"
                disabled={!!editingAdvisory}
              >
                <option value="TREATMENT">{t('treatmentGuide')}</option>
                <option value="TIPS">{t('healthTips')}</option>
                <option value="OUTBREAK">{t('outbreaks')}</option>
                <option value="RATION">{t('feedAndRations')}</option>
              </select>
            </div>

            <div>
              <label className="block text-sm font-medium mb-1">Title *</label>
              <Input
                value={formState.title}
                onChange={(e) => setFormState({ ...formState, title: e.target.value })}
                required
              />
            </div>

            {formState.category === 'TREATMENT' && (
              <>
                <div>
                  <label className="block text-sm font-medium mb-1">{t('symptoms')} *</label>
                  <Textarea
                    value={formState.symptoms}
                    onChange={(e) => setFormState({ ...formState, symptoms: e.target.value })}
                    required
                    rows={2}
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium mb-1">{t('recommendedTreatment')} *</label>
                  <Textarea
                    value={formState.treatment}
                    onChange={(e) => setFormState({ ...formState, treatment: e.target.value })}
                    required
                    rows={2}
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium mb-1">{t('prevention')} *</label>
                  <Textarea
                    value={formState.prevention}
                    onChange={(e) => setFormState({ ...formState, prevention: e.target.value })}
                    required
                    rows={2}
                  />
                </div>
              </>
            )}

            {(formState.category === 'TIPS' || formState.category === 'RATION') && (
              <div>
                <label className="block text-sm font-medium mb-1">Content *</label>
                <Textarea
                  value={formState.content}
                  onChange={(e) => setFormState({ ...formState, content: e.target.value })}
                  required
                  rows={4}
                />
              </div>
            )}

            {formState.category === 'OUTBREAK' && (
              <>
                <div>
                  <label className="block text-sm font-medium mb-1">Description *</label>
                  <Textarea
                    value={formState.content}
                    onChange={(e) => setFormState({ ...formState, content: e.target.value })}
                    required
                    rows={4}
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium mb-1">Location (optional)</label>
                  <Input
                    value={formState.location}
                    onChange={(e) => setFormState({ ...formState, location: e.target.value })}
                    placeholder="Sector, District"
                  />
                </div>
              </>
            )}

            <DialogFooter>
              <Button type="button" variant="outline" onClick={() => setFormOpen(false)} disabled={isSaving}>
                Cancel
              </Button>
              <Button type="submit" disabled={isSaving}>
                {isSaving && <Loader2 className="h-4 w-4 animate-spin mr-2" />}
                {editingAdvisory ? 'Save Changes' : 'Publish Advisory'}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <AlertDialog open={!!deleteTarget} onOpenChange={(open) => !open && setDeleteTarget(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Delete advisory?</AlertDialogTitle>
            <AlertDialogDescription>
              This will permanently remove "{deleteTarget?.title}".
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction onClick={handleDelete} className="bg-red-600 hover:bg-red-700">
              Delete
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </SidebarLayout>
  );
}
