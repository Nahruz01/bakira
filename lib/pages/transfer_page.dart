import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class TransferPage extends StatefulWidget {
  const TransferPage({super.key});

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage> {
  final DBHelper _dbHelper = DBHelper();
  final _formKey = GlobalKey<FormState>();

  DateTime _selectedDate = DateTime.now();
  int? _fromAccountId;
  int? _toAccountId;

  final TextEditingController _valueController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  List<Map<String, dynamic>> _accountTypes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAccountTypes();
  }

  Future<void> _loadAccountTypes() async {
    setState(() => _isLoading = true);
    final accountTypes = await _dbHelper.fetchAccountBalances();

    if (!mounted) return;

    setState(() {
      _accountTypes = accountTypes;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _valueController.dispose();
    _descriptionController.dispose();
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

  Future<void> _saveTransfer() async {
    if (!_formKey.currentState!.validate()) return;

    if (_fromAccountId == _toAccountId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Source and destination accounts must be different.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // Get or create a dedicated system "Transfer" category ID
    final int transferCategoryId = await _dbHelper.getOrCreateCategory('Transfer', type: 'Transfer');

    final double userAmount = double.parse(_valueController.text.trim());
    final int valueInCents = (userAmount * 100).round();

    final String dateStr = _selectedDate.toIso8601String().split('T')[0];

    final db = await _dbHelper.database;

    final fromAccount = _accountTypes.firstWhere(
      (acc) => (acc['account_id'] ?? acc['id']) == _fromAccountId,
    );
    final toAccount = _accountTypes.firstWhere(
      (acc) => (acc['account_id'] ?? acc['id']) == _toAccountId,
    );

    final String fromAccountName = (fromAccount['account_name'] ?? fromAccount['name']) as String;
    final String toAccountName = (toAccount['account_name'] ?? toAccount['name']) as String;

    final String baseDescription = _descriptionController.text.trim().isEmpty
        ? 'Transfer'
        : _descriptionController.text.trim();

    await db.transaction((txn) async {
      // Outgoing Expense Leg
      await txn.insert('transaction_record', {
        'date': dateStr,
        'description': '$baseDescription to $toAccountName',
        'value': valueInCents,
        'transaction_type': 'Expense',
        'category_id': transferCategoryId,
        'account_type_id': _fromAccountId,
        'source_vendor': toAccountName,
        'note': _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      });

      // Incoming Income Leg
      await txn.insert('transaction_record', {
        'date': dateStr,
        'description': '$baseDescription from $fromAccountName',
        'value': valueInCents,
        'transaction_type': 'Income',
        'category_id': transferCategoryId,
        'account_type_id': _toAccountId,
        'source_vendor': fromAccountName,
        'note': _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      });
    });

    if (!mounted) return;

    messenger.showSnackBar(
      const SnackBar(content: Text('Transfer executed successfully!')),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transfer Funds'),
        backgroundColor: Colors.blue.shade700,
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
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.calendar_today, color: Colors.blue),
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
                        labelText: 'Transfer Amount',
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

                    // SOURCE ACCOUNT DROPDOWN
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _fromAccountId,
                      decoration: const InputDecoration(
                        labelText: 'From (Source Account)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.upload_outlined, color: Colors.red),
                      ),
                      items: _accountTypes.map((acc) {
                        final int id = (acc['account_id'] ?? acc['id']) as int;
                        final String name = (acc['account_name'] ?? acc['name'] ?? 'Unknown') as String;
                        final String type = (acc['account_type'] ?? acc['type'] ?? 'General') as String;
                        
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
                      onChanged: (val) => setState(() => _fromAccountId = val),
                      validator: (val) => val == null ? 'Please select a source account' : null,
                    ),
                    const SizedBox(height: 16),

                    // DESTINATION ACCOUNT DROPDOWN
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: _toAccountId,
                      decoration: const InputDecoration(
                        labelText: 'To (Destination Account)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.download_outlined, color: Colors.green),
                      ),
                      items: _accountTypes.map((acc) {
                        final int id = (acc['account_id'] ?? acc['id']) as int;
                        final String name = (acc['account_name'] ?? acc['name'] ?? 'Unknown') as String;
                        final String type = (acc['account_type'] ?? acc['type'] ?? 'General') as String;
                        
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
                      onChanged: (val) => setState(() => _toAccountId = val),
                      validator: (val) => val == null ? 'Please select a destination account' : null,
                    ),
                    const SizedBox(height: 24),

                    const Divider(thickness: 1),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. ATM Cash Withdrawal, E-Wallet Reload',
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

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _saveTransfer,
                      child: const Text(
                        'Execute Transfer',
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