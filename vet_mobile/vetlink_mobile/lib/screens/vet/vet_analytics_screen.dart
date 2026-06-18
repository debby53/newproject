import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

enum _Range { week, month, year, all }

class VetAnalyticsScreen extends StatefulWidget {
  const VetAnalyticsScreen({super.key});

  @override
  State<VetAnalyticsScreen> createState() => _VetAnalyticsScreenState();
}

class _VetAnalyticsScreenState extends State<VetAnalyticsScreen> {
  bool _loading = true;
  String? _error;
  List<CaseDTO> _cases = const [];
  _Range _range = _Range.month;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await SessionStore().get();
      if (session == null) throw Exception('Not signed in');
      final client = ApiClient(baseUrl: defaultApiBase, token: session.token);
      List<CaseDTO> cases;
      try {
        cases = await client.getCasesByVeterinarianLocation(session.userId);
      } catch (_) {
        cases = await client.getCasesByVet(session.userId);
      }
      if (!mounted) return;
      setState(() {
        _cases = cases;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  bool _resolved(CaseDTO c) {
    final s = (c.status ?? '').toUpperCase();
    return s == 'RESOLVED' || s == 'COMPLETED' || s == 'CLOSED';
  }

  List<CaseDTO> get _inRange {
    if (_range == _Range.all) return _cases;
    final now = DateTime.now();
    final from = switch (_range) {
      _Range.week => now.subtract(const Duration(days: 7)),
      _Range.month => DateTime(now.year, now.month - 1, now.day),
      _Range.year => DateTime(now.year - 1, now.month, now.day),
      _Range.all => DateTime.fromMillisecondsSinceEpoch(0),
    };
    return _cases.where((c) {
      final d = DateTime.tryParse(c.createdAt ?? '');
      return d == null || d.isAfter(from);
    }).toList();
  }

  /// Hours from created → updated for resolved cases.
  List<double> _responseHours(List<CaseDTO> cases) {
    final out = <double>[];
    for (final c in cases) {
      final created = DateTime.tryParse(c.createdAt ?? '');
      final updated = DateTime.tryParse(c.updatedAt ?? '');
      if (created != null && updated != null && _resolved(c)) {
        out.add(updated.difference(created).inMinutes / 60.0);
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      drawer: const AppDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading analytics...');
    if (_error != null) return ErrorView(message: 'Failed to load.\n$_error', onRetry: _load);

    final cases = _inRange;
    final total = cases.length;
    final resolved = cases.where(_resolved).length;
    final rate = total == 0 ? 0 : ((resolved / total) * 100).round();
    final hours = _responseHours(cases);
    final avg = hours.isEmpty ? null : hours.reduce((a, b) => a + b) / hours.length;

    final under1 = hours.where((h) => h < 1).length;
    final h1to4 = hours.where((h) => h >= 1 && h <= 4).length;
    final over4 = hours.where((h) => h > 4).length;

    // Performance score /10: blends resolution rate and response speed.
    final speedScore = avg == null ? 5.0 : (avg <= 1 ? 10.0 : avg <= 4 ? 7.0 : avg <= 24 ? 5.0 : 3.0);
    final perf = ((rate / 10.0) * 0.6 + speedScore * 0.4).clamp(0, 10);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_Range>(
            segments: const [
              ButtonSegment(value: _Range.week, label: Text('Week')),
              ButtonSegment(value: _Range.month, label: Text('Month')),
              ButtonSegment(value: _Range.year, label: Text('Year')),
              ButtonSegment(value: _Range.all, label: Text('All')),
            ],
            selected: {_range},
            onSelectionChanged: (s) => setState(() => _range = s.first),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _statCard('Cases Resolved', '$resolved', 'of $total total', const Color(0xFF15803D)),
              const SizedBox(width: 10),
              _statCard('Success Rate', '$rate%', 'resolution', AppColors.primary),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statCard('Avg Response', avg == null ? 'N/A' : '${avg.toStringAsFixed(1)}h', 'created → resolved', const Color(0xFFEA580C)),
              const SizedBox(width: 10),
              _statCard('Performance', '${perf.toStringAsFixed(1)}/10', _rating(perf.toDouble()), const Color(0xFF2563EB)),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('Cases by type'),
          const SizedBox(height: 12),
          SizedBox(height: 220, child: _typeBars(cases)),
          const SizedBox(height: 24),
          _sectionTitle('Response time distribution'),
          const SizedBox(height: 12),
          _distRow('Under 1 hour', under1, hours.length, const Color(0xFF15803D)),
          _distRow('1 – 4 hours', h1to4, hours.length, const Color(0xFFEA580C)),
          _distRow('Over 4 hours', over4, hours.length, const Color(0xFFDC2626)),
        ],
      ),
    );
  }

  String _rating(double perf) {
    if (perf >= 8) return 'Excellent';
    if (perf >= 6) return 'Good';
    if (perf >= 4) return 'Fair';
    return 'Needs work';
  }

  Widget _sectionTitle(String title) =>
      Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800));

  Widget _statCard(String label, String value, String sub, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _distRow(String label, int count, int total, Color color) {
    final pct = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text('$count (${(pct * 100).round()}%)', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: AppColors.border, color: color),
          ),
        ],
      ),
    );
  }

  Widget _typeBars(List<CaseDTO> cases) {
    if (cases.isEmpty) {
      return const Center(child: Text('No case data for this period.', style: TextStyle(color: AppColors.textMuted)));
    }
    final counts = <String, int>{};
    for (final c in cases) {
      final key = c.caseType.isEmpty ? 'OTHER' : c.caseType.toUpperCase();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final entries = counts.entries.toList();
    final maxY = entries.fold<int>(1, (p, e) => e.value > p ? e.value : p).toDouble();
    return BarChart(
      BarChartData(
        maxY: maxY + 1,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28, interval: 1)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= entries.length) return const SizedBox.shrink();
                final label = entries[i].key;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label.length > 6 ? label.substring(0, 6) : label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < entries.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(toY: entries[i].value.toDouble(), color: AppColors.primary, width: 18, borderRadius: BorderRadius.circular(4)),
            ]),
        ],
      ),
    );
  }
}
