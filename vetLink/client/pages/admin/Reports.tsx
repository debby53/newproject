import { useState, useEffect, useMemo } from 'react';
import SidebarLayout from '@/components/SidebarLayout';
import {
  Download,
  FileText,
  Calendar,
  Loader2,
  TrendingUp,
  Users,
  Activity,
  BarChart3,
  PieChart,
  FileSpreadsheet,
  FileDown,
  RefreshCw,
  CheckCircle,
  XCircle,
  AlertTriangle
} from 'lucide-react';
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Textarea } from "@/components/ui/textarea";
import { useLanguage } from '@/lib/LanguageContext';
import { userAPI, caseAPI } from '@/lib/apiService';
import { toast } from 'sonner';
import {
  AreaChart,
  Area,
  BarChart,
  Bar,
  PieChart as RechartsPie,
  Pie,
  Cell,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend,
  ResponsiveContainer
} from 'recharts';
import jsPDF from 'jspdf';
import autoTable from 'jspdf-autotable';
import { parseDate } from '@/lib/dateUtils';

type TimeRange = 'day' | 'week' | 'month' | 'year' | 'all';
type ExportFormat = 'csv' | 'pdf' | 'excel';
type UserRoleFilter = 'all' | 'FARMER' | 'VETERINARIAN' | 'CAHW' | 'ADMIN';

const RESOLVED_CASE_STATUSES = new Set(['COMPLETED', 'RESOLVED', 'CLOSED']);

const isResolvedCase = (status?: string) =>
  RESOLVED_CASE_STATUSES.has((status || '').toUpperCase());

const monthKeyFromDate = (date: Date) =>
  `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;

const monthLabelFromKey = (key: string, locale: string) => {
  const [year, month] = key.split('-').map(Number);
  return new Date(year, month - 1, 1).toLocaleString(locale, { month: 'short', year: '2-digit' });
};

const getCaseCreatedAt = (caseItem: any): Date => parseDate(caseItem?.createdAt);

export default function Reports() {
  const { t, language } = useLanguage();
  const [isGenerating, setIsGenerating] = useState<string | null>(null);
  const [timeRange, setTimeRange] = useState<TimeRange>('all');
  const [isLoading, setIsLoading] = useState(false);
  const [activeTab, setActiveTab] = useState<'users' | 'cases' | 'analytics'>('users');
  const [caseStatusFilter, setCaseStatusFilter] = useState<string>('all');
  const [userRoleFilter, setUserRoleFilter] = useState<UserRoleFilter>('all');

  // Case Resolution State
  const [selectedCase, setSelectedCase] = useState<any>(null);
  const [isResolveDialogOpen, setIsResolveDialogOpen] = useState(false);
  const [resolutionNotes, setResolutionNotes] = useState('');
  const [isResolving, setIsResolving] = useState(false);

  // Data States
  const [users, setUsers] = useState<any[]>([]);
  const [cases, setCases] = useState<any[]>([]);
  const [backendCaseTrends, setBackendCaseTrends] = useState<any[]>([]);
  const [backendCaseTypes, setBackendCaseTypes] = useState<any[]>([]);

  // Primary Color HSL(160, 84%, 39%) -> Hex approx #10B981
  const PRIMARY_COLOR = '#10B981';
  const PRIMARY_LIGHT = '#34D399';
  const PRIMARY_DARK = '#059669';

  const COLORS = [
    PRIMARY_COLOR,   // Main
    PRIMARY_LIGHT,   // Light
    PRIMARY_DARK,    // Dark
    '#6EE7B7'        // Lighter
  ];

  const getReportTitle = (reportType: string, roleFilter: UserRoleFilter = userRoleFilter) => {
    switch (reportType) {
      case 'users':
        return getUsersReportTitle(roleFilter);
      case 'cases':
        return t('casesReportTitle');
      default:
        return t('analyticsReportTitle');
    }
  };

  const getUsersReportTitle = (roleFilter: UserRoleFilter) => {
    switch (roleFilter) {
      case 'FARMER':
        return t('farmerReportsTitle');
      case 'VETERINARIAN':
        return t('veterinarianReportsTitle');
      case 'CAHW':
        return t('cahwReportsTitle');
      case 'ADMIN':
        return t('adminReportsTitle');
      default:
        return t('usersReportTitle');
    }
  };

  const getUsersReportFilePrefix = (roleFilter: UserRoleFilter) => {
    switch (roleFilter) {
      case 'FARMER':
        return 'farmer_reports';
      case 'VETERINARIAN':
        return 'veterinarian_reports';
      case 'CAHW':
        return 'cahw_reports';
      case 'ADMIN':
        return 'admin_reports';
      default:
        return 'user_reports';
    }
  };

  const dateLocale = language === 'fr' ? 'fr-FR' : language === 'kinyarwanda' ? 'rw-RW' : 'en-US';

  const getRoleLabel = (role?: string) => {
    if (!role) return t('unknown');
    const normalized = role.toLowerCase();
    if (normalized === 'farmer') return t('farmers');
    if (normalized === 'veterinarian') return t('veterinarians');
    if (normalized === 'cahw') return t('cahws');
    if (normalized === 'admin') return t('adminRole');
    return role;
  };

  const getStatusLabel = (status?: string) => {
    if (!status) return t('na');
    const normalized = status.toUpperCase();
    const statusMap: Record<string, string> = {
      OPEN: t('open'),
      RECEIVED: t('received'),
      PENDING: t('pending'),
      IN_PROGRESS: t('inProgress'),
      COMPLETED: t('completed'),
      RESOLVED: t('resolved'),
      CLOSED: t('closed'),
      ACTIVE: t('active'),
      INACTIVE: t('inactive'),
      SUSPENDED: t('suspended'),
      TRAINING_REQUIRED: t('trainingRequired'),
      PENDING_VERIFICATION: t('pendingVerification'),
    };
    return statusMap[normalized] || status.replace(/_/g, ' ');
  };

  useEffect(() => {
    loadDashboardData();
  }, []);

  const loadDashboardData = async () => {
    setIsLoading(true);

    try {
      // Use allSettled to allow partial data loading
      const results = await Promise.allSettled([
        userAPI.getActiveUsers(),
        caseAPI.getAllCases(),
        caseAPI.getCaseTrends(),
        caseAPI.getCaseTypeDistribution()
      ]);

      const [usersResult, casesResult, trendsResult, typesResult] = results;

      if (usersResult.status === 'fulfilled') {
        setUsers(usersResult.value || []);
      } else {
        toast.error(t('failedLoadUserData'));
      }

      if (casesResult.status === 'fulfilled') {
        setCases(casesResult.value || []);
      } else {
        toast.error(t('failedLoadCaseData'));
      }

      if (trendsResult.status === 'fulfilled') {
        setBackendCaseTrends(trendsResult.value || []);
      } else {
        console.error('Failed to load trends:', trendsResult.reason);
        // Don't toast error for trends as it might be new endpoint
      }

      if (typesResult.status === 'fulfilled') {
        setBackendCaseTypes(typesResult.value || []);
      } else {
        console.error('Failed to load types:', typesResult.reason);
      }

    } catch (err) {
      console.error('Unexpected error loading dashboard data:', err);
    } finally {
      setIsLoading(false);
    }
  };

  // Filtered Data for CHARTS Only (Trends/Growth)
  const filteredData = useMemo(() => {
    const now = new Date();
    const filterDate = new Date();

    switch (timeRange) {
      case 'day':
        filterDate.setDate(now.getDate() - 1);
        break;
      case 'week':
        filterDate.setDate(now.getDate() - 7);
        break;
      case 'month':
        filterDate.setMonth(now.getMonth() - 1);
        break;
      case 'year':
        filterDate.setFullYear(now.getFullYear() - 1);
        break;
      case 'all':
        filterDate.setFullYear(2000);
        break;
    }

    const filteredUsers = users.filter(u => parseDate(u.createdAt || u.joinDate || u.registrationDate) >= filterDate);
    const filteredCases = cases.filter(c => parseDate(c.createdAt) >= filterDate);

    return { users: filteredUsers, cases: filteredCases };
  }, [users, cases, timeRange]);

  const displayedUsers = useMemo(() => {
    if (userRoleFilter === 'all') return filteredData.users;
    return filteredData.users.filter((u: any) => u.role === userRoleFilter);
  }, [filteredData.users, userRoleFilter]);

  const userRoleFilterOptions: { value: UserRoleFilter; label: string }[] = [
    { value: 'all', label: t('allRoles') },
    { value: 'FARMER', label: t('farmers') },
    { value: 'VETERINARIAN', label: t('veterinarians') },
    { value: 'CAHW', label: t('cahws') },
    { value: 'ADMIN', label: t('adminRole') },
  ];

  // Stats aligned with the selected time range and the same case list used by charts
  const stats = useMemo(() => {
    const caseList = filteredData.cases;
    const userList = filteredData.users;
    const farmers = userList.filter((u: any) => u.role === 'FARMER').length;
    const vets = userList.filter((u: any) => u.role === 'VETERINARIAN').length;
    const cahws = userList.filter((u: any) => u.role === 'CAHW').length;
    const resolvedCases = caseList.filter((c: any) => isResolvedCase(c.status)).length;
    const activeCases = caseList.length - resolvedCases;

    return {
      totalUsers: userList.length,
      totalCases: caseList.length,
      activeCases,
      resolvedCases,
      farmers,
      veterinarians: vets,
      cahws
    };
  }, [filteredData]);

  const usersById = useMemo(() => new Map(users.map((user: any) => [user.id, user])), [users]);

  // Chart Data: Case Trends — built from the same filtered cases as the stats cards
  const caseTrendData = useMemo(() => {
    const rawMap = new Map<string, { cases: number; resolved: number }>();

    filteredData.cases.forEach((c) => {
      const d = parseDate(c.createdAt);
      if (isNaN(d.getTime())) return;

      const key = monthKeyFromDate(d);
      if (!rawMap.has(key)) rawMap.set(key, { cases: 0, resolved: 0 });

      const entry = rawMap.get(key)!;
      entry.cases += 1;
      if (isResolvedCase(c.status)) {
        entry.resolved += 1;
      }
    });

    return Array.from(rawMap.entries())
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([key, data]) => ({
        name: monthLabelFromKey(key, dateLocale),
        cases: data.cases,
        resolved: data.resolved,
      }));
  }, [filteredData.cases, dateLocale]);

  // Chart Data: User Growth
  const userGrowthData = useMemo(() => {
    const monthlyData = new Map<string, { farmers: number, vets: number, cahws: number }>();

    for (let i = 3; i >= 0; i--) {
      const d = new Date();
      d.setMonth(d.getMonth() - i);
      const key = d.toLocaleString(dateLocale, { month: 'short' });
      monthlyData.set(key, { farmers: 0, vets: 0, cahws: 0 });
    }

    filteredData.users.forEach(u => {
      const d = parseDate(u.createdAt || u.joinDate || u.registrationDate);
      if (isNaN(d.getTime())) return;
      const key = d.toLocaleString(dateLocale, { month: 'short' });
      if (monthlyData.has(key)) {
        const bucket = monthlyData.get(key)!;
        if (u.role === 'FARMER') bucket.farmers++;
        else if (u.role === 'VETERINARIAN') bucket.vets++;
        else if (u.role === 'CAHW') bucket.cahws++;
      }
    });

    return Array.from(monthlyData.entries()).map(([name, val]) => ({ name, ...val }));
  }, [filteredData.users, dateLocale]);


  // Chart Data: Case Types — same filtered cases as stats and trend chart
  const caseTypeData = useMemo(() => {
    const typeCounts: Record<string, number> = {};
    filteredData.cases.forEach((c) => {
      const type = c.caseType || t('other');
      typeCounts[type] = (typeCounts[type] || 0) + 1;
    });

    return Object.entries(typeCounts)
      .map(([name, value]) => ({ name, value }))
      .filter((item) => item.value > 0)
      .sort((a, b) => b.value - a.value);
  }, [filteredData.cases, t]);

  // Custom Pie Label
  const RADIAN = Math.PI / 180;
  const renderCustomizedLabel = ({ cx, cy, midAngle, innerRadius, outerRadius, percent }: any) => {
    if (percent >= 0.95) {
      return (
        <text x={cx} y={cy} fill="#064e3b" textAnchor="middle" dominantBaseline="central" fontSize={14} fontWeight={700}>
          {`${(percent * 100).toFixed(0)}%`}
        </text>
      );
    }

    const radius = innerRadius + (outerRadius - innerRadius) * 0.5;
    const x = cx + radius * Math.cos(-midAngle * RADIAN);
    const y = cy + radius * Math.sin(-midAngle * RADIAN);
    return percent > 0.05 ? (
      <text x={x} y={y} fill="#022c22" textAnchor="middle" dominantBaseline="central" fontSize={11} fontWeight={700}>
        {`${(percent * 100).toFixed(0)}%`}
      </text>
    ) : null;
  };

  const renderUserDistributionLabel = ({ cx, cy, midAngle, outerRadius, name, value }: any) => {
    const radius = outerRadius + 22;
    const rawX = cx + radius * Math.cos(-midAngle * RADIAN);
    const y = cy + radius * Math.sin(-midAngle * RADIAN);
    const isRightSide = rawX >= cx;
    const x = isRightSide ? Math.min(rawX, cx + outerRadius + 28) : Math.max(rawX, cx - outerRadius - 28);

    return (
      <text
        x={x}
        y={y}
        fill="#065f46"
        textAnchor={isRightSide ? 'start' : 'end'}
        dominantBaseline="central"
        fontSize={11}
        fontWeight={600}
      >
        {`${name}: ${value}`}
      </text>
    );
  };

  // Custom Tooltip
  const CustomTooltip = ({ active, payload, label }: any) => {
    if (active && payload && payload.length) {
      return (
        <div className="bg-white p-3 border border-gray-100 shadow-lg rounded-lg">
          <p className="font-medium text-gray-900 mb-2">{label}</p>
          {payload.map((entry: any, index: number) => (
            <div key={index} className="flex items-center gap-2 text-sm">
              <div className={`w-2 h-2 rounded-full`} style={{ backgroundColor: entry.color }} />
              <span className="text-gray-600 capitalize">{entry.name}:</span>
              <span className="font-semibold text-gray-900">{entry.value}</span>
            </div>
          ))}
        </div>
      );
    }
    return null;
  };

  // Chart Data: User Distribution (Total)
  const userDistributionData = useMemo(() => [
    { name: t('farmers'), value: stats.farmers },
    { name: t('veterinarians'), value: stats.veterinarians },
    { name: t('cahws'), value: stats.cahws },
  ], [stats, t]);

  const getUserById = (id: any) => usersById.get(Number(id));

  const getFarmerName = (caseItem: any) => caseItem.farmerName || getUserById(caseItem.farmerId)?.name || t('unknownFarmer');
  const getFarmerPhone = (caseItem: any) => caseItem.farmerPhone || getUserById(caseItem.farmerId)?.phone || t('na');

  const getCAHWName = (caseItem: any) => caseItem.cahwName || getUserById(caseItem.cahwId)?.name || t('na');

  const getVeterinarianName = (caseItem: any) => caseItem.veterinarianName || getUserById(caseItem.veterinarianId)?.name || t('na');

  const getVeterinarianDisplay = (caseItem: any) => {
    if (Array.isArray(caseItem.escalatedVeterinarianNames) && caseItem.escalatedVeterinarianNames.length > 0) {
      return caseItem.escalatedVeterinarianNames.join(', ');
    }
    return getVeterinarianName(caseItem);
  };

  const formatDate = (dateString: any) => {
    if (!dateString) return t('na');
    try {
      // Handle Spring Boot default array format [year, month, day, hour, minute, second]
      if (Array.isArray(dateString) && dateString.length >= 3) {
        const [year, month, day] = dateString;
        // Month is 1-based in Java array, 0-based in JS
        const date = new Date(year, month - 1, day);
        return date.toLocaleDateString(dateLocale, {
          year: 'numeric',
          month: 'short',
          day: 'numeric'
        });
      }

      const date = new Date(dateString);
      if (isNaN(date.getTime())) return t('invalidDate');
      return date.toLocaleDateString(dateLocale, {
        year: 'numeric',
        month: 'short',
        day: 'numeric'
      });
    } catch (e) {
      return t('invalidDate');
    }
  };

  const generateReport = async (reportType: string, format: ExportFormat) => {
    setIsGenerating(reportType);
    try {
      let data: any[] = [];
      let headers: string[] = [];
      let fileName = '';
      let reportTitle = '';

      switch (reportType) {
        case 'users':
          data = displayedUsers;
          headers = ['ID', t('name'), t('email'), t('phoneNumber'), t('role'), t('status'), t('location'), t('sector'), t('district'), t('joined')];
          fileName = `${getUsersReportFilePrefix(userRoleFilter)}_${new Date().toISOString().split('T')[0]}`;
          reportTitle = getUsersReportTitle(userRoleFilter);
          break;
        case 'cases':
          data = filteredData.cases.filter(c => caseStatusFilter === 'all' || c.status === caseStatusFilter);
          headers = [t('caseTitle'), t('animalType'), t('farmerName'), t('phoneNumber'), 'CAHW', t('veterinarian'), t('status'), t('escalated'), t('createdAtLabel')];
          fileName = `cases_report_${new Date().toISOString().split('T')[0]}`;
          reportTitle = getReportTitle('cases');
          break;
        case 'analytics':
          data = [stats];
          headers = [t('totalUsersLabel'), t('totalCasesLabel'), t('activeCasesLabel'), t('resolvedCasesLabel'), t('farmers'), t('veterinarians'), t('cahws')];
          fileName = `analytics_report_${new Date().toISOString().split('T')[0]}`;
          reportTitle = getReportTitle('analytics');
          break;
      }

      if (format === 'csv') {
        exportToCSV(data, headers, fileName, reportType, reportTitle);
      } else if (format === 'excel') {
        exportToExcel(data, headers, fileName, reportType, reportTitle);
      } else if (format === 'pdf') {
        await exportToPDF(data, headers, fileName, reportType, reportTitle);
      }

      toast.success(`${reportTitle} ${t('generatedSuccessfully')}`);
    } catch (err) {
      console.error(err);
      toast.error(t('failedGenerateReport'));
    } finally {
      setIsGenerating(null);
    }
  };


  const handleResolveClick = (c: any) => {
    setSelectedCase(c);
    setResolutionNotes('');
    setIsResolveDialogOpen(true);
  };

  const confirmResolve = async () => {
    if (!selectedCase) return;

    setIsResolving(true);
    try {
      // Assuming 'COMPLETED' is the status for resolved cases
      await caseAPI.markCaseAsCompleted(selectedCase.id, {
        status: 'COMPLETED',
        description: resolutionNotes ? `${selectedCase.description}\n\n[${t('resolutionNotes')}]: ${resolutionNotes}` : undefined
      });

      toast.success(`${t('caseLabel')} #${selectedCase.id} ${t('resolvedSuccessfully')}`);

      // Update local state without full reload
      setCases(prev => prev.map(c =>
        c.id === selectedCase.id ? { ...c, status: 'COMPLETED' } : c
      ));

      setIsResolveDialogOpen(false);
    } catch (err) {
      console.error('Failed to resolve case:', err);
      toast.error(t('failedResolveCase'));
    } finally {
      setIsResolving(false);
    }
  };

  const exportToCSV = (data: any[], headers: string[], fileName: string, reportType: string, reportTitle: string) => {
    let csvContent = '';

    const date = new Date().toLocaleString();
    const metadata = [
      'VetLink Report',
      `${t('reportTitle')}: ${reportTitle}`,
      `${t('generatedOn')}: "${date}"`,
      '',
    ].join('\n');

    if (reportType === 'users') {
      csvContent = metadata + [
        headers.join(','),
        ...data.map((u: any) => [
          u.id,
          `"${u.name}"`,
          u.email,
          `"${u.phone || t('na')}"`,
          getRoleLabel(u.role),
          getStatusLabel(u.status || (u.active ? 'ACTIVE' : 'INACTIVE')),
          `"${u.locationName || t('na')}"`,
          `"${u.sector || t('na')}"`,
          `"${u.district || t('na')}"`,
          formatDate(u.createdAt || u.joinDate)
        ].join(','))
      ].join('\n');
    } else if (reportType === 'cases') {
      csvContent = metadata + [
        headers.join(','),
        ...data.map((c: any) => [
          `"${c.title}"`,
          `"${c.animalType || c.animalName || t('na')}"`,
          `"${getFarmerName(c)}"`,
          `"${getFarmerPhone(c)}"`,
          `"${getCAHWName(c)}"`,
          `"${getVeterinarianDisplay(c)}"`,
          getStatusLabel(c.status),
          c.isEscalated ? t('yes') : t('no'),
          formatDate(c.createdAt)
        ].join(','))
      ].join('\n');
    } else if (reportType === 'analytics') {
      csvContent = metadata + [
        headers.join(','),
        Object.values(data[0]).join(',')
      ].join('\n');
    }

    downloadFile(csvContent, `${fileName}.csv`, 'text/csv;charset=utf-8;');
  };

  const exportToExcel = (data: any[], headers: string[], fileName: string, reportType: string, reportTitle: string) => {
    // For a real implementation, use a library like xlsx
    toast.info(t('excelExportFallback'));
    exportToCSV(data, headers, fileName, reportType, reportTitle);
  };

  const loadLogoDataUrl = async (): Promise<string | null> => {
    try {
      const response = await fetch('/logo.png');
      if (!response.ok) return null;
      const blob = await response.blob();
      return await new Promise((resolve) => {
        const reader = new FileReader();
        reader.onloadend = () => resolve(typeof reader.result === 'string' ? reader.result : null);
        reader.readAsDataURL(blob);
      });
    } catch {
      return null;
    }
  };

  const formatPdfLocation = (value?: string) => {
    if (!value) return t('na');
    return value.replace(/_/g, ' ').replace(/\s+/g, ' ').trim();
  };

  const getPdfOrientation = (reportType: string): 'portrait' | 'landscape' => {
    if (reportType === 'users' || reportType === 'cases') return 'landscape';
    return 'portrait';
  };

  const getPdfColumnStyles = (reportType: string, tableWidth: number) => {
    if (reportType === 'users') {
      const widths: Array<{ ratio: number; halign?: 'left' | 'center' | 'right'; overflow?: 'linebreak' | 'ellipsize' }> = [
        { ratio: 0.05, halign: 'center' },
        { ratio: 0.1, overflow: 'linebreak' },
        { ratio: 0.16 },
        { ratio: 0.11 },
        { ratio: 0.09 },
        { ratio: 0.08 },
        { ratio: 0.09 },
        { ratio: 0.13, overflow: 'linebreak' },
        { ratio: 0.11, overflow: 'linebreak' },
        { ratio: 0.08, halign: 'center' },
      ];
      return Object.fromEntries(
        widths.map((col, index) => [
          index,
          {
            cellWidth: tableWidth * col.ratio,
            halign: col.halign || 'left',
            overflow: col.overflow || 'ellipsize',
          },
        ])
      );
    }

    if (reportType === 'cases') {
      const widths = [0.14, 0.09, 0.11, 0.1, 0.1, 0.14, 0.09, 0.07, 0.16];
      return Object.fromEntries(
        widths.map((ratio, index) => [
          index,
          { cellWidth: tableWidth * ratio, overflow: 'linebreak' as const },
        ])
      );
    }

    if (reportType === 'analytics') {
      const colCount = 7;
      const colWidth = tableWidth / colCount;
      return Object.fromEntries(
        Array.from({ length: colCount }, (_, index) => [
          index,
          { cellWidth: colWidth, halign: 'center' as const },
        ])
      );
    }

    return {};
  };

  const drawPdfBranding = (doc: jsPDF, logoDataUrl: string | null, reportTitle: string, date: string) => {
    const pageWidth = doc.internal.pageSize.getWidth();

    doc.setFillColor(16, 185, 129);
    doc.rect(0, 0, pageWidth, 36, 'F');

    if (logoDataUrl) {
      doc.addImage(logoDataUrl, 'PNG', 14, 8, 20, 20);
    } else {
      doc.setFillColor(255, 255, 255);
      doc.circle(24, 18, 8, 'F');
      doc.setTextColor(16, 185, 129);
      doc.setFontSize(10);
      doc.setFont('helvetica', 'bold');
      doc.text('VL', 21.5, 20);
    }

    doc.setTextColor(255, 255, 255);
    doc.setFontSize(16);
    doc.setFont('helvetica', 'bold');
    doc.text('VetLink', logoDataUrl ? 38 : 14, 16);

    doc.setFontSize(9);
    doc.setFont('helvetica', 'normal');
    doc.text('Veterinary Link Platform', logoDataUrl ? 38 : 14, 23);

    doc.setFontSize(8);
    doc.text(`${t('generatedOn')}: ${date}`, pageWidth - 14, 23, { align: 'right' });

    doc.setTextColor(17, 24, 39);
    doc.setFontSize(14);
    doc.setFont('helvetica', 'bold');
    doc.text(reportTitle, 14, 48);

    doc.setDrawColor(229, 231, 235);
    doc.setLineWidth(0.4);
    doc.line(14, 52, pageWidth - 14, 52);

    return 58;
  };

  const exportToPDF = async (data: any[], headers: string[], fileName: string, reportType: string, reportTitle: string) => {
    const orientation = getPdfOrientation(reportType);
    const doc = new jsPDF({ orientation, unit: 'mm', format: 'a4' });
    const date = new Date().toLocaleString();
    const logoDataUrl = await loadLogoDataUrl();
    const startY = drawPdfBranding(doc, logoDataUrl, reportTitle, date);
    const pageWidth = doc.internal.pageSize.getWidth();
    const tableWidth = pageWidth - 28;

    let tableRows: any[] = [];

    if (reportType === 'users') {
      tableRows = data.map((u: any) => [
        u.id,
        u.name || t('na'),
        u.email || t('na'),
        u.phone || u.phoneNumber || t('na'),
        getRoleLabel(u.role),
        getStatusLabel(u.status || (u.active ? 'ACTIVE' : 'INACTIVE')),
        u.locationName || t('na'),
        formatPdfLocation(u.sector),
        formatPdfLocation(u.district),
        formatDate(u.createdAt || u.joinDate) || t('na'),
      ]);
    } else if (reportType === 'cases') {
      tableRows = data.map((c: any) => [
        c.title,
        c.animalType || c.animalName || t('na'),
        getFarmerName(c),
        getFarmerPhone(c),
        getCAHWName(c),
        getVeterinarianDisplay(c),
        getStatusLabel(c.status),
        c.isEscalated ? t('yes') : t('no'),
        formatDate(c.createdAt),
      ]);
    } else if (reportType === 'analytics') {
      tableRows = [Object.values(data[0])];
    }

    autoTable(doc, {
      head: [headers],
      body: tableRows,
      startY,
      theme: 'striped',
      tableWidth,
      columnStyles: getPdfColumnStyles(reportType, tableWidth),
      styles: {
        fontSize: reportType === 'users' ? 9 : reportType === 'cases' ? 8 : 10,
        cellPadding: { top: 4, right: 3, bottom: 4, left: 3 },
        textColor: [31, 41, 55],
        lineColor: [229, 231, 235],
        lineWidth: 0.1,
        overflow: 'linebreak',
        valign: 'middle',
        minCellHeight: 10,
      },
      headStyles: {
        fillColor: [16, 185, 129],
        textColor: [255, 255, 255],
        fontStyle: 'bold',
        halign: 'left',
        valign: 'middle',
        fontSize: reportType === 'users' ? 9 : 10,
        minCellHeight: 12,
        cellPadding: { top: 5, right: 3, bottom: 5, left: 3 },
      },
      bodyStyles: {
        valign: 'middle',
      },
      alternateRowStyles: { fillColor: [240, 253, 250] },
      margin: { top: startY, left: 14, right: 14, bottom: 16 },
      showHead: 'everyPage',
      rowPageBreak: 'avoid',
      didDrawPage: (hookData) => {
        const pageCount = doc.getNumberOfPages();
        const currentPageWidth = doc.internal.pageSize.getWidth();
        const pageHeight = doc.internal.pageSize.getHeight();
        doc.setFontSize(8);
        doc.setTextColor(107, 114, 128);
        doc.text(`VetLink — ${reportTitle}`, 14, pageHeight - 8);
        doc.text(
          `Page ${hookData.pageNumber} of ${pageCount}`,
          currentPageWidth - 14,
          pageHeight - 8,
          { align: 'right' }
        );
      },
    });

    doc.save(`${fileName}.pdf`);
  };

  const downloadFile = (content: string, fileName: string, mimeType: string) => {
    const blob = new Blob([content], { type: mimeType });
    const link = document.createElement('a');
    const url = URL.createObjectURL(blob);
    link.setAttribute('href', url);
    link.setAttribute('download', fileName);
    link.style.visibility = 'hidden';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const timeRanges: { value: TimeRange; label: string }[] = [
    { value: 'day', label: t('today') },
    { value: 'week', label: t('thisWeek') },
    { value: 'month', label: t('thisMonth') },
    { value: 'year', label: t('thisYear') },
    { value: 'all', label: t('allTime') },
  ];

  const exportFormats: { value: ExportFormat; label: string; icon: any }[] = [
    { value: 'csv', label: 'CSV', icon: FileSpreadsheet },
    { value: 'excel', label: 'Excel', icon: FileSpreadsheet },
    { value: 'pdf', label: 'PDF', icon: FileDown },
  ];

  return (
    <SidebarLayout>
      <div className="max-w-7xl mx-auto p-6 space-y-6">
        {/* Header */}
        <div className="flex items-center justify-between">
          <div>
            <h1 className="text-4xl font-bold text-foreground flex items-center gap-3">
              <div className="h-12 w-12 rounded-xl bg-primary flex items-center justify-center">
                <BarChart3 className="h-7 w-7 text-white" />
              </div>
              {t('reportsAndAnalytics')}
            </h1>
            <p className="text-muted-foreground mt-2">{t('reportsSubtitle')}</p>
          </div>
          <button
            onClick={loadDashboardData}
            disabled={isLoading}
            className="flex items-center gap-2 px-4 py-2 bg-white border-2 border-gray-200 rounded-lg hover:border-primary transition-all shadow-sm"
          >
            <RefreshCw className={`h-4 w-4 ${isLoading ? 'animate-spin' : ''}`} />
            {t('refresh')}
          </button>
        </div>

        {/* Time Range Filter */}
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
          <div className="flex items-center justify-between flex-wrap gap-4">
            <div className="flex items-center gap-2">
              <Calendar className="h-5 w-5 text-primary" />
              <span className="font-semibold text-foreground">{t('timeRangeLabel')}</span>
            </div>
            <div className="flex gap-2 flex-wrap">
              {timeRanges.map((range) => (
                <button
                  key={range.value}
                  onClick={() => setTimeRange(range.value)}
                  className={`px-4 py-2 rounded-lg font-medium text-sm transition-all ${timeRange === range.value
                    ? 'bg-primary text-white shadow-md'
                    : 'bg-gray-100 text-foreground hover:bg-gray-200'
                    }`}
                >
                  {range.label}
                </button>
              ))}
            </div>
          </div>
        </div>

        {/* Stats Overview */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
          <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100 hover:shadow-md transition-all">
            <div className="flex items-center justify-between mb-4">
              <div className="h-12 w-12 rounded-lg bg-primary/10 flex items-center justify-center">
                <Users className="h-6 w-6 text-primary" />
              </div>
            </div>
            <p className="text-sm text-muted-foreground">{t('totalUsersLabel')}</p>
            <p className="text-3xl font-bold text-foreground mt-1">{stats.totalUsers}</p>
          </div>

          <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100 hover:shadow-md transition-all">
            <div className="flex items-center justify-between mb-4">
              <div className="h-12 w-12 rounded-lg bg-primary/10 flex items-center justify-center">
                <Activity className="h-6 w-6 text-primary" />
              </div>
            </div>
            <p className="text-sm text-muted-foreground">{t('totalCasesLabel')}</p>
            <p className="text-3xl font-bold text-foreground mt-1">{stats.totalCases}</p>
          </div>

          <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100 hover:shadow-md transition-all">
            <div className="flex items-center justify-between mb-4">
              <div className="h-12 w-12 rounded-lg bg-primary/10 flex items-center justify-center">
                <TrendingUp className="h-6 w-6 text-primary" />
              </div>
            </div>
            <p className="text-sm text-muted-foreground">{t('activeCasesLabel')}</p>
            <p className="text-3xl font-bold text-foreground mt-1">{stats.activeCases}</p>
          </div>

          <div className="bg-white rounded-xl p-6 shadow-sm border border-gray-100 hover:shadow-md transition-all">
            <div className="flex items-center justify-between mb-4">
              <div className="h-12 w-12 rounded-lg bg-primary/10 flex items-center justify-center">
                <BarChart3 className="h-6 w-6 text-primary" />
              </div>
              <span className="text-sm font-medium text-primary">
                {stats.totalCases > 0 ? Math.round((stats.resolvedCases / stats.totalCases) * 100) : 0}%
              </span>
            </div>
            <p className="text-sm text-muted-foreground">{t('resolvedRateLabel')}</p>
            <p className="text-3xl font-bold text-foreground mt-1">{stats.resolvedCases}</p>
          </div>
        </div>

        {/* Charts Section */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          {/* Case Trends */}
          <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
            <h3 className="text-lg font-bold text-foreground mb-1 flex items-center gap-2">
              <TrendingUp className="h-5 w-5 text-primary" />
              {t('caseTrendsOverTime')}
            </h3>
            <p className="text-xs text-muted-foreground mb-4">
              {stats.totalCases} {t('totalCasesLabel').toLowerCase()} — bar heights sum to this total
            </p>
            <ResponsiveContainer width="100%" height={300}>
              {caseTrendData.length > 0 ? (
                <AreaChart data={caseTrendData}>
                  <defs>
                    <linearGradient id="colorCases" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor={PRIMARY_COLOR} stopOpacity={0.8} />
                      <stop offset="95%" stopColor={PRIMARY_COLOR} stopOpacity={0} />
                    </linearGradient>
                    <linearGradient id="colorResolved" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor={PRIMARY_LIGHT} stopOpacity={0.8} />
                      <stop offset="95%" stopColor={PRIMARY_LIGHT} stopOpacity={0} />
                    </linearGradient>
                  </defs>
                  <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#E5E7EB" />
                  <XAxis
                    dataKey="name"
                    axisLine={false}
                    tickLine={false}
                    tick={{ fill: '#6B7280', fontSize: 12 }}
                    padding={{ left: 10, right: 10 }}
                  />
                  <YAxis
                    axisLine={false}
                    tickLine={false}
                    tick={{ fill: '#6B7280', fontSize: 12 }}
                  />
                  <Tooltip content={<CustomTooltip />} />
                  <Legend iconType="circle" />
                  <Area
                    type="monotone"
                    dataKey="cases"
                    name={t('totalCasesLabel')}
                    stroke={PRIMARY_COLOR}
                    fillOpacity={1}
                    fill="url(#colorCases)"
                    strokeWidth={2}
                  />
                  <Area
                    type="monotone"
                    dataKey="resolved"
                    name={t('resolved')}
                    stroke={PRIMARY_DARK}
                    fillOpacity={1}
                    fill="url(#colorResolved)"
                    strokeWidth={2}
                    strokeDasharray="5 5"
                  />
                </AreaChart>
              ) : (
                <div className="flex h-full items-center justify-center flex-col text-muted-foreground">
                  <TrendingUp className="h-10 w-10 mb-2 opacity-20" />
                  <p>{t('noTrendData')}</p>
                </div>
              )}
            </ResponsiveContainer>
          </div>

          {/* User Growth */}
          <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
            <h3 className="text-lg font-bold text-foreground mb-4 flex items-center gap-2">
              <Users className="h-5 w-5 text-primary" />
              {t('userGrowthByRole')}
            </h3>
            <ResponsiveContainer width="100%" height={300}>
              <BarChart data={userGrowthData}>
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="name" />
                <YAxis />
                <Tooltip />
                <Legend />
                <Bar dataKey="farmers" name={t('farmers')} fill={PRIMARY_COLOR} />
                <Bar dataKey="vets" name={t('veterinarians')} fill={PRIMARY_LIGHT} />
                <Bar dataKey="cahws" name={t('cahws')} fill={PRIMARY_DARK} />
              </BarChart>
            </ResponsiveContainer>
          </div>

          {/* Case Types Distribution */}
          <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
            <h3 className="text-lg font-bold text-foreground mb-1 flex items-center gap-2">
              <PieChart className="h-5 w-5 text-primary" />
              {t('caseTypesDistribution')}
            </h3>
            <p className="text-xs text-muted-foreground mb-4">
              {caseTypeData.reduce((sum, item) => sum + item.value, 0)} cases by type
            </p>
            <ResponsiveContainer width="100%" height={300}>
              {caseTypeData.length > 0 ? (
                <RechartsPie>
                  <Pie
                    data={caseTypeData}
                    cx="50%"
                    cy="50%"
                    labelLine={false}
                    label={renderCustomizedLabel}
                    outerRadius={100}
                    innerRadius={60} // Donut style
                    fill="#8884d8"
                    dataKey="value"
                    paddingAngle={5}
                  >
                    {caseTypeData.map((entry, index) => (
                      <Cell key={`cell-${index}`} fill={COLORS[index % COLORS.length]} stroke="white" strokeWidth={2} />
                    ))}
                  </Pie>
                  <Tooltip content={<CustomTooltip />} />
                  <Legend
                    verticalAlign="middle"
                    align="right"
                    layout="vertical"
                    iconType="circle"
                    formatter={(value, entry: any) => <span className="text-sm font-medium text-gray-700 ml-1">{value}</span>}
                  />
                </RechartsPie>
              ) : (
                <div className="flex h-full items-center justify-center flex-col text-muted-foreground">
                  <PieChart className="h-10 w-10 mb-2 opacity-20" />
                  <p>{t('noCaseDataAvailable')}</p>
                </div>
              )}
            </ResponsiveContainer>
          </div>

          {/* User Distribution */}
          <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
            <h3 className="text-lg font-bold text-foreground mb-4 flex items-center gap-2">
              <Users className="h-5 w-5 text-primary" />
              {t('userDistribution')}
            </h3>
            <ResponsiveContainer width="100%" height={300}>
              <RechartsPie>
                <Pie
                  data={userDistributionData}
                  cx="50%"
                  cy="50%"
                  labelLine={false}
                  label={renderUserDistributionLabel}
                  outerRadius={100}
                  fill="#8884d8"
                  dataKey="value"
                >
                  {userDistributionData.map((entry, index) => (
                    <Cell key={`cell-${index}`} fill={COLORS[index % COLORS.length]} />
                  ))}
                </Pie>
                <Tooltip />
              </RechartsPie>
            </ResponsiveContainer>
          </div>
        </div>

        {/* Detailed Reports Section with Preview */}
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
          <div className="flex flex-col md:flex-row md:items-center justify-between gap-4 mb-6">
            <h2 className="text-xl font-bold text-foreground flex items-center gap-2">
              <FileText className="h-6 w-6 text-primary" />
              {t('detailedReports')}
            </h2>

            {/* Tabs */}
            <div className="flex p-1 bg-gray-100 rounded-lg">
              {(['users', 'cases', 'analytics'] as const).map((tab) => (
                <button
                  key={tab}
                  onClick={() => setActiveTab(tab)}
                  className={`px-4 py-2 rounded-md font-medium text-sm transition-all capitalize ${activeTab === tab
                    ? 'bg-white text-primary shadow-sm'
                    : 'text-muted-foreground hover:text-foreground'
                    }`}
                >
                  {t(tab)}
                </button>
              ))}
            </div>
          </div>

          {/* User Role Filter (only show for users tab) */}
          {activeTab === 'users' && (
            <div className="mb-4 flex flex-wrap items-center gap-3">
              <span className="text-sm font-medium text-foreground">{t('filterByRole')}</span>
              <select
                value={userRoleFilter}
                onChange={(e) => setUserRoleFilter(e.target.value as UserRoleFilter)}
                className="px-3 py-2 border border-gray-300 rounded-lg bg-white text-sm font-medium focus:ring-2 focus:ring-primary/30 focus:border-primary outline-none min-w-[180px]"
              >
                {userRoleFilterOptions.map((option) => (
                  <option key={option.value} value={option.value}>
                    {option.label}
                  </option>
                ))}
              </select>
              <span className="text-sm text-muted-foreground">
                {displayedUsers.length} {t('users').toLowerCase()}
              </span>
            </div>
          )}

          {/* Case Status Filter (only show for cases tab) */}
          {activeTab === 'cases' && (
            <div className="mb-4">
              <div className="flex items-center gap-2 flex-wrap">
                <span className="text-sm font-medium text-foreground">{t('filterByStatus')}</span>
                {['all', 'OPEN', 'RECEIVED', 'PENDING', 'IN_PROGRESS', 'COMPLETED', 'RESOLVED', 'CLOSED'].map((status) => (
                  <button
                    key={status}
                    onClick={() => setCaseStatusFilter(status)}
                    className={`px-3 py-1.5 rounded-lg font-medium text-xs transition-all ${caseStatusFilter === status
                      ? 'bg-primary text-white shadow-sm'
                      : 'bg-gray-100 text-foreground hover:bg-gray-200'
                      }`}
                  >
                    {status === 'all' ? t('all') : getStatusLabel(status)}
                  </button>
                ))}
              </div>
            </div>
          )}

          {/* Toolbar & Export */}
          <div className="flex items-center justify-end gap-2 mb-4">
            <span className="text-sm text-muted-foreground mr-2">{t('exportCurrentView')}</span>
            {exportFormats.map((format) => {
              const Icon = format.icon;
              return (
                <button
                  key={format.value}
                  onClick={() => generateReport(activeTab, format.value)}
                  disabled={isGenerating === activeTab}
                  className="flex items-center gap-2 px-3 py-1.5 bg-gray-50 border border-gray-200 rounded-lg hover:border-primary/50 hover:bg-primary/5 transition-all text-sm font-medium disabled:opacity-50"
                >
                  <Icon className="h-4 w-4 text-gray-600" />
                  {format.label}
                  {isGenerating === activeTab && <Loader2 className="h-3 w-3 animate-spin ml-1" />}
                </button>
              );
            })}
          </div>

          {/* Users Table */}
          {
            activeTab === 'users' && (
              <div className="overflow-x-auto">
                <table className="w-full text-sm text-left">
                  <thead className="bg-gray-50 text-muted-foreground font-medium">
                    <tr>
                      <th className="px-4 py-3">{t('name')}</th>
                      <th className="px-4 py-3">{t('email')}</th>
                      <th className="px-4 py-3">{t('phoneNumber')}</th>
                      <th className="px-4 py-3">{t('role')}</th>
                      <th className="px-4 py-3">{t('status')}</th>
                      <th className="px-4 py-3">{t('location')}</th>
                      <th className="px-4 py-3">{t('sector')}</th>
                      <th className="px-4 py-3">{t('joined')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-200">
                    {displayedUsers.slice(0, 10).map((u) => (
                      <tr key={u.id} className="hover:bg-gray-50/50">
                        <td className="px-4 py-3 font-medium text-foreground">{u.name}</td>
                        <td className="px-4 py-3 text-muted-foreground">{u.email}</td>
                        <td className="px-4 py-3 text-muted-foreground">{u.phone || t('na')}</td>
                        <td className="px-4 py-3">
                          <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium
                          ${u.role === 'FARMER' ? 'bg-green-100 text-green-700' :
                              u.role === 'VETERINARIAN' ? 'bg-blue-100 text-blue-700' :
                              u.role === 'ADMIN' ? 'bg-gray-100 text-gray-700' :
                                'bg-purple-100 text-purple-700'}`}>
                            {getRoleLabel(u.role)}
                          </span>
                        </td>
                        <td className="px-4 py-3">
                          <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium
                          ${(u.status === 'ACTIVE' || u.active) ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'}`}>
                            {getStatusLabel(u.status || (u.active ? 'ACTIVE' : 'INACTIVE'))}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-muted-foreground">{u.locationName || t('na')}</td>
                        <td className="px-4 py-3 text-muted-foreground">{u.sector || t('na')}</td>
                        <td className="px-4 py-3 text-muted-foreground">{formatDate(u.createdAt || u.joinDate)}</td>
                      </tr>
                    ))}
                    {displayedUsers.length > 10 && (
                      <tr>
                        <td colSpan={8} className="px-4 py-3 text-center text-muted-foreground bg-gray-50">
                          {t('showing')} 10 {t('of')} {displayedUsers.length} {t('users')}. {t('exportToSeeAll')}
                        </td>
                      </tr>
                    )}
                    {displayedUsers.length === 0 && (
                      <tr>
                        <td colSpan={8} className="px-4 py-8 text-center text-muted-foreground">
                          {t('noUsersFound')}
                        </td>
                      </tr>
                    )}
                  </tbody>
                </table>
              </div>
            )
          }

          {/* Cases Table */}
          {
            activeTab === 'cases' && (
              <div className="overflow-x-auto">
                <table className="w-full text-sm text-left">
                  <thead className="bg-gray-50 text-muted-foreground font-medium">
                    <tr>
                      <th className="px-4 py-3">{t('caseTitle')}</th>
                      <th className="px-4 py-3">{t('animalType')}</th>
                      <th className="px-4 py-3">{t('farmer')}</th>
                      <th className="px-4 py-3">{t('phoneNumber')}</th>
                      <th className="px-4 py-3">CAHW</th>
                      <th className="px-4 py-3">{t('veterinarian')}</th>
                      <th className="px-4 py-3">{t('status')}</th>
                      <th className="px-4 py-3">{t('escalated')}</th>
                      <th className="px-4 py-3">{t('date')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-200">
                    {filteredData.cases
                      .filter(c => caseStatusFilter === 'all' || c.status === caseStatusFilter)
                      .slice(0, 10)
                      .map((c) => (
                        <tr key={c.id} className="hover:bg-gray-50/50">
                          <td className="px-4 py-3 font-medium text-foreground">{c.title}</td>
                          <td className="px-4 py-3 text-muted-foreground capitalize">{c.animalType || c.animalName || t('na')}</td>
                          <td className="px-4 py-3 text-muted-foreground">
                            {getFarmerName(c)}
                          </td>
                          <td className="px-4 py-3 text-muted-foreground">
                            {getFarmerPhone(c)}
                          </td>
                          <td className="px-4 py-3 text-muted-foreground">
                            {getCAHWName(c)}
                          </td>
                          <td className="px-4 py-3 text-muted-foreground">
                            {getVeterinarianDisplay(c)}
                          </td>
                          <td className="px-4 py-3">
                            <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium
                                    ${c.status === 'COMPLETED' || c.status === 'RESOLVED' || c.status === 'CLOSED' ? 'bg-green-100 text-green-700' :
                                c.status === 'PENDING' ? 'bg-yellow-100 text-yellow-700' :
                                  'bg-blue-100 text-blue-700'}`}>
                              {getStatusLabel(c.status)}
                            </span>
                          </td>
                          <td className="px-4 py-3">
                            <span className={`text-xs ${c.isEscalated ? 'text-red-600 font-medium' : 'text-gray-400'}`}>
                              {c.isEscalated ? t('yes') : t('no')}
                            </span>
                          </td>
                          <td className="px-4 py-3 text-muted-foreground text-xs">
                            {formatDate(c.createdAt)}
                          </td>
                        </tr>
                      ))}
                    {cases.length === 0 && (
                      <tr><td colSpan={9} className="text-center py-8 text-muted-foreground">{t('noCasesFound')}</td></tr>
                    )}
                  </tbody>
                </table>
              </div>
            )
          }

          {/* Analytics View */}
          {/* Analytics View */}
          {
            activeTab === 'analytics' && (
              <div className="p-6">
                <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
                  {Object.entries(stats).map(([key, value]) => (
                    <div key={key} className="bg-gray-50 p-4 rounded-lg">
                      <p className="text-xs text-muted-foreground uppercase tracking-wider mb-1">
                        {{
                          totalUsers: t('totalUsersLabel'),
                          totalCases: t('totalCasesLabel'),
                          activeCases: t('activeCasesLabel'),
                          resolvedCases: t('resolvedCasesLabel'),
                          farmers: t('farmers'),
                          veterinarians: t('veterinarians'),
                          cahws: t('cahws'),
                        }[key] || key.replace(/([A-Z])/g, ' $1').trim()}
                      </p>
                      <p className="text-2xl font-bold text-foreground">{String(value)}</p>
                    </div>
                  ))}
                </div>
              </div>
            )
          }
        </div>
      </div>


      <Dialog open={isResolveDialogOpen} onOpenChange={setIsResolveDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>{t('resolveCaseTitle')} #{selectedCase?.id}</DialogTitle>
            <DialogDescription>
              {t('resolveCaseDescription')}
            </DialogDescription>
          </DialogHeader>
          <div className="py-4">
            <label className="text-sm font-medium mb-2 block">{t('resolutionNotes')}</label>
            <Textarea
              value={resolutionNotes}
              onChange={(e) => setResolutionNotes(e.target.value)}
              placeholder={t('resolutionPlaceholder')}
              className="min-h-[100px]"
            />
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setIsResolveDialogOpen(false)} disabled={isResolving}>
              {t('cancel')}
            </Button>
            <Button onClick={confirmResolve} disabled={isResolving} className='bg-primary text-white'>
              {isResolving && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
              {t('confirmResolution')}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </SidebarLayout >
  );
}
