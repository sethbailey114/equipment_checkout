import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';

const List<String> _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<Color> _categoryColors = [
  Colors.indigo,
  Colors.orange,
  Colors.teal,
  Colors.pink,
  Colors.purple,
  Colors.green,
  Colors.brown,
  Colors.blueGrey,
];

const Color _activeColor = Colors.orange;
const Color _returnedColor = Colors.teal;

String _ym(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

String _ymd(DateTime d) => '${_ym(d)}-${d.day.toString().padLeft(2, '0')}';

class _MonthBucket {
  final DateTime month;
  int active = 0;
  int returned = 0;

  _MonthBucket(this.month);

  int get total => active + returned;
  String get label => _monthNames[month.month - 1];
}

class _Dashboard {
  final int totalEquipment;
  final int availableEquipment;
  final int activeCheckouts;
  final int overdueCheckouts;
  final List<MapEntry<String, int>> categories;
  final List<_MonthBucket> months;

  const _Dashboard({
    required this.totalEquipment,
    required this.availableEquipment,
    required this.activeCheckouts,
    required this.overdueCheckouts,
    required this.categories,
    required this.months,
  });
}

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int _months = 6;
  int _touchedPie = -1;
  late Future<_Dashboard> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
    // Reload whenever anything is added, edited, checked out or returned.
    DatabaseHelper.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    DatabaseHelper.changes.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() => _future = _load());
  }

  // ------------------------------------------------------------ data

  Future<_Dashboard> _load() async {
    final Database db = await DatabaseHelper.database;
    final now = DateTime.now();
    final today = _ymd(now);

    final total =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM equipment'),
        ) ??
        0;

    final active =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM checkouts WHERE status = 'Active'",
          ),
        ) ??
        0;

    final available =
        Sqflite.firstIntValue(
          await db.rawQuery('''
          SELECT COUNT(*) FROM equipment
          WHERE id NOT IN (
            SELECT equipment_id FROM checkouts WHERE status = 'Active'
          )
        '''),
        ) ??
        0;

    // Overdue = still active and the due date is before today.
    final overdue =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM checkouts "
            "WHERE status = 'Active' AND due_date < ?",
            [today],
          ),
        ) ??
        0;

    final categoryRows = await db.rawQuery('''
      SELECT category, COUNT(*) AS cnt
      FROM equipment
      GROUP BY category
      ORDER BY cnt DESC, category
    ''');
    final categories = [
      for (final r in categoryRows)
        MapEntry(r['category'] as String, r['cnt'] as int),
    ];

    // One bucket per calendar month, oldest first, ending with this month.
    final buckets = [
      for (int i = _months - 1; i >= 0; i--)
        _MonthBucket(DateTime(now.year, now.month - i, 1)),
    ];
    final start = '${_ym(buckets.first.month)}-01';

    final monthRows = await db.rawQuery(
      '''
      SELECT substr(checkout_date, 1, 7) AS ym, status, COUNT(*) AS cnt
      FROM checkouts
      WHERE checkout_date >= ?
      GROUP BY ym, status
    ''',
      [start],
    );

    for (final r in monthRows) {
      final ym = r['ym'] as String;
      final count = r['cnt'] as int;
      for (final b in buckets) {
        if (_ym(b.month) == ym) {
          if (r['status'] == 'Returned') {
            b.returned += count;
          } else {
            b.active += count;
          }
        }
      }
    }

    return _Dashboard(
      totalEquipment: total,
      availableEquipment: available,
      activeCheckouts: active,
      overdueCheckouts: overdue,
      categories: categories,
      months: buckets,
    );
  }

  // -------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: FutureBuilder<_Dashboard>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load analytics.\n${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStats(data),
              const SizedBox(height: 24),
              _sectionTitle('Equipment by Category'),
              _buildCategoryChart(data),
              const SizedBox(height: 24),
              _sectionTitle('Checkout Activity'),
              _buildPeriodSelector(),
              const SizedBox(height: 16),
              _buildActivityChart(data),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  // ----------------------------------------------------- stat cards

  Widget _buildStats(_Dashboard d) {
    return Column(
      children: [
        Row(
          children: [
            _statCard(
              'Total Equipment',
              d.totalEquipment,
              Icons.inventory_2,
              Colors.indigo,
            ),
            const SizedBox(width: 12),
            _statCard(
              'Available',
              d.availableEquipment,
              Icons.check_circle_outline,
              Colors.green,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _statCard(
              'Active Checkouts',
              d.activeCheckouts,
              Icons.assignment_turned_in,
              Colors.orange,
            ),
            const SizedBox(width: 12),
            _statCard(
              'Overdue',
              d.overdueCheckouts,
              Icons.warning_amber,
              Colors.red,
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard(String label, int value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 8),
              Text(
                '$value',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------- category chart

  Widget _buildCategoryChart(_Dashboard d) {
    if (d.categories.isEmpty) {
      return _emptyMessage(
        'No equipment yet. Add equipment to see categories.',
      );
    }

    final total = d.categories.fold<int>(0, (sum, e) => sum + e.value);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SizedBox(
              height: 220,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 36,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      setState(() {
                        if (!event.isInterestedForInteractions ||
                            response?.touchedSection == null) {
                          _touchedPie = -1;
                        } else {
                          _touchedPie =
                              response!.touchedSection!.touchedSectionIndex;
                        }
                      });
                    },
                  ),
                  sections: [
                    for (int i = 0; i < d.categories.length; i++)
                      PieChartSectionData(
                        value: d.categories[i].value.toDouble(),
                        color: _categoryColors[i % _categoryColors.length],
                        radius: i == _touchedPie ? 70 : 58,
                        title: '${d.categories[i].value}',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                for (int i = 0; i < d.categories.length; i++)
                  _legendItem(
                    _categoryColors[i % _categoryColors.length],
                    '${d.categories[i].key} '
                    '(${(d.categories[i].value * 100 / total).round()}%)',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------- activity chart

  Widget _buildPeriodSelector() {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 3, label: Text('3 months')),
          ButtonSegment(value: 6, label: Text('6 months')),
          ButtonSegment(value: 12, label: Text('12 months')),
        ],
        selected: {_months},
        onSelectionChanged: (selection) {
          setState(() {
            _months = selection.first;
            _future = _load();
          });
        },
      ),
    );
  }

  Widget _buildActivityChart(_Dashboard d) {
    final buckets = d.months;
    final maxCount = buckets
        .map((b) => b.active > b.returned ? b.active : b.returned)
        .fold<int>(0, (a, b) => a > b ? a : b);

    if (buckets.every((b) => b.total == 0)) {
      return _emptyMessage('No checkouts in the last $_months months.');
    }

    final maxY = (maxCount < 4 ? 4 : maxCount + 1).toDouble();
    final interval = maxY <= 8 ? 1.0 : (maxY / 5).ceilToDouble();
    final rodWidth = _months == 12 ? 6.0 : (_months == 6 ? 10.0 : 14.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 16, 12),
        child: Column(
          children: [
            SizedBox(
              height: 240,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    show: true,
                    horizontalInterval: interval,
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) => Colors.blueGrey,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: interval,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= buckets.length) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              buckets[i].label,
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (int i = 0; i < buckets.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 2,
                        barRods: [
                          BarChartRodData(
                            toY: buckets[i].active.toDouble(),
                            color: _activeColor,
                            width: rodWidth,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          BarChartRodData(
                            toY: buckets[i].returned.toDouble(),
                            color: _returnedColor,
                            width: rodWidth,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              children: [
                _legendItem(_activeColor, 'Active'),
                _legendItem(_returnedColor, 'Returned'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- helpers

  Widget _legendItem(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 6),
        Text(text),
      ],
    );
  }

  Widget _emptyMessage(String text) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Center(child: Text(text, textAlign: TextAlign.center)),
      ),
    );
  }
}
