import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:delivo/services/api_client.dart'; // 👈 adapte le chemin si besoin

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color orange = Color(0xFFFF7A00);

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  // Erreurs de validation par champ (format Laravel)
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Détecte le rôle à partir de la réponse backend.
  /// Priorité : 1) seller présent → vendeur, 2) rôle dans user.roles, 3) défaut driver
  String _detectRole(Map<String, dynamic> data) {
    // 1. Si seller est fourni → vendeur
    if (data['seller'] != null && data['seller'] is Map) {
      return 'seller';
    }

    // 2. Si on a des rôles dans user.roles, on regarde les slugs
    final user = data['user'];
    if (user != null && user['roles'] is List) {
      final roles = user['roles'] as List;
      for (final role in roles) {
        final slug = role['slug']?.toString().toLowerCase() ?? '';
        final name = role['name']?.toString().toLowerCase() ?? '';
        if (slug.contains('seller') || name.contains('vendeur')) return 'seller';
        if (slug.contains('driver') || name.contains('livreur')) return 'driver';
      }
    }

    // 3. Permissions (fallback)
    final permissions = data['permissions'];
    if (permissions is List) {
      final slugs = permissions.map((p) => p.toString().toLowerCase()).toList();
      if (slugs.any((s) => s.contains('seller'))) return 'seller';
      if (slugs.any((s) => s.contains('driver'))) return 'driver';
    }

    return 'driver'; // défaut
  }

  InputDecoration _inputDecoration({
    String? hint,
    Widget? suffixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
      errorText: errorText,
      errorStyle: const TextStyle(fontSize: 12),
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: orange, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      suffixIcon: suffixIcon,
    );
  }

  /// 🔌 Appel à l'API de connexion Laravel Sanctum.
  Future<void> _handleLogin() async {
    // Reset des erreurs locales
    setState(() {
      _emailError = null;
      _passwordError = null;
    });

    final String email = _emailController.text.trim();
    final String password = _passwordController.text;

    // Validation locale rapide
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        if (email.isEmpty) _emailError = 'L\'email est requis.';
        if (password.isEmpty) _passwordError = 'Le mot de passe est requis.';
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Appel au backend via ton ApiClient
      final response = await ApiClient.post(
        '/login',
        {
          'email': email,
          'password': password,
        },
      );

      // ─── Extraction des données ───────────────────────
      final String accessToken = response['access_token'] ?? '';
      final Map<String, dynamic> data =
          Map<String, dynamic>.from(response['data'] ?? {});

      // Sauvegarde du token
      await ApiClient.saveToken(accessToken);

      // Sauvegarde des données utilisateur (pour usage global)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_data', jsonEncode(data));

      if (!mounted) return;

      // ─── Redirection selon le rôle ───────────────────
      final String role = _detectRole(data);
      String targetRoute;
      if (role == 'seller') {
        targetRoute = '/seller/dashboard';
      } else {
        targetRoute = '/driver/dashboard';
      }

      // Affiche un message de succès
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response['message'] ?? 'Connexion réussie'),
          backgroundColor: Colors.green.shade400,
          behavior: SnackBarBehavior.floating,
        ),
      );

      // Navigation (en vide la pile)
      Navigator.pushNamedAndRemoveUntil(
        context,
        targetRoute,
        (route) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      // ─── Gestion des erreurs de validation Laravel ───
      if (e.isValidationError && e.validationErrors != null) {
        setState(() {
          _emailError = e.getFieldError('email');
          _passwordError = e.getFieldError('password');
        });

        // S'il y a une erreur générale qui n'est pas attachée à un champ
        final otherErrors = e.getAllFieldErrors()
          ..remove('email')
          ..remove('password');
        if (otherErrors.isNotEmpty) {
          _showError(otherErrors.values.first);
        }
      } else if (e.isUnauthorized) {
        // 401 : identifiants incorrects (message du backend)
        _showError(e.userFriendlyMessage ?? 'Email ou mot de passe incorrect.');
      } else {
        // Autres erreurs (réseau, 500, etc.)
        _showError(e.userFriendlyMessage ?? e.displayMessage);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade400,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              const Text(
                'Bienvenue !',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Connectez-vous à votre compte',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 32),

              // ===== Email =====
              const Text(
                'Email',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                enabled: !_isLoading,
                onChanged: (_) => setState(() => _emailError = null),
                decoration: _inputDecoration(
                  hint: 'exemple@email.com',
                  errorText: _emailError,
                ),
              ),
              const SizedBox(height: 20),

              // ===== Mot de passe =====
              const Text(
                'Mot de passe',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                enabled: !_isLoading,
                onChanged: (_) => setState(() => _passwordError = null),
                decoration: _inputDecoration(
                  hint: '••••••••',
                  errorText: _passwordError,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.grey.shade500,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // ===== Mot de passe oublié =====
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _isLoading
                      ? null
                      : () {
                          Navigator.pushNamed(context, '/forgot-password');
                        },
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Mot de passe oublié ?',
                    style: TextStyle(
                      color: orange,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ===== Bouton Se connecter =====
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: orange.withOpacity(0.6),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Se connecter',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
              const SizedBox(height: 28),

              // ===== Séparateur =====
              Row(
                children: [
                  Expanded(child: Divider(color: Colors.grey.shade300)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'ou continuer avec',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade500),
                    ),
                  ),
                  Expanded(child: Divider(color: Colors.grey.shade300)),
                ],
              ),
              const SizedBox(height: 20),

              // ===== Boutons sociaux =====
              Row(
                children: [
                  Expanded(
                    child: _SocialButton(
                      icon: const FaIcon(FontAwesomeIcons.google,
                          color: Color(0xFF4285F4), size: 20),
                      onTap: _isLoading ? () {} : () {/* TODO Google */},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SocialButton(
                      icon: const FaIcon(FontAwesomeIcons.facebook,
                          color: Color(0xFF1877F2), size: 20),
                      onTap: _isLoading ? () {} : () {/* TODO Facebook */},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SocialButton(
                      icon: const FaIcon(FontAwesomeIcons.apple,
                          color: Colors.black, size: 22),
                      onTap: _isLoading ? () {} : () {/* TODO Apple */},
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // ===== Lien vers inscription =====
              Center(
                child: TextButton(
                  onPressed: _isLoading
                      ? null
                      : () {
                          Navigator.pushNamed(context, '/welcome');
                        },
                  child: Text.rich(
                    TextSpan(
                      text: 'Pas encore de compte ? ',
                      style: TextStyle(
                          color: Colors.grey.shade700, fontSize: 14),
                      children: const [
                        TextSpan(
                          text: 'S\'inscrire',
                          style: TextStyle(
                            color: orange,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;

  const _SocialButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Center(child: icon),
      ),
    );
  }
}