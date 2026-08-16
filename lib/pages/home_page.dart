import 'package:bakira/pages/transfer_page.dart';
import 'package:flutter/material.dart';
import 'dart:async';

import '../core/db_helper.dart'; // 1. Import DB Helper
import '../widgets/confirm_dialog.dart'; // 2. Import Reusable Confirm Dialog
import 'settings_transaction_page.dart'; 
import 'income_page.dart';
import 'expenditure_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late DateTime _now;
  Timer? _timer;
  final DBHelper _dbHelper = DBHelper();

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    // Update the UI every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _now = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel(); // Cancel timer when page is destroyed to avoid memory leaks
    super.dispose();
  }

  // Helper method to pad single digits with a leading zero (e.g. 9 -> 09)
  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  // Helper to handle the reset flow with confirmation
  Future<void> _handleDatabaseReset() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Reset Entire Database?',
      content: 'This action will permanently delete all transactions, wishlist items, debts, and budget records. Your account balances will be set back to RM 0.00.',
      confirmText: 'Reset Everything',
      confirmColor: Colors.red.shade700,
      requireMatchText: 'RESET', // User must type "RESET" to enable button
    );

    if (confirmed && mounted) {
      try {
        await _dbHelper.clearAllData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Database reset successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error resetting database: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Format Time: HH:mm:ss
    final String formattedTime =
        '${_twoDigits(_now.hour)}:${_twoDigits(_now.minute)}:${_twoDigits(_now.second)}';

    // Format Date: DD/MM/YYYY
    final String formattedDate =
        '${_twoDigits(_now.day)}/${_twoDigits(_now.month)}/${_now.year}';

    return Center(
      child: IntrinsicWidth(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Date & Time Display Container
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A2540),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    formattedTime,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formattedDate,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF88A0C0),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: () {
                Navigator.pushReplacementNamed(context, '/');
              },
              child: const Text('Back to Landing'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ExpenditurePage(),
                  ),
                );
              },
              child: const Text('Expenditure'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const IncomePage(),
                  ),
                );
              },
              child: const Text('Income'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const TransferPage(),
                  ),
                );
              },
              child: const Text('Transfer'),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SettingsTransactionPage(),
                  ),
                );
              },
              child: const Text('Settings'),
            ),
            const SizedBox(height: 12),
            
            // 3. Reset Database Button
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                side: BorderSide(color: Colors.red.shade300),
              ),
              onPressed: _handleDatabaseReset,
              icon: const Icon(Icons.delete_forever, size: 20),
              label: const Text('Reset Database'),
            ),
          ],
        ),
      ),
    );
  }
}