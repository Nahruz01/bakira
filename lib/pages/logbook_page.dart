import 'package:flutter/material.dart';
import '../core/db_helper.dart';
import 'logbook_detail_page.dart';

class LogbookPage extends StatefulWidget {
  const LogbookPage({super.key});

  @override
  State<LogbookPage> createState() => _LogbookPageState();
}

class _LogbookPageState extends State<LogbookPage> {
  final DBHelper _dbHelper = DBHelper();

  DateTime _focusedMonth = DateTime.now();
  List<Map<String, dynamic>> _dailyLogs = [];
  
  int _totalIncome = 0;
  int _totalExpense = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogbookData();
  }

  Future<void> _loadLogbookData() async {
    setState(() => _isLoading = true);

    final String monthPrefix =
        '${_focusedMonth.year}-${_focusedMonth.month.toString().padLeft(2, '0')}';

    final db = await _dbHelper.database;
    final List<Map<String, dynamic>> result = await db.rawQuery(
      '''
      SELECT date, total_income, total_expense, daily_net 
      FROM v_logbook 
      WHERE date LIKE ? 
      ORDER BY date DESC
      ''',
      ['$monthPrefix%'],
    );

    int monthIncome = 0;
    int monthExpense = 0;

    for (var row in result) {
      monthIncome += (row['total_income'] as num).toInt();
      monthExpense += (row['total_expense'] as num).toInt();
    }

    if (!mounted) return;

    setState(() {
      _dailyLogs = result;
      _totalIncome = monthIncome;
      _totalExpense = monthExpense;
      _isLoading = false;
    });
  }

  void _changeMonth(int increment) {
    setState(() {
      _focusedMonth = DateTime(
        _focusedMonth.year,
        _focusedMonth.month + increment,
        1,
      );
    });
    _loadLogbookData();
  }

  String _formatMonthHeader(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final int monthNetCents = _totalIncome - _totalExpense;

    final String formattedIncome = (_totalIncome / 100.0).toStringAsFixed(2);
    final String formattedExpense = (_totalExpense / 100.0).toStringAsFixed(2);
    final String formattedMonthNet = (monthNetCents / 100.0).toStringAsFixed(2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Logbook Overview'),
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Detailed View',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const LogbookDetailPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. MONTH SELECTOR
          Container(
            color: const Color(0xFF0A2540),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                  onPressed: () => _changeMonth(-1),
                ),
                Text(
                  _formatMonthHeader(_focusedMonth),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
          ),

          // 2. KPI CARDS
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Expanded(
                  child: Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Income / Expense',
                              style: TextStyle(color: Colors.grey, fontSize: 12)),
                          const SizedBox(height: 6),
                          Text('In:  RM $formattedIncome',
                              style: const TextStyle(
                                  color: Colors.green, fontWeight: FontWeight.bold)),
                          Text('Out: RM $formattedExpense',
                              style: const TextStyle(
                                  color: Colors.red, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Month Net',
                              style: TextStyle(color: Colors.grey, fontSize: 12)),
                          const SizedBox(height: 6),
                          Text(
                            'RM $formattedMonthNet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: monthNetCents >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. DAILY LOGBOOK TABLE
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _dailyLogs.isEmpty
                    ? const Center(child: Text('No transactions recorded for this month.'))
                    : SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: DataTable(
                            columnSpacing: 16,
                            columns: const [
                              DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Income', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Expense', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Net', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: _dailyLogs.map((row) {
                              final num rawIncome = row['total_income'] ?? 0;
                              final num rawExpense = row['total_expense'] ?? 0;
                              final num rawNet = row['daily_net'] ?? 0;

                              final String incStr = (rawIncome / 100.0).toStringAsFixed(2);
                              final String expStr = (rawExpense / 100.0).toStringAsFixed(2);
                              final String netStr = (rawNet / 100.0).toStringAsFixed(2);

                              return DataRow(cells: [
                                DataCell(Text(row['date'].toString())),
                                DataCell(Text('RM $incStr', style: const TextStyle(color: Colors.green))),
                                DataCell(Text('RM $expStr', style: const TextStyle(color: Colors.red))),
                                DataCell(
                                  Text(
                                    'RM $netStr',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: rawNet >= 0 ? Colors.green.shade700 : Colors.red,
                                    ),
                                  ),
                                ),
                              ]);
                            }).toList(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}