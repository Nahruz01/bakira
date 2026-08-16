import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class TrackerPage extends StatefulWidget {
  const TrackerPage({super.key});

  @override
  State<TrackerPage> createState() => _TrackerPageState();
}

class _TrackerPageState extends State<TrackerPage> {
  final DBHelper _dbHelper = DBHelper();
  bool _isLoading = true;

  double _avgDailyExpense = 0;
  double _avgMonthlyExpense = 0;
  double _avgDailyIncome = 0;
  double _avgMonthlyIncome = 0;

  Map<String, dynamic>? _topExpenseCategory;
  Map<String, dynamic>? _topIncomeCategory;

  @override
  void initState() {
    super.initState();
    _calculateAnalytics();
  }

  Future<void> _calculateAnalytics() async {
    setState(() => _isLoading = true);
    final db = await _dbHelper.database;

    final expenseStats = await db.rawQuery('''
      SELECT 
        SUM(value) AS total,
        COUNT(DISTINCT date) AS active_days,
        COUNT(DISTINCT STRFTIME('%Y-%m', date)) AS active_months
      FROM transaction_record
      WHERE transaction_type = 'Expense' AND category_id IS NOT NULL
    ''');

    final incomeStats = await db.rawQuery('''
      SELECT 
        SUM(value) AS total,
        COUNT(DISTINCT date) AS active_days,
        COUNT(DISTINCT STRFTIME('%Y-%m', date)) AS active_months
      FROM transaction_record
      WHERE transaction_type = 'Income' AND category_id IS NOT NULL
    ''');

    if (expenseStats.isNotEmpty && expenseStats.first['total'] != null) {
      // Convert raw integer cents to RM float
      final totalExpInRM = (expenseStats.first['total'] as num).toDouble() / 100.0;
      final daysExp = (expenseStats.first['active_days'] as num?)?.toInt() ?? 1;
      final monthsExp = (expenseStats.first['active_months'] as num?)?.toInt() ?? 1;

      _avgDailyExpense = totalExpInRM / (daysExp > 0 ? daysExp : 1);
      _avgMonthlyExpense = totalExpInRM / (monthsExp > 0 ? monthsExp : 1);
    }

    if (incomeStats.isNotEmpty && incomeStats.first['total'] != null) {
      // Convert raw integer cents to RM float
      final totalIncInRM = (incomeStats.first['total'] as num).toDouble() / 100.0;
      final daysInc = (incomeStats.first['active_days'] as num?)?.toInt() ?? 1;
      final monthsInc = (incomeStats.first['active_months'] as num?)?.toInt() ?? 1;

      _avgDailyIncome = totalIncInRM / (daysInc > 0 ? daysInc : 1);
      _avgMonthlyIncome = totalIncInRM / (monthsInc > 0 ? monthsInc : 1);
    }

    final topExpResult = await db.rawQuery('''
      SELECT c.name, SUM(t.value) AS total_amount
      FROM transaction_record t
      JOIN category c ON t.category_id = c.id
      WHERE t.transaction_type = 'Expense'
      GROUP BY c.id
      ORDER BY total_amount DESC
      LIMIT 1
    ''');

    final topIncResult = await db.rawQuery('''
      SELECT c.name, SUM(t.value) AS total_amount
      FROM transaction_record t
      JOIN category c ON t.category_id = c.id
      WHERE t.transaction_type = 'Income'
      GROUP BY c.id
      ORDER BY total_amount DESC
      LIMIT 1
    ''');

    if (!mounted) return;

    setState(() {
      _topExpenseCategory = topExpResult.isNotEmpty ? topExpResult.first : null;
      _topIncomeCategory = topIncResult.isNotEmpty ? topIncResult.first : null;
      _isLoading = false;
    });
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Format top expense/income category totals from integer cents to RM string
    String formattedTopExpense = '-';
    if (_topExpenseCategory != null && _topExpenseCategory!['total_amount'] != null) {
      final num rawCents = _topExpenseCategory!['total_amount'] as num;
      formattedTopExpense = 'RM ${(rawCents / 100.0).toStringAsFixed(2)}';
    }

    String formattedTopIncome = '-';
    if (_topIncomeCategory != null && _topIncomeCategory!['total_amount'] != null) {
      final num rawCents = _topIncomeCategory!['total_amount'] as num;
      formattedTopIncome = 'RM ${(rawCents / 100.0).toStringAsFixed(2)}';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics & Trends'),
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _calculateAnalytics,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  const Text(
                    'Averages Overview',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  _buildMetricCard(
                    title: 'Avg Daily Expense',
                    value: 'RM ${_avgDailyExpense.toStringAsFixed(2)}',
                    icon: Icons.trending_down,
                    color: Colors.red.shade700,
                  ),
                  _buildMetricCard(
                    title: 'Avg Monthly Expense',
                    value: 'RM ${_avgMonthlyExpense.toStringAsFixed(2)}',
                    icon: Icons.calendar_today,
                    color: Colors.red.shade900,
                  ),
                  _buildMetricCard(
                    title: 'Avg Daily Income',
                    value: 'RM ${_avgDailyIncome.toStringAsFixed(2)}',
                    icon: Icons.trending_up,
                    color: Colors.green.shade700,
                  ),
                  _buildMetricCard(
                    title: 'Avg Monthly Income',
                    value: 'RM ${_avgMonthlyIncome.toStringAsFixed(2)}',
                    icon: Icons.date_range,
                    color: Colors.green.shade900,
                  ),

                  const SizedBox(height: 24),
                  const Text(
                    'Top Highlights',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  // CATEGORY HIGHLIGHT CARDS (SAFE TRAILING WRAPPER)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.orangeAccent,
                          child: Icon(Icons.pie_chart, color: Colors.white),
                        ),
                        title: const Text('Biggest Spending Category'),
                        subtitle: Text(
                          _topExpenseCategory != null
                              ? '${_topExpenseCategory!['name']}'
                              : 'No expense records found',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            formattedTopExpense,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Colors.teal,
                          child: Icon(Icons.account_balance_wallet, color: Colors.white),
                        ),
                        title: const Text('Biggest Income Source'),
                        subtitle: Text(
                          _topIncomeCategory != null
                              ? '${_topIncomeCategory!['name']}'
                              : 'No income records found',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            formattedTopIncome,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}