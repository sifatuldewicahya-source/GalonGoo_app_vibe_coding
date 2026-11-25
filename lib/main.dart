import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/services/supabase_service.dart';
import 'features/auth/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Supabase
  try {
    await SupabaseService.initialize();
  } catch (e) {
    debugPrint('Supabase initialization error (pastikan URL & Key sudah diisi): $e');
  }

  runApp(
    const ProviderScope(
      child: GalonDekatApp(),
    ),
  );
}

class GalonDekatApp extends StatelessWidget {
  const GalonDekatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GalonDekat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}
