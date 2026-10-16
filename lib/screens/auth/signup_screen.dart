/// FILE: signup_screen.dart
/// PURPOSE: Entrada única a Supabase Auth.
/// STATUS: READY
library;

import 'package:flutter/material.dart';

import 'login_screen.dart';

class SignupScreen extends StatelessWidget {
  const SignupScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      const LoginScreen(registerInitially: true);
}
