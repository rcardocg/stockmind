import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';

class TemporaryPasswordScreen extends StatefulWidget {
  const TemporaryPasswordScreen({super.key, required this.onChanged});

  final VoidCallback onChanged;

  @override
  State<TemporaryPasswordScreen> createState() =>
      _TemporaryPasswordScreenState();
}

class _TemporaryPasswordScreenState extends State<TemporaryPasswordScreen> {
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false;
  String error = '';

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (password.text.length < 8 || password.text != confirmation.text) {
      setState(
        () => error = password.text.length < 8
            ? 'Use al menos 8 caracteres.'
            : 'Las contraseñas no coinciden.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final client = Supabase.instance.client;
      await client.functions.invoke(
        'change-temporary-password',
        body: {'new_password': password.text},
      );
      await client.auth.refreshSession();
      if (mounted) widget.onChanged();
    } catch (_) {
      if (mounted) setState(() => error = 'No se pudo cambiar la contraseña.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.password_rounded,
                    size: 44,
                    color: AppTheme.colors(context).primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Crea tu contraseña',
                    textAlign: TextAlign.center,
                    style: AppTheme.styles(context).sectionTitle,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'La contraseña entregada por el hospital es temporal.',
                    textAlign: TextAlign.center,
                    style: AppTheme.styles(context).supportingText,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Nueva contraseña',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmation,
                    obscureText: true,
                    onSubmitted: (_) => submit(),
                    decoration: const InputDecoration(
                      labelText: 'Confirmar contraseña',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      error,
                      style: TextStyle(color: AppTheme.colors(context).error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(busy ? 'Guardando…' : 'Cambiar contraseña'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
