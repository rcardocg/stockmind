/// ═════════════════════════════════════════════
/// FILE: main.dart
/// PURPOSE: Punto de entrada principal de la aplicación StockMind
/// STATUS: READY (Fase 2 - Conexión a Supabase + Riverpod)
/// NEXT PHASE: Migrar navegación a GoRouter con rutas protegidas en Fase 3
/// ═════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'providers/development_provider.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_env.dart';
import 'config/theme.dart';
import 'config/theme_preference.dart';
import 'navigation/app_router.dart';
import 'navigation/route_names.dart';
import 'providers/auth_provider.dart';
import 'repositories/organization_repository.dart';
import 'screens/auth/login_screen.dart';

Future<void> main() async {
  // ┌─────────────────────────────────────┐
  // │ STOCKMIND - ENTRY POINT             │
  // │ Status: Fase 2 - Supabase + Riverpod│
  // └─────────────────────────────────────┘
  WidgetsFlutterBinding.ensureInitialized();

  await themePreference.load();
  await AppEnv.load();

  await Supabase.initialize(
    url: AppEnv.supabaseUrl,
    publishableKey: AppEnv.supabaseAnonKey,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUriPredicate: (uri) {
        final fragment = Uri.splitQueryString(uri.fragment);
        if (uri.queryParameters['stockmind_recovery'] == '1' ||
            fragment['type'] == 'recovery')
          LoginScreen.recovering = true;
        return [
          'access_token',
          'code',
          'error',
          'error_code',
          'error_description',
        ].any(
          (key) =>
              uri.queryParameters.containsKey(key) || fragment.containsKey(key),
        );
      },
    ),
  );

  runApp(const ProviderScope(child: StockMindApp()));
}

class StockMindApp extends ConsumerStatefulWidget {
  const StockMindApp({super.key});

  @override
  ConsumerState<StockMindApp> createState() => _StockMindAppState();
}

class _StockMindAppState extends ConsumerState<StockMindApp> {
  final navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? subscription;
  @override
  void initState() {
    super.initState();
    subscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      event,
    ) {
      if (event.event == AuthChangeEvent.signedOut ||
          event.event == AuthChangeEvent.passwordRecovery) {
        if (event.event == AuthChangeEvent.passwordRecovery) {
          LoginScreen.recovering = true;
        }
        OrganizationRepository.current = null;
        OrganizationRepository.registrationDoctor = null;
        ref.read(organizationContextProvider.notifier).state = null;
        ref.read(authProvider.notifier).loadCurrentUser();
        navigatorKey.currentState?.pushNamedAndRemoveUntil(
          RouteNames.LOGIN,
          (_) => false,
        );
      }
    }, onError: (Object error) {});
    // restaura sesión previa al arranque
    Future.microtask(() => ref.read(authProvider.notifier).loadCurrentUser());
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themePreference,
      builder: (context, _) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'StockMind',
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: themePreference.mode,
        themeAnimationDuration:
            WidgetsBinding
                .instance
                .platformDispatcher
                .accessibilityFeatures
                .disableAnimations
            ? Duration.zero
            : AppTheme.motionDuration,
        // La BD aplica RLS; las rutas también exigen un módulo autorizado.
        initialRoute: RouteNames.LOGIN,
        routes: AppRouter.routes,
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          // Reserve the system navigation area for every route, including dialogs.
          // SafeArea removes the consumed padding; nested SafeAreas do not add it twice.
          // Keyboard insets stay intact so each Scaffold/Dialog can resize normally.
          final safeContent = SafeArea(
            top: true,
            left: false,
            right: false,
            child: Semantics(container: true, child: child ?? const SizedBox()),
          );
          final developmentRole = ref.watch(developmentRoleProvider);
          if (!kDebugMode || developmentRole == null) return safeContent;
          return Column(
            children: [
              Material(
                color: AppTheme.colors(context).primarySoft,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'DEV · ${developmentRole.name} · Visualización',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.colors(context).textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              navigatorKey.currentState?.pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const LoginScreen(
                                    showDevelopmentAccess: true,
                                  ),
                                ),
                                (_) => false,
                              ),
                          child: const Text('Cambiar perfil'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: safeContent),
            ],
          );
        },
      ),
    );
  }
}
