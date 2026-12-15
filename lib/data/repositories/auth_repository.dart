import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  // Utilisateur actuellement connecté
  User? get currentUser => _client.auth.currentUser;

  // Écouter les changements de connexion
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // Connexion
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Création de compte
  Future<AuthResponse> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    return await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
      },
    );
  }

  // Déconnexion
  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}
