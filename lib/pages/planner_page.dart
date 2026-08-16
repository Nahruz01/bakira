import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DBHelper _dbHelper = DBHelper();

  bool _isLoading = true;
  List<Map<String, dynamic>> _wishlist = [];
  List<Map<String, dynamic>> _debts = [];
  Map<String, dynamic>? _currentBudget;
  double _currentMonthExpense = 0.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabSelection);
    _loadPlannerData();
  }

  void _handleTabSelection() {
    if (!_tabController.indexIsChanging) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadPlannerData() async {
    setState(() => _isLoading = true);
    
    final String currentMonth = DateTime.now().toIso8601String().substring(0, 7); // YYYY-MM

    final wishData = await _dbHelper.fetchWishlistWithProgress();
    final debtData = await _dbHelper.fetchDebtsWithProgress();
    final budgetData = await _dbHelper.fetchBudgetForMonth(currentMonth);

    final db = await _dbHelper.database;
    final expenseResult = await db.rawQuery('''
      SELECT SUM(value) AS total 
      FROM transaction_record 
      WHERE transaction_type = 'Expense' 
        AND category_id IS NOT NULL
        AND date LIKE ?
    ''', ['$currentMonth%']);

    double totalExpInRM = 0.0;
    if (expenseResult.isNotEmpty && expenseResult.first['total'] != null) {
      final num totalCents = expenseResult.first['total'] as num;
      totalExpInRM = totalCents / 100.0;
    }

    if (!mounted) return;

    setState(() {
      _wishlist = wishData;
      _debts = debtData;
      _currentBudget = budgetData;
      _currentMonthExpense = totalExpInRM;
      _isLoading = false;
    });
  }

  // --- DIALOGS FOR CREATION ---

  void _showAddWishlistDialog() {
    final nameController = TextEditingController();
    final valController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Wishlist Goal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Goal Name')),
              TextField(
                controller: valController, 
                decoration: const InputDecoration(labelText: 'Target Value (RM)', hintText: '10.00'), 
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              TextField(controller: descController, decoration: const InputDecoration(labelText: 'Description (Optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final double? parsedVal = double.tryParse(valController.text.trim());
              final desc = descController.text.trim();

              if (name.isNotEmpty && parsedVal != null && parsedVal > 0) {
                final int cents = (parsedVal * 100).round();
                Navigator.pop(ctx);
                await _dbHelper.insertWishlistItem(name, cents, desc);
                _loadPlannerData();
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showAddDebtDialog() {
    final nameController = TextEditingController();
    final valController = TextEditingController();
    final whenController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Debt Record'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Lender / Debt Name')),
              TextField(
                controller: valController, 
                decoration: const InputDecoration(labelText: 'Total Debt Amount (RM)', hintText: '10.00'), 
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              TextField(controller: whenController, decoration: const InputDecoration(labelText: 'Due Date / Notes')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final double? parsedVal = double.tryParse(valController.text.trim());
              final when = whenController.text.trim();

              if (name.isNotEmpty && parsedVal != null && parsedVal > 0) {
                final int cents = (parsedVal * 100).round();
                Navigator.pop(ctx);
                await _dbHelper.insertDebtItem(name, cents, when);
                _loadPlannerData();
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showSetBudgetDialog() {
    double initialRm = 0.0;
    if (_currentBudget != null && _currentBudget!['month_limit'] != null) {
      initialRm = (_currentBudget!['month_limit'] as num) / 100.0;
    }

    final valController = TextEditingController(
      text: initialRm > 0 ? initialRm.toStringAsFixed(2) : '',
    );
    final String currentMonth = DateTime.now().toIso8601String().substring(0, 7);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Monthly Limit ($currentMonth)'),
        content: TextField(
          controller: valController,
          decoration: const InputDecoration(labelText: 'Budget Limit (RM)', hintText: '500.00'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final double? parsedVal = double.tryParse(valController.text.trim());
              if (parsedVal != null && parsedVal > 0) {
                final int cents = (parsedVal * 100).round();
                Navigator.pop(ctx);
                await _dbHelper.setMonthlyBudget(currentMonth, cents);
                _loadPlannerData();
              }
            },
            child: const Text('Save Budget'),
          ),
        ],
      ),
    );
  }

  // --- TAB BUILDERS ---

  Widget _buildWishlistTab() {
    if (_wishlist.isEmpty) {
      return const Center(child: Text('No wishlist items added yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: _wishlist.length,
      itemBuilder: (context, index) {
        final item = _wishlist[index];
        final double target = ((item['target_value'] as num? ?? 0) / 100.0);
        final double saved = ((item['current_saved'] as num? ?? 0) / 100.0);
        final double progress = target > 0 ? (saved / target).clamp(0.0, 1.0) : 0.0;
        final bool isAchieved = item['achieve'] == 1 || saved >= target;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item['wish_name'] ?? 'Unnamed Goal',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                      onPressed: () async {
                        await _dbHelper.deleteWishlistItem(item['id']);
                        _loadPlannerData();
                      },
                    ),
                  ],
                ),
                if (item['description'] != null && item['description'].toString().isNotEmpty)
                  Text(
                    item['description'], 
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Saved: RM ${saved.toStringAsFixed(2)} / RM ${target.toStringAsFixed(2)}',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: isAchieved ? Colors.green : Colors.blue.shade700,
                  backgroundColor: Colors.grey.shade200,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDebtTab() {
    if (_debts.isEmpty) {
      return const Center(child: Text('No debts tracked. You are clear!'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: _debts.length,
      itemBuilder: (context, index) {
        final debt = _debts[index];
        final double total = ((debt['total_debt'] as num? ?? 0) / 100.0);
        final double paid = ((debt['total_paid'] as num? ?? 0) / 100.0);
        final double remaining = total - paid;
        final double progress = total > 0 ? (paid / total).clamp(0.0, 1.0) : 0.0;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        debt['debt_to'] ?? 'Debt Record',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                      onPressed: () async {
                        await _dbHelper.deleteDebtItem(debt['id']);
                        _loadPlannerData();
                      },
                    ),
                  ],
                ),
                if (debt['paid_when'] != null)
                  Text('Due: ${debt['paid_when']}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                const SizedBox(height: 8),
                Text(
                  'Remaining: RM ${remaining.toStringAsFixed(2)} / RM ${total.toStringAsFixed(2)}',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: Colors.purple.shade600,
                  backgroundColor: Colors.grey.shade200,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBudgetTab() {
    final String currentMonth = DateTime.now().toIso8601String().substring(0, 7);
    final double limit = _currentBudget != null ? ((_currentBudget!['month_limit'] as num) / 100.0) : 0.0;
    final double spent = _currentMonthExpense;
    
    final double progress = limit > 0 ? (spent / limit).clamp(0.0, 1.0) : 0.0;
    final bool isOver = limit > 0 && spent > limit;
    final double remaining = limit - spent;

    Color themeColor = Colors.teal;
    if (limit > 0) {
      if (spent / limit >= 0.75) themeColor = Colors.orange.shade700;
      if (isOver) themeColor = Colors.red.shade700;
    }

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        Card(
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_balance_wallet, color: themeColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Monthly Limit ($currentMonth)',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (limit == 0 ? Colors.grey : themeColor).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        limit == 0 ? 'Not Set' : (isOver ? 'EXCEEDED' : 'ON TRACK'),
                        style: TextStyle(
                          color: limit == 0 ? Colors.grey : themeColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (limit == 0) ...[
                  const Text(
                    'No budget limit set for this month.',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _showSetBudgetDialog,
                    icon: const Icon(Icons.add_card),
                    label: const Text('Set Hard Cap Limit'),
                  ),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Spent: RM ${spent.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isOver ? Colors.red.shade700 : Colors.black87,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Cap: RM ${limit.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 12,
                      color: themeColor,
                      backgroundColor: Colors.grey.shade200,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isOver
                              ? 'Over budget by RM ${remaining.abs().toStringAsFixed(2)}!'
                              : 'RM ${remaining.toStringAsFixed(2)} remaining',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isOver ? Colors.red.shade700 : Colors.grey.shade700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${((spent / limit) * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: themeColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Planner'),
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.grey.shade400,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.star), text: 'Wishlist'),
            Tab(icon: Icon(Icons.credit_score), text: 'Debts'),
            Tab(icon: Icon(Icons.pie_chart), text: 'Budgets'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPlannerData,
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildWishlistTab(),
                  _buildDebtTab(),
                  _buildBudgetTab(),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
        onPressed: () {
          if (_tabController.index == 0) {
            _showAddWishlistDialog();
          } else if (_tabController.index == 1) {
            _showAddDebtDialog();
          } else {
            _showSetBudgetDialog();
          }
        },
        child: Icon(_tabController.index == 2 ? Icons.edit : Icons.add),
      ),
    );
  }
}