import 'package:flutter/material.dart';
import '../core/db_helper.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final DBHelper _dbHelper = DBHelper();
  List<Map<String, dynamic>> _accountBalances = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBalances();
  }

  Future<void> _loadBalances() async {
    setState(() => _isLoading = true);
    final data = await _dbHelper.fetchAccountBalances();
    setState(() {
      _accountBalances = data;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet & Mediums')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _accountBalances.isEmpty
              ? const Center(child: Text('No storage mediums set up.'))
              : ListView.builder(
                  itemCount: _accountBalances.length,
                  itemBuilder: (context, index) {
                    final item = _accountBalances[index];
                    // Convert integer cents (1000) into RM 10.00 format
                    final num rawBalance = item['current_balance'] ?? 0;
                    final double doubleBalance = rawBalance / 100.0;
                    final String formattedBalance = doubleBalance.toStringAsFixed(2);

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: ListTile(
                        leading: Icon(
                          item['account_type'] == 'Cash'
                              ? Icons.money
                              : item['account_type'] == 'Banking'
                                  ? Icons.account_balance
                                  : Icons.smartphone,
                          color: const Color(0xFF0A2540),
                        ),
                        title: Text(item['account_name']),
                        subtitle: Text('Type: ${item['account_type']}'),
                        trailing: Text(
                          'RM $formattedBalance',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: doubleBalance >= 0 ? Colors.green : Colors.red,
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}