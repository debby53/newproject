import { useState, useEffect, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import SidebarLayout from '@/components/SidebarLayout';
import { useAuth } from '@/lib/AuthContext';
import { useLanguage } from '@/lib/LanguageContext';
import { userAPI, caseAPI, trainingAPI, notificationAPI, adminApplicationAPI } from '@/lib/apiService';
import { toast } from 'sonner';
import {
  Users,
  TrendingUp,
  AlertCircle,
  CheckCircle,
  Search,
  ArrowRight,
  Shield,
  Activity,
  Settings,
  Zap,
  BookOpen,
  Bell,
  ClipboardList,
} from 'lucide-react';

interface DashboardUser {
  id: number;
  name: string;
  email: string;
  role?: string;
  status?: string;
  active?: boolean;
  isActive?: boolean;
  createdAt?: string | number[];
}

interface DashboardCase {
  id: number;
  title?: string;
  status?: string;
  createdAt?: string | number[];
}

interface DashboardTraining {
  id: number;
  title?: string;
  status?: string;
  createdAt?: string | number[];
}

interface DashboardApplication {
  id: number;
  name: string;
  role?: string;
  sector?: string;
  district?: string;
  createdAt?: string | number[];
}

interface DashboardNotification {
  id: number;
  title: string;
  message: string;
  type?: string;
  isRead?: boolean;
  createdAt?: string | number[];
}

export default function AdminDashboard() {
  const { user } = useAuth();
  const { t } = useLanguage();
  const navigate = useNavigate();
  const [searchQuery, setSearchQuery] = useState('');
  const [filterRole, setFilterRole] = useState('all');
  const [users, setUsers] = useState<DashboardUser[]>([]);
  const [cases, setCases] = useState<DashboardCase[]>([]);
  const [trainings, setTrainings] = useState<DashboardTraining[]>([]);
  const [pendingApplications, setPendingApplications] = useState<DashboardApplication[]>([]);
  const [notifications, setNotifications] = useState<DashboardNotification[]>([]);
  const [isLoading, setIsLoading] = useState(false);

  useEffect(() => {
    if (user?.id) {
      void loadDashboardData();
    }
  }, [user?.id]);

  const parseDateValue = (value?: string | number[] | null) => {
    if (!value) return 0;
    if (Array.isArray(value)) {
      const [year, month, day, hour = 0, minute = 0, second = 0] = value;
      const time = new Date(year, month - 1, day, hour, minute, second).getTime();
      return Number.isNaN(time) ? 0 : time;
    }

    const time = new Date(value).getTime();
    return Number.isNaN(time) ? 0 : time;
  };

  const formatRelativeTime = (value?: string | number[] | null) => {
    const time = parseDateValue(value);
    if (!time) return 'Recently';

    const diff = Date.now() - time;
    if (diff < 60_000) return 'Just now';
    if (diff < 3_600_000) return `${Math.max(1, Math.floor(diff / 60_000))}m ago`;
    if (diff < 86_400_000) return `${Math.max(1, Math.floor(diff / 3_600_000))}h ago`;
    return `${Math.max(1, Math.floor(diff / 86_400_000))}d ago`;
  };

  const loadDashboardData = async () => {
    if (!user?.id) return;

    setIsLoading(true);
    try {
      const adminId = typeof user.id === 'string' ? Number(user.id) : user.id;
      const results = await Promise.allSettled([
        userAPI.getActiveUsers(),
        caseAPI.getAllCases(),
        trainingAPI.getAllTrainings(),
        adminApplicationAPI.getPendingApplications(),
        notificationAPI.getUnreadNotifications(adminId),
      ]);

      const [usersResult, casesResult, trainingsResult, applicationsResult, notificationsResult] = results;

      if (usersResult.status === 'fulfilled') {
        setUsers((usersResult.value || []) as DashboardUser[]);
      } else {
        console.error('Error loading users:', usersResult.reason);
        toast.error('Failed to load users');
        setUsers([]);
      }

      if (casesResult.status === 'fulfilled') {
        setCases((casesResult.value || []) as DashboardCase[]);
      } else {
        console.error('Error loading cases:', casesResult.reason);
        setCases([]);
      }

      if (trainingsResult.status === 'fulfilled') {
        setTrainings((trainingsResult.value || []) as DashboardTraining[]);
      } else {
        console.error('Error loading trainings:', trainingsResult.reason);
        setTrainings([]);
      }

      if (applicationsResult.status === 'fulfilled') {
        setPendingApplications((applicationsResult.value || []) as DashboardApplication[]);
      } else {
        console.error('Error loading pending applications:', applicationsResult.reason);
        setPendingApplications([]);
      }

      if (notificationsResult.status === 'fulfilled') {
        setNotifications((notificationsResult.value || []) as DashboardNotification[]);
      } else {
        console.error('Error loading notifications:', notificationsResult.reason);
        setNotifications([]);
      }
    } catch (err: any) {
      console.error('Unexpected error loading admin dashboard:', err);
      toast.error('Failed to load dashboard data');
    } finally {
      setIsLoading(false);
    }
  };

  const totalUsers = users.length;
  const activeUsers = users.filter((u) => {
    const status = (u.status || '').toUpperCase();
    return u.active === true || u.isActive === true || status === 'ACTIVE';
  }).length;
  const activeRate = totalUsers > 0 ? Math.round((activeUsers / totalUsers) * 100) : 0;
  const totalCases = cases.length;
  const openCases = cases.filter((c) => {
    const status = (c.status || '').toUpperCase();
    return !['COMPLETED', 'RESOLVED', 'CLOSED'].includes(status);
  }).length;
  const resolvedCases = totalCases - openCases;
  const totalTrainings = trainings.length;
  const publishedTrainings = trainings.filter((training) => (training.status || '').toUpperCase() === 'PUBLISHED').length;
  const unreadNotifications = notifications.length;
  const totalPendingApplications = pendingApplications.length;

  const stats = useMemo(() => [
    {
      label: t('totalUsers'),
      value: totalUsers.toString(),
      change: 'Live database snapshot',
      icon: Users,
      color: 'text-blue-500',
      bg: 'bg-blue-50',
    },
    {
      label: t('activeUsers'),
      value: activeUsers.toString(),
      change: `${activeRate}% of users active`,
      icon: Activity,
      color: 'text-green-500',
      bg: 'bg-green-50',
    },
    {
      label: 'Open Cases',
      value: openCases.toString(),
      change: `${resolvedCases} resolved`,
      icon: Shield,
      color: 'text-purple-500',
      bg: 'bg-purple-50',
    },
    {
      label: 'Published Trainings',
      value: publishedTrainings.toString(),
      change: `${totalTrainings} total trainings`,
      icon: BookOpen,
      color: 'text-amber-500',
      bg: 'bg-amber-50',
    },
  ], [activeRate, activeUsers, openCases, publishedTrainings, resolvedCases, t, totalTrainings, totalUsers]);

  const sortedUsers = useMemo(() => (
    [...users].sort((a, b) => parseDateValue(b.createdAt) - parseDateValue(a.createdAt))
  ), [users]);

  const filteredUsers = useMemo(() => {
    return sortedUsers.filter((u) => {
      const role = (u.role || 'user').toLowerCase();
      const matchesSearch =
        u.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
        u.email.toLowerCase().includes(searchQuery.toLowerCase());
      const matchesRole = filterRole === 'all' || role === filterRole;
      return matchesSearch && matchesRole;
    });
  }, [filterRole, searchQuery, sortedUsers]);

  const roleColors: Record<string, string> = {
    farmer: 'bg-green-100 text-green-800',
    veterinarian: 'bg-blue-100 text-blue-800',
    cahw: 'bg-purple-100 text-purple-800',
    admin: 'bg-red-100 text-red-800',
    user: 'bg-gray-100 text-gray-800',
  };

  const recentAlerts = useMemo(() => {
    const pendingAppAlerts = pendingApplications.slice(0, 3).map((application) => ({
      id: `application-${application.id}`,
      title: `${application.role || 'User'} application pending`,
      detail: application.name,
      timestamp: formatRelativeTime(application.createdAt),
      tone: 'warning' as const,
    }));

    const unreadNotificationAlerts = notifications.slice(0, 3).map((notification) => ({
      id: `notification-${notification.id}`,
      title: notification.title,
      detail: notification.message,
      timestamp: formatRelativeTime(notification.createdAt),
      tone: notification.type?.toUpperCase() === 'WARNING' ? 'warning' as const : 'info' as const,
    }));

    return [...pendingAppAlerts, ...unreadNotificationAlerts].slice(0, 4);
  }, [notifications, pendingApplications]);

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-8">
        {/* Header */}
        <div className="flex items-center justify-between">
          <div>
            <h1 className="text-4xl font-bold text-foreground mb-2">
              Admin {t('dashboard')} 🛠️
            </h1>
            <p className="text-muted-foreground">
              {t('adminOverview')}
            </p>
          </div>
        </div>

        {/* Stats Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
          {stats.map((stat, index) => {
            const Icon = stat.icon;
            return (
              <div
                key={index}
                className="bg-white rounded-xl p-6 shadow-sm hover:shadow-md transition-all border border-gray-100"
              >
                <div className="flex items-start justify-between mb-4">
                  <div>
                    <p className="text-sm text-muted-foreground font-medium">
                      {stat.label}
                    </p>
                    <p className="text-3xl font-bold text-foreground mt-1">
                      {stat.value}
                    </p>
                  </div>
                  <div className={`p-3 rounded-lg ${stat.bg}`}>
                    <Icon className={`h-6 w-6 ${stat.color}`} />
                  </div>
                </div>
                <p className="text-xs text-muted-foreground">{stat.change}</p>
              </div>
            );
          })}
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          {/* Users Management */}
          <div className="lg:col-span-2 bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
            <div className="p-6 border-b border-gray-100">
              <h2 className="text-lg font-bold text-foreground mb-4">
                {t('userManagement')}
              </h2>

              {/* Search & Filter */}
              <div className="space-y-4">
                <div className="relative">
                  <Search className="absolute left-3 top-3 h-5 w-5 text-muted-foreground" />
                  <input
                    type="text"
                    placeholder={t('searchUsersPlaceholder')}
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    className="w-full pl-10 pr-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-primary focus:border-transparent"
                  />
                </div>

                <div className="flex gap-2 flex-wrap">
                  {['all', 'farmer', 'veterinarian', 'cahw'].map((role) => (
                    <button
                      key={role}
                      onClick={() => setFilterRole(role)}
                      className={`px-4 py-2 rounded-lg font-medium text-sm transition-all ${filterRole === role
                        ? 'bg-primary text-white'
                        : 'bg-gray-100 text-foreground hover:bg-gray-200'
                        }`}
                    >
                      {role.charAt(0).toUpperCase() + role.slice(1)}
                    </button>
                  ))}
                </div>
              </div>
            </div>

            {/* Users Table */}
            <div className="overflow-x-auto">
              <table className="w-full">
                <thead className="bg-gray-50 border-b border-gray-100">
                  <tr>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('name')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('email')}
                    </th>
                    <th className="px-6 py-3 text-left text-xs font-semibold text-muted-foreground uppercase">
                      {t('role')}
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
                  {isLoading ? (
                    <tr><td colSpan={5} className="px-6 py-4 text-center text-muted-foreground">{t('loading')}</td></tr>
                  ) : filteredUsers.length === 0 ? (
                    <tr><td colSpan={5} className="px-6 py-4 text-center text-muted-foreground">{t('noUsersFound')}</td></tr>
                  ) : (
                    filteredUsers.map((u) => {
                      const normalizedRole = (u.role || 'user').toLowerCase();
                      const isActive =
                        u.active === true ||
                        u.isActive === true ||
                        (u.status || '').toUpperCase() === 'ACTIVE';

                      return (
                        <tr key={u.id} className="hover:bg-gray-50 transition-colors">
                          <td className="px-6 py-4 font-semibold text-foreground text-sm">
                            {u.name}
                          </td>
                          <td className="px-6 py-4 text-sm text-foreground">
                            {u.email}
                          </td>
                          <td className="px-6 py-4 text-sm">
                            <span
                              className={`inline-block px-3 py-1 rounded-full text-xs font-semibold capitalize ${roleColors[normalizedRole] || roleColors.user
                                }`}
                            >
                              {normalizedRole}
                            </span>
                          </td>
                          <td className="px-6 py-4 text-sm">
                            {isActive ? (
                              <span className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-green-100 text-green-800 font-semibold text-xs">
                                <CheckCircle className="h-3 w-3" />
                                {t('active')}
                              </span>
                            ) : (
                              <span className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-gray-100 text-gray-800 font-semibold text-xs">
                                <AlertCircle className="h-3 w-3" />
                                {t('inactive')}
                              </span>
                            )}
                          </td>
                          <td className="px-6 py-4 text-sm">
                            <button
                              onClick={() => {
                                toast.info(`Managing user: ${u.name}`);
                                navigate(`/admin/users?id=${u.id}`);
                              }}
                              className="text-primary font-semibold hover:underline flex items-center gap-1"
                            >
                              Manage
                              <ArrowRight className="h-4 w-4" />
                            </button>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>

          {/* Right Sidebar */}
          <div className="space-y-4">
            {/* Quick Actions */}
            <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100">
              <h3 className="font-semibold text-foreground mb-4 flex items-center gap-2">
                <Zap className="h-5 w-5 text-blue-500" />
                {t('quickActions')}
              </h3>
              <div className="space-y-3">
                <button
                  onClick={() => navigate('/market')}
                  className="w-full bg-yellow-500/10 hover:bg-yellow-500/20 text-yellow-700 rounded-lg px-4 py-3 font-medium transition-all flex items-center justify-center gap-2 shadow-sm border border-yellow-200"
                >
                  <TrendingUp className="h-4 w-4" />
                  {t('manageMarket')}
                </button>
                <button
                  onClick={() => navigate('/admin/trainings')}
                  className="w-full bg-purple-500/10 hover:bg-purple-500/20 text-purple-700 rounded-lg px-4 py-3 font-medium transition-all flex items-center justify-center gap-2 shadow-sm border border-purple-200"
                >
                  <BookOpen className="h-4 w-4" />
                  {t('manageTrainings')}
                </button>
                <button
                  onClick={() => navigate('/admin/applications')}
                  className="w-full bg-blue-500/10 hover:bg-blue-500/20 text-blue-700 rounded-lg px-4 py-3 font-medium transition-all flex items-center justify-center gap-2 shadow-sm border border-blue-200"
                >
                  <ClipboardList className="h-4 w-4" />
                  {t('reviewApplications')}
                </button>
                <button
                  onClick={() => navigate('/admin/settings')}
                  className="w-full bg-gray-100 hover:bg-gray-200 text-gray-700 rounded-lg px-4 py-3 font-medium transition-all flex items-center justify-center gap-2 shadow-sm border border-gray-200"
                >
                  <Settings className="h-4 w-4" />
                  {t('systemConfig')}
                </button>
              </div>
            </div>
            <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100">
              <h3 className="font-semibold text-foreground mb-4 flex items-center gap-2">
                <TrendingUp className="h-5 w-5 text-primary" />
                Live Summary
              </h3>
              <div className="space-y-4">
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm text-muted-foreground">Pending applications</p>
                    <p className="text-lg font-bold text-foreground mt-1">{totalPendingApplications}</p>
                  </div>
                  <span className="text-sm font-semibold text-amber-600">
                    Awaiting review
                  </span>
                </div>
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm text-muted-foreground">Unread notifications</p>
                    <p className="text-lg font-bold text-foreground mt-1">{unreadNotifications}</p>
                  </div>
                  <span className="text-sm font-semibold text-blue-600">
                    From DB
                  </span>
                </div>
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm text-muted-foreground">Open cases</p>
                    <p className="text-lg font-bold text-foreground mt-1">{openCases}</p>
                  </div>
                  <span className="text-sm font-semibold text-purple-600">
                    {resolvedCases} resolved
                  </span>
                </div>
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm text-muted-foreground">Published trainings</p>
                    <p className="text-lg font-bold text-foreground mt-1">{publishedTrainings}</p>
                  </div>
                  <span className="text-sm font-semibold text-green-600">
                    {totalTrainings} total
                  </span>
                </div>
              </div>
            </div>

            <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100">
              <h3 className="font-semibold text-foreground mb-4 flex items-center gap-2">
                <Bell className="h-5 w-5 text-red-500" />
                Recent Notifications
              </h3>
              <div className="space-y-3">
                {recentAlerts.length > 0 ? (
                  recentAlerts.map((alert) => (
                    <div
                      key={alert.id}
                      className={`p-3 rounded-lg border ${
                        alert.tone === 'warning'
                          ? 'bg-amber-50 border-amber-200'
                          : 'bg-sky-50 border-sky-200'
                      }`}
                    >
                      <p className="text-sm font-medium text-foreground">
                        {alert.title}
                      </p>
                      <p className="text-xs text-muted-foreground mt-1">
                        {alert.detail}
                      </p>
                      <p className="text-xs font-semibold mt-2 text-muted-foreground">
                        {alert.timestamp}
                      </p>
                    </div>
                  ))
                ) : (
                  <div className="rounded-lg border border-dashed border-gray-200 bg-gray-50 p-4 text-sm text-muted-foreground">
                    No unread notifications or pending applications found.
                  </div>
                )}
              </div>
            </div>

            <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100">
              <h3 className="font-semibold text-foreground mb-4 flex items-center gap-2">
                <ClipboardList className="h-5 w-5 text-emerald-500" />
                User Mix
              </h3>
              <div className="space-y-3">
                {[
                  { label: 'Farmers', value: users.filter((u) => (u.role || '').toUpperCase() === 'FARMER').length },
                  { label: 'Veterinarians', value: users.filter((u) => (u.role || '').toUpperCase() === 'VETERINARIAN').length },
                  { label: 'CAHWs', value: users.filter((u) => (u.role || '').toUpperCase() === 'CAHW').length },
                  { label: 'Admins', value: users.filter((u) => (u.role || '').toUpperCase() === 'ADMIN').length },
                ].map((item) => (
                  <div key={item.label} className="flex items-center justify-between">
                    <span className="text-sm text-muted-foreground">{item.label}</span>
                    <span className="text-sm font-semibold text-foreground">{item.value}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      </div>
    </SidebarLayout>
  );
}
