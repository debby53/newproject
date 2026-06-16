import { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import SidebarLayout from '@/components/SidebarLayout';
import CallModal from '@/components/CallModal';
import { Search, Phone, Mail, MapPin, Video } from 'lucide-react';
import { useAuth } from '@/lib/AuthContext';
import { useLanguage } from '@/lib/LanguageContext';
import { userAPI, animalAPI, caseAPI, callAPI, UserDTO, CallDTO } from '@/lib/apiService';
import { isActiveCaseStatus } from '@/lib/caseUtils';
import { toast } from 'sonner';

export default function Patients() {
  const { user } = useAuth();
  const { t } = useLanguage();
  const navigate = useNavigate();
  const [searchQuery, setSearchQuery] = useState('');
  const [patients, setPatients] = useState<any[]>([]);
  const [showCallModal, setShowCallModal] = useState(false);
  const [activeCall, setActiveCall] = useState<CallDTO | null>(null);

  useEffect(() => {
    const loadPatients = async () => {
      try {
        const farmers: UserDTO[] = await userAPI.getUsersByRole('farmer');
        const enriched: any[] = [];
        for (const f of farmers) {
          try {
            const animals = await animalAPI.getAnimalsByFarmerId(f.id as number);
            const cases = await caseAPI.getCasesByFarmerId(f.id as number);
            const activeCases = cases.filter((c) => isActiveCaseStatus(c.status)).length;
            enriched.push({
              id: f.id,
              farmer: f.name,
              phone: f.phoneNumber || (f as any).phone || '',
              email: f.email,
              location: f.locationName || f.sector || f.district || '',
              animals: animals.length,
              activeCases,
            });
          } catch (inner) {
            console.error('Failed to enrich farmer', inner);
            enriched.push({
              id: f.id,
              farmer: f.name,
              email: f.email,
              phone: f.phoneNumber || (f as any).phone || '',
              animals: 0,
              activeCases: 0,
              location: f.locationName || '',
            });
          }
        }
        setPatients(enriched);
      } catch (err) {
        console.error('Failed to load farmers', err);
      }
    };
    loadPatients();
  }, [user?.id]);

  const filteredPatients = patients.filter((p) =>
    (p.farmer || '').toLowerCase().includes(searchQuery.toLowerCase()) ||
    (p.email || '').toLowerCase().includes(searchQuery.toLowerCase()) ||
    (p.location || '').toLowerCase().includes(searchQuery.toLowerCase())
  );

  const handleViewProfile = (patientId: number) => {
    navigate(`/veterinarian/messages?contact=${patientId}`);
  };

  const handleVideoCall = async (farmerId: number) => {
    if (!user?.id) {
      toast.error('Unable to start video call.');
      return;
    }
    try {
      const call = await callAPI.initiateCall(farmerId, 'video');
      setActiveCall(call);
      setShowCallModal(true);
    } catch (error) {
      toast.error(error instanceof Error ? error.message : 'Failed to start video call');
    }
  };

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-6">
        <div>
          <h1 className="text-4xl font-bold text-foreground">{t('farmers') || 'Farmers'}</h1>
          <p className="text-muted-foreground mt-1">{t('manageFarmers') || 'Manage and track farmer accounts'}</p>
        </div>

        <div className="relative">
          <Search className="absolute left-3 top-3 h-5 w-5 text-muted-foreground" />
          <input
            type="text"
            placeholder={t('searchByNameEmail') || 'Search by name, email, or location...'}
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-primary focus:border-transparent"
          />
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          {filteredPatients.length > 0 ? (
            filteredPatients.map((patient) => (
              <div key={patient.id} className="bg-white rounded-lg shadow-sm border border-gray-100 p-6 hover:shadow-md transition-all">
                <div className="flex items-start justify-between mb-4">
                  <div>
                    <h3 className="text-lg font-bold text-foreground">{patient.farmer}</h3>
                    <div className="flex items-center gap-1 text-muted-foreground text-sm mt-1">
                      <MapPin className="h-4 w-4" />
                      {patient.location || 'N/A'}
                    </div>
                  </div>
                  <span className="px-3 py-1 rounded-full bg-blue-100 text-blue-800 text-xs font-semibold">
                    {patient.animals} Animals
                  </span>
                </div>

                <div className="space-y-2 mb-4 p-3 bg-gray-50 rounded-lg">
                  <div className="flex items-center gap-2 text-sm">
                    <Phone className="h-4 w-4 text-primary" />
                    <span className="text-foreground">{patient.phone || 'N/A'}</span>
                  </div>
                  <div className="flex items-center gap-2 text-sm">
                    <Mail className="h-4 w-4 text-primary" />
                    <span className="text-foreground">{patient.email}</span>
                  </div>
                </div>

                <div className="p-3 bg-green-50 rounded-lg mb-4">
                  <p className="text-xs text-muted-foreground mb-1">Active Cases</p>
                  <p className="font-bold text-lg text-foreground">{patient.activeCases}</p>
                </div>

                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => handleViewProfile(patient.id)}
                    className="flex-1 px-4 py-2 rounded-lg bg-primary text-white hover:bg-primary/90 transition-all font-medium text-sm"
                  >
                    {t('viewProfile') || 'View Profile'}
                  </button>
                  <button
                    type="button"
                    onClick={() => void handleVideoCall(patient.id)}
                    className="flex-1 inline-flex items-center justify-center gap-2 px-4 py-2 rounded-lg border border-primary text-primary hover:bg-primary/5 transition-all font-medium text-sm"
                  >
                    <Video className="h-4 w-4" />
                    {t('videoCall') || 'Video Call'}
                  </button>
                </div>
              </div>
            ))
          ) : (
            <div className="col-span-2 text-center py-12 bg-white rounded-lg">
              <p className="text-muted-foreground">{t('noPatientsFound') || 'No patients found'}</p>
            </div>
          )}
        </div>
      </div>

      <CallModal
        isOpen={showCallModal}
        callData={activeCall}
        onClose={() => {
          setShowCallModal(false);
          setActiveCall(null);
        }}
        currentUserId={user?.id}
      />
    </SidebarLayout>
  );
}
