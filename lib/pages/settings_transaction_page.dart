import 'package:flutter/material.dart';
import '../core/db_helper.dart';
import '../widgets/confirm_dialog.dart'; // Import your reusable ConfirmDialog

class SettingsTransactionPage extends StatefulWidget {
  const SettingsTransactionPage({super.key});

  @override
  State<SettingsTransactionPage> createState() =>
      _SettingsTransactionPageState();
}

class _SettingsTransactionPageState extends State<SettingsTransactionPage> {
  final DBHelper _dbHelper = DBHelper();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _accountTypes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    final categories = await _dbHelper.fetchAllCategories();
    final accountTypes = await _dbHelper.fetchAllAccountTypes();
    
    if (!mounted) return;

    setState(() {
      _categories = categories;
      _accountTypes = accountTypes;
      _isLoading = false;
    });
  }

  // ---------------------------------------------------------
  // CATEGORY DIALOGS & ACTIONS
  // ---------------------------------------------------------
  void _showCategoryDialog({int? id, String? currentName, String? currentType}) {
    final controller = TextEditingController(text: currentName ?? '');
    String selectedType = currentType ?? 'Expense';
    final isEditing = id != null;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEditing ? 'Edit Category' : 'Add Category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(labelText: 'Category Name'),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(labelText: 'Category Scope'),
                items: const [
                  DropdownMenuItem(value: 'Expense', child: Text('Expense')),
                  DropdownMenuItem(value: 'Income', child: Text('Income')),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedType = val);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  if (isEditing) {
                    await _dbHelper.updateCategory(id, text, selectedType);
                  } else {
                    await _dbHelper.insertCategory(text, selectedType);
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _refreshData();
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteCategory(int id, String name) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete Category',
      content: 'Are you sure you want to delete "$name"? Existing transactions using this category may be affected.',
      confirmText: 'Delete',
      confirmColor: Colors.red,
    );

    if (confirmed) {
      await _dbHelper.deleteCategoryById(id);
      _refreshData();
    }
  }

  // ---------------------------------------------------------
  // ACCOUNT TYPE DIALOGS & ACTIONS
  // ---------------------------------------------------------
  void _showAccountTypeDialog({int? id, String? currentName, String? currentType}) {
    final nameController = TextEditingController(text: currentName ?? '');
    String selectedType = currentType ?? 'Banking';
    final isEditing = id != null;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEditing ? 'Edit Medium' : 'Add Storage Medium'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Name (e.g. Bank Rakyat, Wallet)',
                ),
                autofocus: true,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(labelText: 'Medium Type'),
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'Banking', child: Text('Banking')),
                  DropdownMenuItem(value: 'E-Wallet', child: Text('E-Wallet')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedType = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  if (isEditing) {
                    await _dbHelper.updateAccountType(id, name, selectedType);
                  } else {
                    await _dbHelper.insertAccountType(name, selectedType);
                  }
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _refreshData();
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccountType(int id, String name) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete Medium',
      content: 'Are you sure you want to delete "$name"? Existing transactions tied to this storage medium may be affected.',
      confirmText: 'Delete',
      confirmColor: Colors.red,
    );

    if (confirmed) {
      await _dbHelper.deleteAccountTypeById(id);
      _refreshData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Transaction Setup'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Categories'),
              Tab(text: 'Storage Mediums'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  // Tab 1: Categories CRUD
                  Scaffold(
                    floatingActionButton: FloatingActionButton(
                      heroTag: 'addCategoryBtn',
                      onPressed: () => _showCategoryDialog(),
                      child: const Icon(Icons.add),
                    ),
                    body: _categories.isEmpty
                        ? const Center(child: Text('No categories added yet.'))
                        : ListView.builder(
                            itemCount: _categories.length,
                            itemBuilder: (context, index) {
                              final item = _categories[index];
                              final String categoryType = item['type'] ?? 'Expense';
                              final bool isIncome = categoryType == 'Income';

                              return ListTile(
                                leading: Icon(
                                  Icons.label_outline,
                                  color: isIncome ? Colors.green : Colors.red,
                                ),
                                title: Text(item['name']),
                                subtitle: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Chip(
                                    label: Text(
                                      categoryType,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isIncome ? Colors.green.shade900 : Colors.red.shade900,
                                      ),
                                    ),
                                    backgroundColor: isIncome ? Colors.green.shade100 : Colors.red.shade100,
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: Colors.blue),
                                      onPressed: () => _showCategoryDialog(
                                        id: item['id'],
                                        currentName: item['name'],
                                        currentType: categoryType,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () => _confirmDeleteCategory(
                                        item['id'],
                                        item['name'],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),

                  // Tab 2: Account Types CRUD
                  Scaffold(
                    floatingActionButton: FloatingActionButton(
                      heroTag: 'addAccountTypeBtn',
                      onPressed: () => _showAccountTypeDialog(),
                      child: const Icon(Icons.add),
                    ),
                    body: _accountTypes.isEmpty
                        ? const Center(child: Text('No storage mediums added yet.'))
                        : ListView.builder(
                            itemCount: _accountTypes.length,
                            itemBuilder: (context, index) {
                              final item = _accountTypes[index];
                              return ListTile(
                                leading: const Icon(Icons.account_balance_wallet),
                                title: Text(item['name']),
                                subtitle: Text('Type: ${item['type']}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: Colors.blue),
                                      onPressed: () => _showAccountTypeDialog(
                                        id: item['id'],
                                        currentName: item['name'],
                                        currentType: item['type'],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () => _confirmDeleteAccountType(
                                        item['id'],
                                        item['name'],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}