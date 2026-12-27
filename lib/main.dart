import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'; // Added import

import 'pages/index_page.dart';
import 'pages/main_shell.dart';
import 'core/db_helper.dart';

// flutter run -d windows

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize ffi for desktop platforms (Windows, macOS, Linux)
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Test connection
  await DBHelper().testConnection();

  runApp(const BakiraApp());
}

class BakiraApp extends StatelessWidget {
  const BakiraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bakira',
      initialRoute: '/',
      routes: {
        '/': (context) => const IndexPage(),
        '/main': (context) => const MainShell(),
      },
    );
  }
}