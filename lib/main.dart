import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

// TODO: Import services when needed
// import 'services/api_service.dart';
// import 'services/storage_service.dart';

// TODO: Import models when needed
// import 'models/memory_model.dart';

// TODO: Import utils when needed
// import 'utils/constants.dart';

void main() {
  runApp(const MemoryBankApp());
}

class MemoryBankApp extends StatelessWidget {
  const MemoryBankApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MemoryBank',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const HomeScreen(),
    );
  }
}