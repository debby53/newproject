import { useEffect, useMemo, useState } from 'react';
import SidebarLayout from '@/components/SidebarLayout';
import { TrendingUp, Award, Calendar, CheckCircle2 } from 'lucide-react';
import { useAuth } from '@/lib/AuthContext';
import { certificationAPI, userTrainingAPI } from '@/lib/apiService';
import { toast } from 'sonner';

export default function Progress() {
  const { user } = useAuth();
  const [userTrainings, setUserTrainings] = useState<any[]>([]);
  const [certifications, setCertifications] = useState<any[]>([]);
  const [isLoading, setIsLoading] = useState(false);

  useEffect(() => {
    if (user?.id) {
      loadUserProgress();
    }
  }, [user?.id]);

  const loadUserProgress = async () => {
    if (!user?.id) return;

    setIsLoading(true);
    try {
      const [trainings, certs] = await Promise.all([
        userTrainingAPI.getUserTrainings(user.id),
        certificationAPI.getCertificationsByUserId(user.id),
      ]);

      setUserTrainings(trainings || []);
      setCertifications(certs || []);
    } catch (err) {
      console.error('Failed to load user progress:', err);
      toast.error('Failed to load progress data');
    } finally {
      setIsLoading(false);
    }
  };

  const formatDate = (value?: string) => {
    if (!value) return 'N/A';
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? 'N/A' : date.toLocaleDateString();
  };

  const completedTrainings = useMemo(
    () => userTrainings.filter((t: any) => (t.status || '').toUpperCase() === 'COMPLETED').length,
    [userTrainings],
  );

  const inProgressTrainings = useMemo(
    () => userTrainings.filter((t: any) => (t.status || '').toUpperCase() === 'IN_PROGRESS').length,
    [userTrainings],
  );

  const activeCertifications = useMemo(
    () => certifications.filter((cert: any) => cert.isActive !== false).length,
    [certifications],
  );

  const totalHours = useMemo(() => {
    return userTrainings.reduce((acc: number, training: any) => {
      const rawDuration = training.trainingDuration || '';
      const match = rawDuration.toString().match(/(\d+)/);
      return acc + (match ? Number(match[1]) : 0);
    }, 0);
  }, [userTrainings]);

  const averageProgress = useMemo(() => {
    if (!userTrainings.length) return 0;
    const total = userTrainings.reduce((acc: number, training: any) => acc + (Number(training.progressPercentage) || 0), 0);
    return Math.round(total / userTrainings.length);
  }, [userTrainings]);

  const completedLessons = useMemo(
    () => userTrainings.reduce((acc: number, training: any) => acc + (Number(training.completedLessons) || 0), 0),
    [userTrainings],
  );

  const totalLessons = useMemo(
    () => userTrainings.reduce((acc: number, training: any) => acc + (Number(training.totalLessons || training.trainingLessons) || 0), 0),
    [userTrainings],
  );

  const skills = useMemo(() => {
    const byCategory = new Map<string, { count: number; totalProgress: number }>();

    userTrainings.forEach((training: any) => {
      const category = (training.trainingCategory || 'General').trim() || 'General';
      const entry = byCategory.get(category) || { count: 0, totalProgress: 0 };
      entry.count += 1;
      entry.totalProgress += Number(training.progressPercentage) || 0;
      byCategory.set(category, entry);
    });

    return Array.from(byCategory.entries())
      .map(([name, value]) => ({
        name,
        level: value.count > 0 ? Math.round(value.totalProgress / value.count) : 0,
        trainings: value.count,
      }))
      .sort((a, b) => b.level - a.level)
      .slice(0, 6);
  }, [userTrainings]);

  const milestones = useMemo(() => {
    return [...userTrainings]
      .sort((a, b) => (Number(b.progressPercentage) || 0) - (Number(a.progressPercentage) || 0))
      .map((training: any, index: number) => ({
        id: training.id,
        title: training.trainingTitle || `Training #${training.trainingId ?? training.id}`,
        date: training.completedAt || training.enrolledAt,
        description: [training.trainingCategory, training.trainingDuration].filter(Boolean).join(' - '),
        achieved: (training.status || '').toUpperCase() === 'COMPLETED',
        progress: Number(training.progressPercentage) || 0,
        rank: index + 1,
      }));
  }, [userTrainings]);

  const summaryCards = [
    { label: 'Training Hours', value: String(totalHours), change: `${completedTrainings} completed`, icon: '📚' },
    { label: 'Completed Trainings', value: String(completedTrainings), change: `${inProgressTrainings} in progress`, icon: '✅' },
    { label: 'Certifications', value: String(activeCertifications), change: `${certifications.length} total records`, icon: '🏆' },
    { label: 'Average Progress', value: `${averageProgress}%`, change: 'From backend enrollments', icon: '⭐' },
  ];

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-6">
        <div>
          <h1 className="text-4xl font-bold text-foreground">My Progress</h1>
          <p className="text-muted-foreground mt-1">Track your training, certifications, and learning momentum</p>
        </div>

        {isLoading && (
          <div className="text-center py-8">
            <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-primary mx-auto"></div>
            <p className="text-muted-foreground mt-2">Loading progress from the backend...</p>
          </div>
        )}

        {!isLoading && (
          <>
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
              {summaryCards.map((stat) => (
                <div key={stat.label} className="bg-white rounded-lg shadow-sm border border-gray-100 p-6">
                  <div className="flex items-center justify-between mb-2">
                    <span className="text-3xl">{stat.icon}</span>
                    <p className="text-sm text-muted-foreground font-medium">{stat.label}</p>
                  </div>
                  <p className="text-3xl font-bold text-foreground">{stat.value}</p>
                  <p className="text-xs text-green-600 mt-2">{stat.change}</p>
                </div>
              ))}
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
              <div className="lg:col-span-2 bg-white rounded-lg shadow-sm border border-gray-100 p-6">
                <h2 className="text-lg font-bold text-foreground mb-6 flex items-center gap-2">
                  <Award className="h-5 w-5 text-primary" />
                  Milestones
                </h2>

                {milestones.length === 0 ? (
                  <div className="rounded-lg border border-dashed border-gray-200 p-8 text-center text-muted-foreground">
                    No training enrollments yet.
                  </div>
                ) : (
                  <div className="space-y-4">
                    {milestones.map((milestone) => (
                      <div
                        key={milestone.id}
                        className={`p-4 rounded-lg border ${milestone.achieved ? 'bg-green-50 border-green-200' : 'bg-gray-50 border-gray-200'}`}
                      >
                        <div className="flex items-start gap-4">
                          <div
                            className={`flex-shrink-0 h-8 w-8 rounded-full flex items-center justify-center ${milestone.achieved ? 'bg-green-500 text-white' : 'bg-gray-300 text-gray-600'}`}
                          >
                            {milestone.achieved ? <CheckCircle2 className="h-4 w-4" /> : milestone.rank}
                          </div>
                          <div className="flex-1">
                            <h3 className="font-semibold text-foreground">{milestone.title}</h3>
                            <p className="text-sm text-muted-foreground mt-1">{milestone.description || 'Training progress from the backend'}</p>
                            <div className="flex items-center gap-2 mt-2">
                              <Calendar className="h-4 w-4 text-muted-foreground" />
                              <span className="text-xs text-muted-foreground">{formatDate(milestone.date)}</span>
                            </div>

                            {!milestone.achieved && milestone.progress > 0 && (
                              <div className="mt-3">
                                <div className="flex items-center justify-between mb-1">
                                  <span className="text-xs font-medium text-foreground">Progress</span>
                                  <span className="text-xs font-bold text-primary">{milestone.progress}%</span>
                                </div>
                                <div className="w-full bg-gray-200 rounded-full h-2">
                                  <div
                                    className="bg-primary h-2 rounded-full transition-all"
                                    style={{ width: `${milestone.progress}%` }}
                                  />
                                </div>
                              </div>
                            )}
                          </div>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>

              <div className="bg-white rounded-lg shadow-sm border border-gray-100 p-6">
                <h2 className="text-lg font-bold text-foreground mb-6 flex items-center gap-2">
                  <TrendingUp className="h-5 w-5 text-primary" />
                  Skill Areas
                </h2>

                {skills.length === 0 ? (
                  <div className="rounded-lg border border-dashed border-gray-200 p-8 text-center text-muted-foreground">
                    Skill breakdown will appear once you have training data.
                  </div>
                ) : (
                  <div className="space-y-5">
                    {skills.map((skill) => (
                      <div key={skill.name}>
                        <div className="flex items-center justify-between mb-2">
                          <p className="font-medium text-foreground text-sm">{skill.name}</p>
                          <span className="text-xs font-bold text-primary">{skill.level}%</span>
                        </div>
                        <div className="w-full bg-gray-200 rounded-full h-2">
                          <div
                            className="bg-gradient-to-r from-primary to-primary/80 h-2 rounded-full transition-all"
                            style={{ width: `${skill.level}%` }}
                          />
                        </div>
                        <p className="text-xs text-muted-foreground mt-1">{skill.trainings} backend training record(s)</p>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>

            <div className="bg-gradient-to-br from-emerald-600 to-teal-700 rounded-lg shadow-lg p-8 text-white">
              <div className="grid grid-cols-1 md:grid-cols-3 gap-6 text-center">
                <div>
                  <p className="text-4xl font-bold">{averageProgress}%</p>
                  <p className="text-white/80 mt-2">Average Progress</p>
                </div>
                <div>
                  <p className="text-4xl font-bold">{completedLessons}/{Math.max(totalLessons, completedLessons)}</p>
                  <p className="text-white/80 mt-2">Lessons Completed</p>
                </div>
                <div>
                  <p className="text-4xl font-bold">{certifications.length}</p>
                  <p className="text-white/80 mt-2">Certification Records</p>
                </div>
              </div>
            </div>
          </>
        )}
      </div>
    </SidebarLayout>
  );
}
