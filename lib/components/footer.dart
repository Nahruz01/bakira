import 'package:flutter/material.dart';

class AppFooter extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  const AppFooter({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0A2540),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.book),
            color: currentIndex == 0 ? Colors.white : const Color(0xFF88A0C0),
            onPressed: () => onTabSelected(0),
          ),
          IconButton(
            icon: const Icon(Icons.account_balance_wallet),
            color: currentIndex == 1 ? Colors.white : const Color(0xFF88A0C0),
            onPressed: () => onTabSelected(1),
          ),
          IconButton(
            icon: const Icon(Icons.home),
            color: currentIndex == 2 ? Colors.white : const Color(0xFF88A0C0),
            onPressed: () => onTabSelected(2),
          ),
          IconButton(
            icon: const Icon(Icons.show_chart),
            color: currentIndex == 3 ? Colors.white : const Color(0xFF88A0C0),
            onPressed: () => onTabSelected(3),
          ),
          IconButton(
            icon: const Icon(Icons.flag),
            color: currentIndex == 4 ? Colors.white : const Color(0xFF88A0C0),
            onPressed: () => onTabSelected(4),
          ),
        ],
      ),
    );
  }
}