import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';
import 'edit_profile_screen.dart';
import 'edit_password_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get('/user/profile', withAuth: true);
      final userData = Map<String, dynamic>.from(response['data'] ?? {});
      final vendeurData = Map<String, dynamic>.from(userData['vendeur'] ?? {});

      if (!mounted) return;
      setState(() {
        _profile = {
          'name': userData['name'] ?? '',
          'email': userData['email'] ?? '',
          'phone': vendeurData['phone'] ?? userData['phone'] ?? '',
          'address': vendeurData['address'] ?? userData['address'] ?? '',
          'city': vendeurData['city'] ?? '',
          'country': vendeurData['country'] ?? '',
          'company_name': vendeurData['company_name'] ?? userData['name'] ?? '',
          'role': userData['role'] ?? 'Utilisateur',
          'created_at': userData['created_at'],
          'is_verified': userData['is_verified'] ??
              userData['email_verified_at'] != null,
          'avatar': userData['avatar'],
          'is_seller': userData['vendeur'] != null,
        };
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.displayMessage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur inattendue lors du chargement du profil.';
        _isLoading = false;
      });
    }
  }

  Future<void> _onProfileUpdated() async {
    await _fetchProfile();
  }

Future<void> _logout() async {
  // 1. Confirmation
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.logout_rounded, color: AppColors.red, size: 22),
          SizedBox(width: 8),
          Text('Se déconnecter'),
        ],
      ),
      content: const Text('Êtes-vous sûr de vouloir vous déconnecter ?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.red,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Déconnexion'),
        ),
      ],
    ),
  );

  if (confirm != true || !mounted) return;

  // 2. Afficher un loader pendant la déconnexion
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(
      child: CircularProgressIndicator(color: AppColors.orange),
    ),
  );

  try {
    // 3. 🌐 Appeler le backend pour invalider le token
    await ApiClient.post(
      '/logout',
      {},
      withAuth: true, // 👈 envoie le Bearer token
    );
  } on ApiException catch (e) {
    // Si l'appel échoue, on log mais on continue la déconnexion locale
    debugPrint('⚠️ Erreur lors de la déconnexion backend: ${e.message}');
  } catch (e) {
    debugPrint('⚠️ Erreur inattendue: $e');
  }

  // 4. 🔐 Nettoyer le stockage local (quoi qu'il arrive)
  await ApiClient.clearToken();
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove('user_data');
  await prefs.remove('access_token');

  // 5. Fermer le loader
  if (!mounted) return;
  Navigator.of(context, rootNavigator: true).pop();

  // 6. ✅ Message de succès
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Déconnexion réussie. À bientôt !'),
      backgroundColor: Colors.green,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 2),
    ),
  );

  // 7. 🏠 Redirection vers la page d'accueil (pile vidée)
  if (!mounted) return;
  Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
}

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'Non spécifié';
    try {
      final date = DateTime.parse(iso).toLocal();
      return DateFormat('dd MMMM yyyy', 'fr_FR').format(date);
    } catch (_) {
      return 'Non spécifié';
    }
  }

  String _initials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _profile == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.orange),
      );
    }

    if (_error != null && _profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.error_outline,
                    color: Colors.red.shade400, size: 32),
              ),
              const SizedBox(height: 16),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.grey)),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _fetchProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    final p = _profile!;
    final isSeller = p['is_seller'] == 1;
    final isVerified = p['is_verified'] == 1;
    final role = p['role']?.toString().toLowerCase() ?? '';

    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: _fetchProfile,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ─── Header ───
            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.black, AppColors.blackSoft],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppColors.orange, width: 3),
                          ),
                          child: CircleAvatar(
                            radius: 43,
                            backgroundColor: Colors.blue.shade50,
                            backgroundImage: p['avatar'] != null &&
                                    p['avatar'].toString().isNotEmpty
                                ? NetworkImage(
                                    '${p['avatar']}')
                                : null,
                            child: p['avatar'] == null ||
                                    p['avatar'].toString().isEmpty
                                ? Text(
                                    _initials(p['name']?.toString()),
                                    style: TextStyle(
                                      color: Colors.blue.shade700,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppColors.black, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              color: Colors.white, size: 15),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      p['company_name']?.toString() ?? p['name']?.toString() ?? '',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    Text(
                       role,
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.7)),
                    ),
                    const SizedBox(height: 14),
                    if (isVerified)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.green.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.green.withOpacity(0.4)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded,
                                color: AppColors.green, size: 14),
                            SizedBox(width: 4),
                            Text('Vérifié',
                                style: TextStyle(
                                    color: AppColors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // ─── Stats ───
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                          child: _ProfileStat(
                              value: '—', label: 'Livraisons')),
                      const _StatDivider(),
                      Expanded(
                          child: _ProfileStat(value: '—', label: 'Note')),
                      const _StatDivider(),
                      Expanded(
                        child: _ProfileStat(
                          value: _computeSeniority(p['created_at']?.toString()),
                          label: 'Ancienneté',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Infos boutique ───
            const SliverToBoxAdapter(
              child: _SectionTitle(title: 'Informations'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    children: [
                      _ProfileTile(
                        icon: Icons.store_rounded,
                        title: 'Modifier le profil',
                        subtitle: isSeller
                            ? 'Nom, adresse, société'
                            : 'Nom, téléphone, email',
                        onTap: () async {
                          final updated = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EditProfileScreen(
                                profile: _profile!,
                                isSeller: isSeller,
                              ),
                            ),
                          );
                          if (updated == true) _onProfileUpdated();
                        },
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.phone_rounded,
                        title: 'Téléphone',
                        subtitle: (p['phone']?.toString() ?? '').isNotEmpty
                            ? p['phone'].toString()
                            : 'Non renseigné',
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.email_rounded,
                        title: 'Email',
                        subtitle: p['email']?.toString() ?? 'Non renseigné',
                      ),
                      if (isSeller &&
                          (p['address']?.toString() ?? '').isNotEmpty) ...[
                        const _TileDivider(),
                        _ProfileTile(
                          icon: Icons.location_on_rounded,
                          title: 'Adresse',
                          subtitle:
                              '${p['address']}, ${p['city']}, ${p['country']}',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // ─── Paramètres ───
            const SliverToBoxAdapter(
              child: _SectionTitle(title: 'Paramètres'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    children: [
                      _ProfileTile(
                        icon: Icons.notifications_rounded,
                        title: 'Notifications',
                        subtitle: 'Gérer les alertes',
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.language_rounded,
                        title: 'Langue',
                        subtitle: 'Français',
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.lock_rounded,
                        title: 'Sécurité',
                        subtitle: 'Changer le mot de passe',
                        onTap: () async {
                          final changed = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const EditPasswordScreen(),
                            ),
                          );
                          if (changed == true && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Mot de passe modifié avec succès'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Aide ───
            const SliverToBoxAdapter(
              child: _SectionTitle(title: 'Aide & support'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: const Column(
                    children: [
                      _ProfileTile(
                        icon: Icons.help_outline_rounded,
                        title: 'Centre d\'aide',
                        subtitle: 'FAQ et guides',
                      ),
                      _TileDivider(),
                      _ProfileTile(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Contacter le support',
                        subtitle: 'Réponse sous 24h',
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Déconnexion ───
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                child: InkWell(
                  onTap: _logout,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.red.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.red.withOpacity(0.2)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout_rounded,
                            color: AppColors.red, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Se déconnecter',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.red),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _computeSeniority(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return '—';
    try {
      final date = DateTime.parse(createdAt).toLocal();
      final diff = DateTime.now().difference(date);
      final years = (diff.inDays / 365).floor();
      if (years >= 1) return '$years an${years > 1 ? 's' : ''}';
      final months = (diff.inDays / 30).floor();
      if (months >= 1) return '$months mois';
      return '${diff.inDays} j';
    } catch (_) {
      return '—';
    }
  }
}

class _ProfileStat extends StatelessWidget {
  final String value;
  final String label;
  const _ProfileStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.black)),
        const SizedBox(height: 3),
        Text(label,
            style: const TextStyle(fontSize: 11, color: AppColors.grey)),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 30, color: AppColors.greyLight);
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Text(title,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.grey)),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.orangeLight,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppColors.orange, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.black)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.grey)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.grey, size: 20),
          ],
        ),
      ),
    );
  }
}

class _TileDivider extends StatelessWidget {
  const _TileDivider();
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 66),
      child: Container(height: 1, color: AppColors.greyLight),
    );
  }
}