/// ═════════════════════════════════════════════
/// FILE: main.dart
/// PURPOSE: Punto de entrada principal de la aplicación StockMind
/// STATUS: READY (Fase 2 - Conexión a Supabase + Riverpod)
/// NEXT PHASE: Migrar navegación a GoRouter con rutas protegidas en Fase 3
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_env.dart';
import 'config/theme.dart';
import 'navigation/app_router.dart';
import 'navigation/route_names.dart';
import 'providers/auth_provider.dart';

Future<void> main() async {
  // ┌─────────────────────────────────────┐
  // │ STOCKMIND - ENTRY POINT             │
  // │ Status: Fase 2 - Supabase + Riverpod│
  // └─────────────────────────────────────┘
  WidgetsFlutterBinding.ensureInitialized();

  await AppEnv.load();

  await Supabase.initialize(
    url: AppEnv.supabaseUrl,
    publishableKey: AppEnv.supabaseAnonKey,
  );

  runApp(const ProviderScope(child: StockMindApp()));
}

class StockMindApp extends ConsumerStatefulWidget {
  const StockMindApp({super.key});

  @override
  ConsumerState<StockMindApp> createState() => _StockMindAppState();
}

class _StockMindAppState extends ConsumerState<StockMindApp> {
  @override
  void initState() {
    super.initState();
    // restaura sesión previa al arranque
    Future.microtask(() => ref.read(authProvider.notifier).loadCurrentUser());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StockMind',
      theme: AppTheme.lightTheme(),
      // NOTE: Rutas protegidas individualmente con AuthGuard en Fase 3 (GoRouter)
      initialRoute: RouteNames.LOGIN,
      routes: AppRouter.routes,
      debugShowCheckedModeBanner: false,
    );
  }
}