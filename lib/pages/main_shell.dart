import 'package:flutter/material.dart';
import '../components/footer.dart';
import 'home_page.dart';
import 'logbook_page.dart';
import 'wallet_page.dart';
import 'tracker_page.dart';
import 'planner_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // Index 2 targets HomePage in the _pages list
  int _currentIndex = 2;

  final List<Widget> _pages = const [
    LogbookPage(),
    WalletPage(),
    HomePage(),
    TrackerPage(),
    PlannerPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF73D8D5),
      body: _pages[_currentIndex],
      bottomNavigationBar: AppFooter(
        currentIndex: _currentIndex,
        onTabSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }
}