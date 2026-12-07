/// FILE: login_screen.dart
/// PURPOSE: Supabase Auth: login, registro, confirmación y recuperación.
/// STATUS: READY
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../utils/password_recovery.dart';
import '../../repositories/organization_repository.dart';
import '../organization/organization_screen.dart';
import 'temporary_password_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.registerInitially = false});
  final bool registerInitially;
  static bool recovering = false;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final email = TextEditingController(),
      password = TextEditingController(),
      firstName = TextEditingController(),
      lastName = TextEditingController();
  StreamSubscription<AuthState>? subscription;
  bool register = false, busy = false, recovery = false;
  bool obscurePassword = true;
  String message = '';
  final messageKey = GlobalKey();
  static const loginError =
      'Verifique que su correo y su contraseña hayan sido escritos correctamente';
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
        if (mounted) {
          setState(
            () => message =
                'No se pudo completar la autenticación. Intenta nuevamente.',
          );
        }
      },
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    email.dispose();
    password.dispose();
    firstName.dispose();
    lastName.dispose();
    super.dispose();
  }

  Future<void> run(
    Future<void> Function() action, {
    bool signingIn = false,
  }) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await action();
    } catch (e) {
      if (mounted)
        setState(
          () => message = signingIn
              ? loginError
              : e is AuthException
              ? switch (e.code) {
                  'user_already_exists' || 'email_exists' => 'La cuenta ya existe. Inicia sesión para continuar con tu empresa.',
                  'email_not_confirmed' =>
                    'Confirma tu correo antes de iniciar sesión.',
                  'over_email_send_rate_limit' || 'over_request_rate_limit' => 'Se alcanzó el límite de solicitudes. Espera antes de intentarlo de nuevo.',
                  _ => 'No se pudo completar la solicitud. Revisa tus datos e intenta nuevamente.',
                }
              : 'No se pudo completar la solicitud. Intenta nuevamente.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
      if (mounted && message.isNotEmpty)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final target = messageKey.currentContext;
          if (mounted && target != null) Scrollable.ensureVisible(target);
        });
    }
  }

  Future<void> submit() async {
    if (busy) return;
    await run(() async {
      if (recovery) {
        await client.auth.updateUser(UserAttributes(password: password.text));
        if (mounted) setState(() => recovery = false);
        LoginScreen.recovering = false;
      } else if (register) {
        if (firstName.text.trim().isEmpty || lastName.text.trim().isEmpty) {
          throw StateError('Ingresa tu nombre y apellido para continuar.');
        }
        final response = await client.auth.signUp(
          email: email.text.trim(),
          password: password.text,
          data: {
            'first_name': firstName.text.trim(),
            'last_name': lastName.text.trim(),
          },
          emailRedirectTo: redirect.isEmpty ? null : redirect,
        );
        if (response.user == null)
          throw StateError(
            'Auth no confirmó el registro. No se creó ninguna empresa.',
          );
        if (mounted)
          setState(
            () => message = response.session != null
                ? 'Cuenta registrada correctamente.'
                : 'Revisa tu correo y confirma la cuenta antes de iniciar sesión. '
                      'Si ya tienes cuenta, inicia sesión para continuar con el registro de tu empresa.',
          );
      } else {
        await client.auth.signInWithPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    }, signingIn: !register && !recovery);
  }

  @override
  Widget build(BuildContext context) {
    if (client.auth.currentUser?.appMetadata['must_change_password'] == true &&
        !recovery) {
      return TemporaryPasswordScreen(
        onChanged: () {
          if (mounted) setState(() {});
        },
      );
    }
    if (client.auth.currentSession != null && !recovery)
      return const OrganizationScreen();
    const stockyBg = Color(0xFFB4D9F7);
    return Scaffold(
      body: Stack(
        children: [
          // ── Fondo completo ──────────────────────────────────────
          Container(color: stockyBg),
          // ── Stocky esquina inferior izquierda ───────────────────
          Positioned(
            bottom: 0,
            left: 0,
            child: Image.asset(
              'img/stocky_xmas.jpg',
              height: 280,
              fit: BoxFit.contain,
            ),
          ),
          // ── Formulario centrado ─────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Card(
                    elevation: 8,
                    shadowColor: Colors.black26,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Column(
                          children: [
                            Text(
                              'StockMind',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.colors(context).textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              recovery
                                  ? 'Restablecer contraseña'
                                  : register
                                  ? 'Crear cuenta'
                                  : 'Gestión Modular de Almacén y Clínica',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.colors(context).textSecondary,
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
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Correo electrónico',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            autofillHints: const [AutofillHints.email],
                          ),
                        if (register) ...[
                          const SizedBox(height: 16),
                          TextField(
                            controller: firstName,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nombre',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            autofillHints: const [AutofillHints.givenName],
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: lastName,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Apellido',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            autofillHints: const [AutofillHints.familyName],
                          ),
                        ],
                        const SizedBox(height: 16),
                        TextField(
                          controller: password,
                          obscureText: obscurePassword,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => submit(),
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
                          onPressed: busy ? null : submit,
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
                                    await requestPasswordRecovery(
                                      email.text.trim(),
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
                            key: messageKey,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.colors(context).surfaceSecondary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              message,
                              semanticsLabel: message,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.colors(context).textPrimary,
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
        ],
      ),
    );
  }
}
