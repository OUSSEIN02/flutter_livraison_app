import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  // 🔧 Remplace par l'URL de ton backend
  static const String baseUrl = 'https://unmanipulable-creedless-pedro.ngrok-free.dev/api';

  /// Connexion de l'utilisateur.
  /// Retourne un Map contenant `user`, `token` et `role` en cas de succès,
  /// ou un message d'erreur en cas d'échec.
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'identifier': identifier, // peut être email ou téléphone
          'password': password,
        }),
      );

      final Map<String, dynamic> data = jsonDecode(response.body);

      // 🔧 Adapte ces codes selon ton backend
      if (response.statusCode == 200 || response.statusCode == 201) {
        final String token = data['token'] ?? data['access_token'] ?? '';
        final Map<String, dynamic> user = Map<String, dynamic>.from(data['user'] ?? {});
        final String role = user['role'] ?? ''; // ex: 'seller' ou 'driver'

        // Sauvegarder le token et les infos utilisateur
        await _saveSession(token, user);

        return {
          'success': true,
          'token': token,
          'user': user,
          'role': role,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Identifiants incorrects.',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Erreur de connexion au serveur. Vérifiez votre internet.',
      };
    }
  }

  /// Sauvegarde le token et les infos utilisateur.
  Future<void> _saveSession(String token, Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setString('user', jsonEncode(user));
  }

  /// Déconnexion.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
  }

  /// Vérifie si un utilisateur est déjà connecté.
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final userStr = prefs.getString('user');

    if (token == null || userStr == null) return null;

    return {
      'token': token,
      'user': jsonDecode(userStr),
    };
  }
}