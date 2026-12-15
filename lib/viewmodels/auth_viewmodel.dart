import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  final AuthRepository _repository;

  AuthViewModel(this._repository);

  bool isLoading = false;
  String? errorMessage;

  /// Vrai pendant la création d'un compte : l'application reste sur
  /// l'écran de connexion, même si Supabase ouvre une session automatique.
  bool isRegistering = false;

  User? get currentUser => _repository.currentUser;

  Stream<AuthState> get authStateChanges => _repository.authStateChanges;

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.signIn(
        email: email,
        password: password,
      );
      return true;
    } on AuthException catch (error) {
      errorMessage = _frenchMessage(error.message);
      return false;
    } catch (error) {
      errorMessage = 'Une erreur est survenue : $error';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Messages de Supabase traduits pour l'utilisateur.
  String _frenchMessage(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid login credentials')) {
      return 'E-mail ou mot de passe incorrect. Utilisez les informations '
          'saisies lors de la création du compte.';
    }
    if (m.contains('email not confirmed')) {
      return 'Adresse e-mail non confirmée. Ouvrez le message reçu pour '
          'confirmer votre compte.';
    }
    if (m.contains('already registered')) {
      return 'Un compte existe déjà avec cet e-mail.';
    }
    return message;
  }

  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    isLoading = true;
    isRegistering = true;
    errorMessage = null;
    notifyListeners();

    try {
      final response = await _repository.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );

      // Supabase renvoie un utilisateur sans identité si l'e-mail existe déjà.
      final identities = response.user?.identities;
      if (identities != null && identities.isEmpty) {
        errorMessage = 'Un compte existe déjà avec cet e-mail.';
        return false;
      }

      // La création ne connecte pas : l'utilisateur doit se connecter
      // ensuite avec l'e-mail et le mot de passe qu'il vient de créer.
      if (response.session != null || _repository.currentUser != null) {
        await _repository.signOut();
      }
      return true;
    } on AuthException catch (error) {
      errorMessage = _frenchMessage(error.message);
      return false;
    } catch (error) {
      errorMessage = 'Une erreur est survenue : $error';
      return false;
    } finally {
      isRegistering = false;
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.signOut();
    } on AuthException catch (error) {
      errorMessage = error.message;
    } catch (error) {
      errorMessage = 'Erreur de déconnexion : $error';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
