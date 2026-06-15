import { useState, useEffect, useRef } from 'react';
import SidebarLayout from '@/components/SidebarLayout';
import { useNavigate } from 'react-router-dom';
import {
  ArrowLeft,
  AlertCircle,
  Upload,
  X,
  Image,
  Video,
} from 'lucide-react';
import { useLanguage } from '@/lib/LanguageContext';
import { useAuth } from '@/lib/AuthContext';
import { caseAPI, animalAPI } from '@/lib/apiService';
import { toast } from 'sonner';

const ALLOWED_IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
const ALLOWED_VIDEO_TYPES = ['video/mp4', 'video/quicktime', 'video/x-msvideo', 'video/webm'];
const MAX_FILE_SIZE = 100 * 1024 * 1024;

function validateMediaFile(file: File): string | null {
  if (file.size > MAX_FILE_SIZE) {
    return `${file.name}: file exceeds 100MB limit`;
  }
  const isAllowed =
    ALLOWED_IMAGE_TYPES.includes(file.type) || ALLOWED_VIDEO_TYPES.includes(file.type);
  if (!isAllowed) {
    return `${file.name}: unsupported file type`;
  }
  return null;
}

function formatFileSize(bytes: number): string {
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export default function NewCase() {
  const { t } = useLanguage();
  const { user } = useAuth();
  const navigate = useNavigate();
  const [formData, setFormData] = useState({
    animalId: '',
    issue: '',
    duration: '',
    severity: 'medium',
    description: '',
    attachments: [] as File[],
  });

  const [step, setStep] = useState(1);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [animals, setAnimals] = useState<any[]>([]);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const handleInputChange = (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) => {
    const { name, value } = e.target;
    setFormData(prev => ({ ...prev, [name]: value }));
  };

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    if (!e.target.files) return;

    const incoming = Array.from(e.target.files);
    const validFiles: File[] = [];

    incoming.forEach((file) => {
      const error = validateMediaFile(file);
      if (error) {
        toast.error(error);
        return;
      }
      validFiles.push(file);
    });

    if (validFiles.length > 0) {
      setFormData(prev => ({
        ...prev,
        attachments: [...prev.attachments, ...validFiles],
      }));
    }

    if (fileInputRef.current) {
      fileInputRef.current.value = '';
    }
  };

  const removeAttachment = (index: number) => {
    setFormData(prev => ({
      ...prev,
      attachments: prev.attachments.filter((_, i) => i !== index),
    }));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!user?.id) {
      toast.error(t('userNotAuthenticated') || 'User not authenticated');
      return;
    }

    setIsSubmitting(true);
    try {
      // Map severity values to numeric scale
      const severityMap: { [key: string]: number } = {
        low: 2.5,
        medium: 5,
        high: 7.5,
        critical: 10,
      };

      // Find the animal from selected animal
      const selectedAnimal = animals.find(a => a.id.toString() === formData.animalId);
      if (!selectedAnimal) {
        toast.error(t('selectValidAnimal') || 'Please select a valid animal');
        setIsSubmitting(false);
        return;
      }

      /* 
         Remove locationId as per user request. 
         Case location should be derived from the farmer's profile on the backend.
         This also fixes the TypeScript error since locationId is not in CaseDTO.
      */
      const descriptionParts = [
        formData.description.trim(),
        formData.duration ? `Duration: ${formData.duration}` : '',
      ].filter(Boolean);
      const descriptionWithDuration = descriptionParts.join('\n\n');

      const newCase = await caseAPI.createCase({
        farmerId: user.id,
        animalId: parseInt(formData.animalId),
        title: formData.issue,
        description: descriptionWithDuration,
        caseType: selectedAnimal.type,
        severity: severityMap[formData.severity] || 5,
        status: 'OPEN',
      });

      if (!newCase.id) {
        throw new Error('Case was created but no case ID was returned');
      }

      if (formData.attachments.length > 0) {
        for (const file of formData.attachments) {
          await caseAPI.uploadMedia(newCase.id, file, undefined, user.id);
        }
      }

      toast.success(
        formData.attachments.length > 0
          ? t('caseCreatedWithMedia') || 'Case submitted with photos/videos attached'
          : t('caseCreatedSuccess') || 'Case created successfully'
      );
      navigate('/farmer/cases');
    } catch (err: any) {
      console.error('Error creating case:', err);
      toast.error(err.message || t('failedToCreateCase') || 'Failed to create case');
    } finally {
      setIsSubmitting(false);
    }
  };

  const isStep1Complete = formData.animalId;
  const isStep2Complete = formData.issue && formData.duration && formData.severity;

  useEffect(() => {
    loadAnimals();
  }, [user?.id]);

  const loadAnimals = async () => {
    if (!user?.id) return;
    try {
      const farmerAnimals = await animalAPI.getAnimalsByFarmerId(user.id);
      setAnimals(farmerAnimals);
    } catch (err: any) {
      console.error('Error loading animals:', err);
      toast.error(t('failedToLoadAnimals') || 'Failed to load animals');
    }
  };

  const getStepLabel = (stepNum: number) => {
    switch (stepNum) {
      case 1: return t('stepAnimalDetails');
      case 2: return t('stepIssueDetails');
      case 3: return t('stepReview');
      default: return '';
    }
  };

  return (
    <SidebarLayout>
      <div className="max-w-2xl mx-auto p-6 space-y-6">
        {/* Header */}
        <div className="flex items-start gap-4">
          <button
            onClick={() => navigate(-1)}
            className="p-2 hover:bg-gray-100 rounded-lg transition-all"
          >
            <ArrowLeft className="h-5 w-5" />
          </button>
          <div>
            <h1 className="text-3xl font-bold text-foreground">{t('reportNewCase')}</h1>
            <p className="text-muted-foreground mt-1">
              {t('reportCaseSubtitle')}
            </p>
          </div>
        </div>

        {/* Progress Indicator */}
        <div className="flex items-center justify-between">
          {[1, 2, 3].map((s) => (
            <div key={s} className={`flex items-center gap-3 ${step >= s ? 'opacity-100' : 'opacity-50'}`}>
              <div className={`w-10 h-10 rounded-full flex items-center justify-center font-bold text-white ${step >= s ? 'bg-green-600' : 'bg-gray-300'
                }`}>
                {s}
              </div>
              <span className="font-medium text-foreground hidden sm:inline">{getStepLabel(s)}</span>
            </div>
          ))}
        </div>

        {/* Progress Bar Lines */}
        <div className="relative h-1 bg-gray-200 mt-2 mb-6 sm:hidden">
          <div
            className="absolute top-0 left-0 h-full bg-green-600 transition-all duration-300"
            style={{ width: `${((step - 1) / 2) * 100}%` }}
          />
        </div>

        <form onSubmit={handleSubmit} className="space-y-6">
          {/* Step 1: Animal Details */}
          {step === 1 && (
            <div className="bg-white p-8 rounded-lg border border-gray-200 space-y-6">
              <h2 className="text-xl font-bold text-foreground">{t('stepAnimalDetails')}</h2>

              <div>
                <label className="block text-sm font-medium text-foreground mb-2">
                  {t('selectAnimal')} *
                </label>
                <select
                  name="animalId"
                  value={formData.animalId}
                  onChange={handleInputChange}
                  className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent"
                  required
                >
                  <option value="">{t('selectAnimal')}</option>
                  {animals.map((animal) => (
                    <option key={animal.id} value={animal.id}>
                      {animal.name} - {animal.type} {animal.age ? `(${animal.age} ${t('years')})` : ''}
                    </option>
                  ))}
                </select>
              </div>

              <div className="flex gap-3 pt-4">
                <button
                  type="button"
                  onClick={() => navigate('/farmer/cases')}
                  className="flex-1 px-4 py-3 border border-gray-300 rounded-lg font-medium text-foreground hover:bg-gray-50 transition-all"
                >
                  {t('cancel')}
                </button>
                <button
                  type="button"
                  onClick={() => setStep(2)}
                  disabled={!isStep1Complete}
                  className="flex-1 px-4 py-3 bg-green-600 text-white rounded-lg font-medium hover:bg-green-700 transition-all disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {t('next')}
                </button>
              </div>
            </div>
          )}

          {/* Step 2: Issue Details */}
          {step === 2 && (
            <div className="bg-white p-8 rounded-lg border border-gray-200 space-y-6">
              <h2 className="text-xl font-bold text-foreground">{t('stepIssueDetails')}</h2>

              <div>
                <label className="block text-sm font-medium text-foreground mb-2">
                  {t('mainIssue')} *
                </label>
                <input
                  type="text"
                  name="issue"
                  value={formData.issue}
                  onChange={handleInputChange}
                  placeholder={t('issuePlaceholder')}
                  className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent"
                  required
                />
              </div>

              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-medium text-foreground mb-2">
                    {t('duration')} *
                  </label>
                  <select
                    name="duration"
                    value={formData.duration}
                    onChange={handleInputChange}
                    className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent"
                    required
                  >
                    <option value="">{t('selectType')}</option>
                    <option value="less-than-24h">{t('lessThan24h')}</option>
                    <option value="1-3-days">{t('oneToThreeDays')}</option>
                    <option value="3-7-days">{t('threeToSevenDays')}</option>
                    <option value="more-than-week">{t('moreThanWeek')}</option>
                  </select>
                </div>
                <div>
                  <label className="block text-sm font-medium text-foreground mb-2">
                    {t('severity')} *
                  </label>
                  <select
                    name="severity"
                    value={formData.severity}
                    onChange={handleInputChange}
                    className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent"
                  >
                    <option value="low">{t('low')}</option>
                    <option value="medium">{t('medium')}</option>
                    <option value="high">{t('high')}</option>
                    <option value="critical">{t('critical')}</option>
                  </select>
                </div>
              </div>

              <div>
                <label className="block text-sm font-medium text-foreground mb-2">
                  {t('detailedDescription')}
                </label>
                <textarea
                  name="description"
                  value={formData.description}
                  onChange={handleInputChange}
                  placeholder={t('describeObservation')}
                  rows={4}
                  className="w-full px-4 py-3 border border-gray-300 rounded-lg focus:ring-2 focus:ring-green-600 focus:border-transparent resize-none"
                />
              </div>

              <div>
                <label className="block text-sm font-medium text-foreground mb-2">
                  📸 {t('uploadPhotosVideos') || 'Upload Photos or Videos'}
                </label>
                <p className="text-xs text-muted-foreground mb-3">
                  {t('uploadMediaHelp') || 'Attach photos or videos now. They will be submitted together with your case as one report.'}
                </p>
                <input
                  ref={fileInputRef}
                  type="file"
                  multiple
                  accept="image/*,video/*"
                  onChange={handleFileChange}
                  className="hidden"
                  id="case-media-input"
                />
                <label
                  htmlFor="case-media-input"
                  className="flex flex-col items-center justify-center gap-2 w-full px-4 py-6 border-2 border-dashed border-gray-300 rounded-lg cursor-pointer hover:border-green-600 hover:bg-green-50/50 transition-all"
                >
                  <Upload className="h-8 w-8 text-gray-400" />
                  <span className="text-sm font-medium text-foreground">Click to add photos or videos</span>
                  <span className="text-xs text-muted-foreground">
                    {t('supportedFormats') || 'Images (JPG, PNG, GIF, WebP) & Videos (MP4, MOV, AVI, WebM) — max 100MB each'}
                  </span>
                </label>

                {formData.attachments.length > 0 && (
                  <div className="mt-4 space-y-2">
                    {formData.attachments.map((file, index) => {
                      const isVideo = file.type.startsWith('video/');
                      return (
                        <div
                          key={`${file.name}-${index}`}
                          className="flex items-center gap-3 p-3 bg-gray-50 border border-gray-200 rounded-lg"
                        >
                          {isVideo ? (
                            <Video className="h-5 w-5 text-purple-600 shrink-0" />
                          ) : (
                            <Image className="h-5 w-5 text-blue-600 shrink-0" />
                          )}
                          <div className="flex-1 min-w-0">
                            <p className="text-sm font-medium text-foreground truncate">{file.name}</p>
                            <p className="text-xs text-muted-foreground">{formatFileSize(file.size)}</p>
                          </div>
                          <button
                            type="button"
                            onClick={() => removeAttachment(index)}
                            className="p-1 text-gray-400 hover:text-red-500 transition-colors"
                            aria-label="Remove file"
                          >
                            <X className="h-4 w-4" />
                          </button>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              <div className="flex gap-3 pt-4">
                <button
                  type="button"
                  onClick={() => setStep(1)}
                  className="flex-1 px-4 py-3 border border-gray-300 rounded-lg font-medium text-foreground hover:bg-gray-50 transition-all"
                >
                  {t('back')}
                </button>
                <button
                  type="button"
                  onClick={() => setStep(3)}
                  disabled={!isStep2Complete}
                  className="flex-1 px-4 py-3 bg-green-600 text-white rounded-lg font-medium hover:bg-green-700 transition-all disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {t('next')}
                </button>
              </div>
            </div>
          )}

          {/* Step 3: Review & Submit */}
          {step === 3 && (
            <div className="bg-white p-8 rounded-lg border border-gray-200 space-y-6">
              <h2 className="text-xl font-bold text-foreground">{t('stepReview')}</h2>

              <div className="space-y-4">
                <div className="bg-green-50 border border-green-200 rounded-lg p-4">
                  <p className="text-sm font-medium text-green-900">{t('animalInformation')}</p>
                  <div className="mt-3 space-y-2 text-sm text-green-800">
                    <p><strong>{t('animal')}:</strong> {animals.find(a => a.id.toString() === formData.animalId)?.name}</p>
                    <p><strong>{t('type')}:</strong> {animals.find(a => a.id.toString() === formData.animalId)?.type}</p>
                  </div>
                </div>

                <div className="bg-blue-50 border border-blue-200 rounded-lg p-4">
                  <p className="text-sm font-medium text-blue-900">{t('stepIssueDetails')}</p>
                  <div className="mt-3 space-y-2 text-sm text-blue-800">
                    <p><strong>{t('mainIssue')}:</strong> {formData.issue}</p>
                    <p><strong>{t('duration')}:</strong> {t(formData.duration) || formData.duration}</p>
                    <p><strong>{t('severity')}:</strong> {t(formData.severity) || formData.severity}</p>
                  </div>
                </div>

                {formData.description && (
                  <div className="bg-purple-50 border border-purple-200 rounded-lg p-4">
                    <p className="text-sm font-medium text-purple-900">{t('detailedDescription')}</p>
                    <p className="mt-2 text-sm text-purple-800 whitespace-pre-wrap">{formData.description}</p>
                  </div>
                )}

                {formData.attachments.length > 0 && (
                  <div className="bg-amber-50 border border-amber-200 rounded-lg p-4">
                    <p className="text-sm font-medium text-amber-900">
                      {t('attachedMedia') || 'Attached Media'} ({formData.attachments.length})
                    </p>
                    <ul className="mt-2 space-y-1 text-sm text-amber-800">
                      {formData.attachments.map((file, index) => (
                        <li key={`${file.name}-${index}`}>• {file.name}</li>
                      ))}
                    </ul>
                  </div>
                )}
              </div>

              <div className="bg-blue-50 border border-blue-200 rounded-lg p-4 flex gap-3">
                <AlertCircle className="h-5 w-5 text-blue-600 flex-shrink-0 mt-0.5" />
                <div>
                  <p className="font-medium text-blue-900">{t('quickResponse')}</p>
                  <p className="text-sm text-blue-800 mt-1">
                    {t('quickResponseText')}
                  </p>
                </div>
              </div>

              <div className="flex gap-3">
                <button
                  type="button"
                  onClick={() => setStep(2)}
                  className="flex-1 px-4 py-3 border border-gray-300 rounded-lg font-medium text-foreground hover:bg-gray-50 transition-all"
                >
                  {t('back')}
                </button>
                <button
                  type="submit"
                  disabled={isSubmitting}
                  className="flex-1 px-4 py-3 bg-green-600 text-white rounded-lg font-medium hover:bg-green-700 transition-all disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {isSubmitting
                    ? (formData.attachments.length > 0 ? (t('submittingCaseWithMedia') || 'Submitting case & media...') : (t('creating') || 'Creating...'))
                    : t('submitCase')}
                </button>
              </div>
            </div>
          )}
        </form>
      </div>
    </SidebarLayout>
  );
}
