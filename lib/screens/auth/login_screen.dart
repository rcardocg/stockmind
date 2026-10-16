/// FILE: login_screen.dart
/// PURPOSE: Supabase Auth: login, registro, confirmación y recuperación.
/// STATUS: READY
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../repositories/organization_repository.dart';
import '../organization/organization_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.registerInitially = false});
  final bool registerInitially;
  static bool recovering = false;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final email = TextEditingController(), password = TextEditingController();
  StreamSubscription<AuthState>? subscription;
  bool register = false, busy = false, recovery = false;
  bool obscurePassword = true;
  String message = '';
  static const redirect = String.fromEnvironment('AUTH_REDIRECT_URL');
  SupabaseClient get client => Supabase.instance.client;
  @override
  void initState() {
    super.initState();
    recovery = LoginScreen.recovering;
    register = widget.registerInitially;
    subscription = client.auth.onAuthStateChange.listen(
      (event) {
        if (!mounted) return;
        if (event.event == AuthChangeEvent.signedOut) {
          OrganizationRepository.current = null;
          ref.read(organizationContextProvider.notifier).state = null;
        }
        setState(() {
          if (event.event == AuthChangeEvent.passwordRecovery) {
            recovery = true;
            LoginScreen.recovering = true;
          }
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => message = '$e');
      },
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => message = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (client.auth.currentSession != null && !recovery)
      return const OrganizationScreen();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.authBackgroundGradient,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppTheme.borderSubtle),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  gradient: AppTheme.primaryGradient,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.inventory_2_rounded,
                                  size: 34,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'StockMind',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                recovery
                                    ? 'Restablecer contraseña'
                                    : register
                                    ? 'Crear cuenta'
                                    : 'Gestión Modular de Almacén y Clínica',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (!recovery)
                          TextField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Correo electrónico',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            autofillHints: const [AutofillHints.email],
                          ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: password,
                          obscureText: obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: obscurePassword
                                  ? 'Mostrar contraseña'
                                  : 'Ocultar contraseña',
                              icon: Icon(
                                obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () => setState(
                                () => obscurePassword = !obscurePassword,
                              ),
                            ),
                          ),
                          autofillHints: [
                            register
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: busy
                              ? null
                              : () => run(() async {
                                  if (recovery) {
                                    await client.auth.updateUser(
                                      UserAttributes(password: password.text),
                                    );
                                    if (mounted)
                                      setState(() => recovery = false);
                                    LoginScreen.recovering = false;
                                  } else if (register) {
                                    await client.auth.signUp(
                                      email: email.text.trim(),
                                      password: password.text,
                                      emailRedirectTo: redirect.isEmpty
                                          ? null
                                          : redirect,
                                    );
                                    if (mounted)
                                      setState(
                                        () => message = 'Revisa tu correo y confirma la cuenta antes de iniciar sesión.',
                                      );
                                  } else {
                                    await client.auth.signInWithPassword(
                                      email: email.text.trim(),
                                      password: password.text,
                                    );
                                  }
                                }),
                          child: Text(
                            busy
                                ? 'Procesando…'
                                : recovery
                                ? 'Guardar contraseña'
                                : register
                                ? 'Registrarme'
                                : 'Iniciar sesión',
                          ),
                        ),
                        if (!recovery)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() => register = !register),
                            child: Text(
                              register ? 'Ya tengo cuenta' : 'Crear una cuenta',
                            ),
                          ),
                        if (!recovery)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => run(() async {
                                    await client.auth.resetPasswordForEmail(
                                      email.text.trim(),
                                      redirectTo:
                                          (redirect.isNotEmpty || kIsWeb)
                                          ? Uri.parse(
                                                  redirect.isNotEmpty
                                                      ? redirect
                                                      : Uri.base.toString(),
                                                )
                                                .replace(
                                                  fragment: '',
                                                  queryParameters: {
                                                    ...Uri.parse(
                                                      redirect.isNotEmpty
                                                          ? redirect
                                                          : Uri.base.toString(),
                                                    ).queryParameters,
                                                    'stockmind_recovery': '1',
                                                  },
                                                )
                                                .toString()
                                          : null,
                                    );
                                    if (mounted)
                                      setState(
                                        () => message = 'Revisa tu correo para recuperar tu contraseña.',
                                      );
                                  }),
                            child: const Text('Olvidé mi contraseña'),
                          ),
                        if (message.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceSecondary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              message,
                              semanticsLabel: message,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
