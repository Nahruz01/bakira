import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class ExpenditurePage extends StatefulWidget {
  const ExpenditurePage({super.key});

  @override
  State<ExpenditurePage> createState() => _ExpenditurePageState();
}

class _ExpenditurePageState extends State<ExpenditurePage> {
  final DBHelper _dbHelper = DBHelper();
  final _formKey = GlobalKey<FormState>();

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  int? _selectedAccountTypeId;
  int? _selectedDebtId;
  int? _selectedWishlistId;

  final TextEditingController _valueController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _vendorController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _accountTypes = [];
  List<Map<String, dynamic>> _debts = [];
  List<Map<String, dynamic>> _wishlists = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDropdownData();
  }

  Future<void> _loadDropdownData() async {
    setState(() => _isLoading = true);
    final categories = await _dbHelper.fetchAllCategories();
    final accountTypes = await _dbHelper.fetchAccountBalances();
    
    final db = await _dbHelper.database;
    final debts = await db.query('debt', where: 'paid = 0');
    final wishlists = await db.query('wishlist', where: 'achieve = 0'); 

    if (!mounted) return;

    setState(() {
      _categories = categories;
      _accountTypes = accountTypes;
      _debts = debts;
      _wishlists = wishlists;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _valueController.dispose();
    _descriptionController.dispose();
    _vendorController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      if (!mounted) return;
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // Convert decimal input (e.g. 10.00) into integer cents (1000)
    final double userAmount = double.parse(_valueController.text.trim());
    final int valueInCents = (userAmount * 100).round();
    
    final String dateStr = _selectedDate.toIso8601String().split('T')[0];

    final db = await _dbHelper.database;
    await db.insert('transaction_record', {
      'date': dateStr,
      'description': _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      'value': valueInCents, // Stores 1000 for RM 10.00
      'transaction_type': 'Expense',
      'category_id': _selectedCategoryId,
      'account_type_id': _selectedAccountTypeId,
      'debt_id': _selectedDebtId,
      'wishlist_id': _selectedWishlistId,
      'source_vendor': _vendorController.text.trim().isEmpty
          ? null
          : _vendorController.text.trim(),
      'note': _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
    });

    if (!mounted) return;

    messenger.showSnackBar(
      const SnackBar(content: Text('Expenditure logged successfully!')),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Expenditure'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // DATE PICKER
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.calendar_today, color: Colors.red),
                        title: const Text('Transaction Date'),
                        subtitle: Text(
                          '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        trailing: TextButton(
                          onPressed: _pickDate,
                          child: const Text('Change'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // AMOUNT INPUT
                    TextFormField(
                      controller: _valueController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Expense Amount',
                        prefixText: 'RM ',
                        border: OutlineInputBorder(),
                        hintText: '10.00',
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Please enter an amount';
                        }
                        if (double.tryParse(val.trim()) == null) {
                          return 'Enter a valid amount (e.g., 10.00)';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // CATEGORY DROPDOWN
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _selectedCategoryId,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                      ),
                      items: _categories.map((cat) {
                        return DropdownMenuItem<int>(
                          value: cat['id'] as int,
                          child: Text(
                            cat['name'] as String,
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedCategoryId = val),
                      validator: (val) => val == null ? 'Please select a category' : null,
                    ),
                    const SizedBox(height: 16),

                    // ACCOUNT TYPE DROPDOWN
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _selectedAccountTypeId,
                      decoration: const InputDecoration(
                        labelText: 'Paid From Account / Medium',
                        border: OutlineInputBorder(),
                      ),
                      items: _accountTypes.map((acc) {
                        final int id = (acc['account_id'] ?? acc['id']) as int;
                        final String name = (acc['account_name'] ?? acc['name'] ?? 'Unknown') as String;
                        final String type = (acc['account_type'] ?? acc['type'] ?? 'General') as String;
                        
                        // Convert integer cents (e.g. 1000) to double display (RM 10.00)
                        final num rawBalance = acc['current_balance'] ?? 0;
                        final String formattedBalance = (rawBalance / 100).toStringAsFixed(2);

                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(
                            '$name ($type) - Balance: RM $formattedBalance',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedAccountTypeId = val),
                      validator: (val) => val == null ? 'Please select an account medium' : null,
                    ),
                    const SizedBox(height: 16),

                    // LINK DEBT DROPDOWN
                    DropdownButtonFormField<int?>(
                      isExpanded: true,
                      initialValue: _selectedDebtId,
                      decoration: const InputDecoration(
                        labelText: 'Link to Debt Repayment (Optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.shield_outlined, color: Colors.orange),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('None (Standard Expense)'),
                        ),
                        ..._debts.map((debt) {
                          final num rawTarget = debt['value'] ?? 0;
                          final String formattedTarget = (rawTarget / 100).toStringAsFixed(2);
                          return DropdownMenuItem<int?>(
                            value: debt['id'] as int,
                            child: Text(
                              '${debt['debt_to']} (Target: RM $formattedTarget)',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedDebtId = val;
                          if (val != null) _selectedWishlistId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // LINK WISHLIST DROPDOWN
                    DropdownButtonFormField<int?>(
                      isExpanded: true,
                      initialValue: _selectedWishlistId,
                      decoration: const InputDecoration(
                        labelText: 'Link to Wishlist / Savings (Optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.stars_outlined, color: Colors.amber),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('None (Standard Expense)'),
                        ),
                        ..._wishlists.map((wish) {
                          final num rawTarget = wish['value'] ?? 0;
                          final String formattedTarget = (rawTarget / 100).toStringAsFixed(2);
                          return DropdownMenuItem<int?>(
                            value: wish['id'] as int,
                            child: Text(
                              '${wish['wish_name']} (Target: RM $formattedTarget)',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _selectedWishlistId = val;
                          if (val != null) _selectedDebtId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 24),

                    const Divider(thickness: 1),
                    const SizedBox(height: 12),

                    // OPTIONAL DETAILS
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. Monthly installment / savings transfer',
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _vendorController,
                      decoration: const InputDecoration(
                        labelText: 'Vendor / Merchant (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. Bank, Savings Fund',
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // SAVE BUTTON
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _saveExpense,
                      child: const Text(
                        'Save Expenditure Record',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}