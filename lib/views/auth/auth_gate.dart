import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/auth_viewmodel.dart';
import '../main_shell.dart';
import 'login_view.dart';
import 'register_view.dart';

/// Point d'entrée de l'application :
/// - connecté : l'application ;
/// - sinon : d'abord la création de compte, avec un lien « Se connecter ».
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _showLogin = false;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    return StreamBuilder(
      stream: auth.authStateChanges,
      builder: (context, snapshot) {
        final isAuthenticated = !auth.isRegistering &&
            (snapshot.data?.session != null || auth.currentUser != null);

        if (isAuthenticated) {
          return const MainShell();
        }

        if (_showLogin) {
          return LoginView(
            onGoToRegister: () => setState(() => _showLogin = false),
          );
        }

        return RegisterView(
          onGoToLogin: () => setState(() => _showLogin = true),
        );
      },
    );
  }
}
