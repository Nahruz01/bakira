import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class IncomePage extends StatefulWidget {
  const IncomePage({super.key});

  @override
  State<IncomePage> createState() => _IncomePageState();
}

class _IncomePageState extends State<IncomePage> {
  final DBHelper _dbHelper = DBHelper();
  final _formKey = GlobalKey<FormState>();

  DateTime _selectedDate = DateTime.now();
  int? _selectedCategoryId;
  int? _selectedAccountTypeId;
  
  final TextEditingController _valueController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _vendorController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _accountTypes = [];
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
    
    if (!mounted) return;

    setState(() {
      _categories = categories;
      _accountTypes = accountTypes;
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

  Future<void> _saveIncome() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // Convert decimal input (e.g., 10.00) into integer cents (1000)
    final double userAmount = double.parse(_valueController.text.trim());
    final int valueInCents = (userAmount * 100).round();

    final String dateStr = _selectedDate.toIso8601String().split('T')[0];

    final db = await _dbHelper.database;
    await db.insert('transaction_record', {
      'date': dateStr,
      'description': _descriptionController.text.trim().isEmpty 
          ? null 
          : _descriptionController.text.trim(),
      'value': valueInCents, // Store in cents
      'transaction_type': 'Income',
      'category_id': _selectedCategoryId,
      'account_type_id': _selectedAccountTypeId,
      'source_vendor': _vendorController.text.trim().isEmpty 
          ? null 
          : _vendorController.text.trim(),
      'note': _noteController.text.trim().isEmpty 
          ? null 
          : _noteController.text.trim(),
    });

    if (!mounted) return; 
    
    messenger.showSnackBar(const SnackBar(content: Text('Income logged successfully!')));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Income'),
        backgroundColor: Colors.green.shade700,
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
                        leading: const Icon(Icons.calendar_today, color: Colors.green),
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
                        labelText: 'Income Amount',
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
                        labelText: 'Destination Account / Medium',
                        border: OutlineInputBorder(),
                      ),
                      items: _accountTypes.map((acc) {
                        final int id = (acc['account_id'] ?? acc['id']) as int;
                        final String name = (acc['account_name'] ?? acc['name'] ?? 'Unknown') as String;
                        final String type = (acc['account_type'] ?? acc['type'] ?? 'General') as String;
                        
                        // Divide raw cents balance by 100 for display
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

                    const Divider(thickness: 1),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. Monthly Salary, Freelance Work',
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _vendorController,
                      decoration: const InputDecoration(
                        labelText: 'Source / Payer (Optional)',
                        border: OutlineInputBorder(),
                        hintText: 'e.g. Company Name, Client Name',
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
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onPressed: _saveIncome,
                      child: const Text(
                        'Save Income Record',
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