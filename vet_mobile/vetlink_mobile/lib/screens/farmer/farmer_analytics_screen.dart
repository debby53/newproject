import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/api_client.dart';
import '../../services/session_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/ui_state_views.dart';

enum _Range { week, month, year, all }

class FarmerAnalyticsScreen extends StatefulWidget {
  const FarmerAnalyticsScreen({super.key});

  @override
  State<FarmerAnalyticsScreen> createState() => _FarmerAnalyticsScreenState();
}

class _FarmerAnalyticsScreenState extends State<FarmerAnalyticsScreen> {
  bool _loading = true;
  String? _error;
  List<AnimalDTO> _animals = const [];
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
      final animals = await client.getAnimalsByFarmer(session.userId);
      final cases = await client.getCasesByFarmer(session.userId);
      if (!mounted) return;
      setState(() {
        _animals = animals;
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

  DateTime? _createdAt(CaseDTO c) => DateTime.tryParse(c.createdAt ?? '');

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
      final d = _createdAt(c);
      return d == null || d.isAfter(from);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Farmer Analytics')),
      drawer: const AppDrawer(),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadingView(label: 'Loading analytics...');
    if (_error != null) return ErrorView(message: 'Failed to load analytics.\n$_error', onRetry: _load);

    final cases = _inRange;
    final total = cases.length;
    final resolved = cases.where(_resolved).length;
    final active = total - resolved;
    final rate = total == 0 ? 0 : ((resolved / total) * 100).round();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _rangeSelector(),
          const SizedBox(height: 12),
          Row(
            children: [
              _statCard('Total Cases', '$total', '$active active • $resolved resolved', AppColors.primary),
              const SizedBox(width: 10),
              _statCard('Resolution Rate', '$rate%', 'of cases resolved', const Color(0xFF15803D)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statCard('Total Animals', '${_animals.length}', 'registered', const Color(0xFF2563EB)),
              const SizedBox(width: 10),
              _statCard('Avg Response', _avgResponse(cases), 'created → resolved', const Color(0xFFEA580C)),
            ],
          ),
          const SizedBox(height: 20),
          _sectionTitle('Monthly case trend'),
          const SizedBox(height: 12),
          SizedBox(height: 220, child: _trendChart(cases)),
          const SizedBox(height: 24),
          _sectionTitle('Cases by type'),
          const SizedBox(height: 12),
          _typePie(cases),
        ],
      ),
    );
  }

  String _avgResponse(List<CaseDTO> cases) {
    double sum = 0;
    var n = 0;
    for (final c in cases) {
      final created = DateTime.tryParse(c.createdAt ?? '');
      final updated = DateTime.tryParse(c.updatedAt ?? '');
      if (created != null && updated != null && _resolved(c)) {
        sum += updated.difference(created).inHours.clamp(0, 100000).toDouble();
        n++;
      }
    }
    if (n == 0) return 'N/A';
    return '${(sum / n).toStringAsFixed(1)}h';
  }

  Widget _rangeSelector() {
    return SegmentedButton<_Range>(
      segments: const [
        ButtonSegment(value: _Range.week, label: Text('Week')),
        ButtonSegment(value: _Range.month, label: Text('Month')),
        ButtonSegment(value: _Range.year, label: Text('Year')),
        ButtonSegment(value: _Range.all, label: Text('All')),
      ],
      selected: {_range},
      onSelectionChanged: (s) => setState(() => _range = s.first),
    );
  }

  Widget _sectionTitle(String title) =>
      Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800));

  Widget _statCard(String label, String value, String sub, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  /// Builds the last 6 months of (total, resolved) counts.
  List<(String, int, int)> _monthlyBuckets(List<CaseDTO> cases) {
    const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final now = DateTime.now();
    final buckets = <(String, int, int)>[];
    for (var i = 5; i >= 0; i--) {
      final m = DateTime(now.year, now.month - i, 1);
      var total = 0;
      var resolved = 0;
      for (final c in cases) {
        final d = _createdAt(c);
        if (d != null && d.year == m.year && d.month == m.month) {
          total++;
          if (_resolved(c)) resolved++;
        }
      }
      buckets.add((monthNames[m.month - 1], total, resolved));
    }
    return buckets;
  }

  Widget _trendChart(List<CaseDTO> cases) {
    final buckets = _monthlyBuckets(cases);
    final maxY = buckets.fold<int>(1, (p, b) => b.$2 > p ? b.$2 : p).toDouble();
    List<FlSpot> spots(int Function((String, int, int)) sel) =>
        [for (var i = 0; i < buckets.length; i++) FlSpot(i.toDouble(), sel(buckets[i]).toDouble())];
    return LineChart(
      LineChartData(
        minY: 0,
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
                if (i < 0 || i >= buckets.length) return const SizedBox.shrink();
                return Padding(padding: const EdgeInsets.only(top: 6), child: Text(buckets[i].$1, style: const TextStyle(fontSize: 11)));
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots((b) => b.$2),
            isCurved: true,
            color: AppColors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: AppColors.primary.withValues(alpha: 0.12)),
          ),
          LineChartBarData(
            spots: spots((b) => b.$3),
            isCurved: true,
            color: const Color(0xFF15803D),
            barWidth: 3,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }

  Widget _typePie(List<CaseDTO> cases) {
    if (cases.isEmpty) {
      return const Text('No case data for this period.', style: TextStyle(color: AppColors.textMuted));
    }
    final counts = <String, int>{};
    for (final c in cases) {
      final key = c.caseType.isEmpty ? 'OTHER' : c.caseType.toUpperCase();
      counts[key] = (counts[key] ?? 0) + 1;
    }
    const palette = [
      Color(0xFF2E7D32),
      Color(0xFF2563EB),
      Color(0xFFEA580C),
      Color(0xFF9333EA),
      Color(0xFFDC2626),
      Color(0xFF0891B2),
    ];
    final entries = counts.entries.toList();
    final total = cases.length;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          height: 160,
          width: 160,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 36,
              sections: [
                for (var i = 0; i < entries.length; i++)
                  PieChartSectionData(
                    value: entries[i].value.toDouble(),
                    title: '${((entries[i].value / total) * 100).round()}%',
                    color: palette[i % palette.length],
                    radius: 44,
                    titleStyle: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < entries.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: palette[i % palette.length], borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 8),
                      Expanded(child: Text(entries[i].key, style: const TextStyle(fontSize: 13))),
                      Text('${entries[i].value}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
