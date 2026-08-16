import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class LogbookDetailPage extends StatefulWidget {
  const LogbookDetailPage({super.key});

  @override
  State<LogbookDetailPage> createState() => _LogbookDetailPageState();
}

class _LogbookDetailPageState extends State<LogbookDetailPage> {
  final DBHelper _dbHelper = DBHelper();

  // Filters
  DateTimeRange _dateRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );
  String _searchQuery = '';
  String _selectedType = 'All'; // 'All', 'Income', 'Expense', 'Transfer'

  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDetailedTransactions();
  }

  Future<void> _fetchDetailedTransactions() async {
    setState(() => _isLoading = true);

    final db = await _dbHelper.database;
    final String startDateStr = _dateRange.start.toIso8601String().split('T')[0];
    final String endDateStr = _dateRange.end.toIso8601String().split('T')[0];

    // Build dynamic query
    String whereClause = 't.date >= ? AND t.date <= ?';
    List<dynamic> whereArgs = [startDateStr, endDateStr];

    if (_selectedType == 'Transfer') {
      // Transfers are paired Income/Expense records without a category
      whereClause += ' AND t.category_id IS NULL';
    } else if (_selectedType == 'Income' || _selectedType == 'Expense') {
      whereClause += ' AND t.transaction_type = ? AND t.category_id IS NOT NULL';
      whereArgs.add(_selectedType);
    }

    if (_searchQuery.trim().isNotEmpty) {
      whereClause += ' AND (t.description LIKE ? OR t.source_vendor LIKE ? OR t.note LIKE ?)';
      final queryPattern = '%${_searchQuery.trim()}%';
      whereArgs.addAll([queryPattern, queryPattern, queryPattern]);
    }

    final result = await db.rawQuery('''
      SELECT 
        t.id,
        t.date,
        t.description,
        t.value,
        t.transaction_type,
        t.source_vendor,
        t.note,
        t.category_id,
        c.name AS category_name,
        a.name AS account_name
      FROM transaction_record t
      LEFT JOIN category c ON t.category_id = c.id
      LEFT JOIN account_type a ON t.account_type_id = a.id
      WHERE $whereClause
      ORDER BY t.date DESC, t.id DESC
    ''', whereArgs);

    if (!mounted) return;

    setState(() {
      _transactions = result;
      _isLoading = false;
    });
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _dateRange) {
      if (!mounted) return;
      setState(() => _dateRange = picked);
      _fetchDetailedTransactions();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detailed Audit Ledger'),
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // 1. FILTER BAR SECTION
          Container(
            color: Colors.grey.shade100,
            padding: const EdgeInsets.all(12.0),
            child: Column(
              children: [
                // Date Range Button
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    '${_dateRange.start.day}/${_dateRange.start.month}/${_dateRange.start.year} - ${_dateRange.end.day}/${_dateRange.end.month}/${_dateRange.end.year}',
                  ),
                  onPressed: _selectDateRange,
                ),
                const SizedBox(height: 8),

                // Search Field & Type Filter Dropdown Row
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Search vendor, note...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (val) {
                          _searchQuery = val;
                          _fetchDetailedTransactions();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _selectedType,
                      items: ['All', 'Income', 'Expense', 'Transfer']
                          .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedType = val);
                          _fetchDetailedTransactions();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 2. TRANSACTION ITEM LIST
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _transactions.isEmpty
                    ? const Center(child: Text('No matching transactions found.'))
                    : ListView.builder(
                        itemCount: _transactions.length,
                        itemBuilder: (context, index) {
                          final item = _transactions[index];
                          final isTransfer = item['category_id'] == null;
                          final isIncome = item['transaction_type'] == 'Income';
                          final isExpense = item['transaction_type'] == 'Expense';

                          // Convert integer cents stored in DB to RM double representation
                          final num rawCents = item['value'] ?? 0;
                          final String formattedValue = (rawCents / 100.0).toStringAsFixed(2);

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isTransfer
                                    ? Colors.blue.shade100
                                    : isIncome
                                        ? Colors.green.shade100
                                        : Colors.red.shade100,
                                child: Icon(
                                  isTransfer
                                      ? Icons.swap_horiz
                                      : isIncome
                                          ? Icons.arrow_downward
                                          : Icons.arrow_upward,
                                  color: isTransfer
                                      ? Colors.blue
                                      : isIncome
                                          ? Colors.green
                                          : Colors.red,
                                ),
                              ),
                              title: Text(
                                item['description'] ?? item['category_name'] ?? 'Transfer',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${item['date']} • ${item['account_name'] ?? 'Account'} ${item['source_vendor'] != null ? '• ${item['source_vendor']}' : ''}',
                              ),
                              trailing: Text(
                                '${isExpense ? '-' : isIncome ? '+' : ''} RM $formattedValue',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isTransfer
                                      ? (isIncome ? Colors.blue.shade700 : Colors.blue.shade900)
                                      : (isIncome ? Colors.green.shade700 : Colors.red.shade700),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}