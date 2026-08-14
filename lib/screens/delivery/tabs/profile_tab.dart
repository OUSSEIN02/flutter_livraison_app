import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';
import 'edit_profile_screen.dart';
import 'edit_password_screen.dart';

enum DocStatus { verified, pending, missing }

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _livreurData;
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
      final response = await ApiClient.get('/livreur/profile', withAuth: true);
      final userData = Map<String, dynamic>.from(response['data'] ?? {});
      final livreurData = Map<String, dynamic>.from(userData['livreur'] ?? {});

      if (!mounted) return;
      setState(() {
        _profile = {
          'name': userData['name'] ?? '',
          'email': userData['email'] ?? '',
          'phone': livreurData['phone'] ?? userData['phone'] ?? '',
          'address': livreurData['address'] ?? userData['address'] ?? '',
          'city': livreurData['city'] ?? '',
          'country': livreurData['country'] ?? '',
          'role': userData['role'] ?? 'Livreur',
          'created_at': userData['created_at'],
          'is_verified': userData['is_verified'] ??
              userData['email_verified_at'] != null,
          'avatar': userData['avatar'],
          'is_livreur': userData['livreur'] != null,
          // Stats
          'total_livraisons': livreurData['total_livraisons'] ?? 0,
          'note_moyenne': livreurData['note_moyenne'] ?? 0,
          'taux_acceptation': livreurData['taux_acceptation'] ?? 0,
        };
        _livreurData = {
          'numero_plaque': livreurData['numero_plaque'] ?? '',
          'etat_moto': livreurData['etat_moto'] ?? '',
          'experience': livreurData['experience'] ?? '',
          'zones_livraison': livreurData['zones_livraison'] ?? '',
          'status': livreurData['status'] ?? '',
          'photo_identite_path': livreurData['photo_identite_path'] ?? '',
          'photo_piece_identite_path':
              livreurData['photo_piece_identite_path'] ?? '',
          'photo_moto_path': livreurData['photo_moto_path'] ?? '',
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

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: AppColors.orange),
      ),
    );

    try {
      await ApiClient.post('/logout', {}, withAuth: true);
    } on ApiException catch (e) {
      debugPrint('⚠️ Erreur lors de la déconnexion backend: ${e.message}');
    } catch (e) {
      debugPrint('⚠️ Erreur inattendue: $e');
    }

    await ApiClient.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
    await prefs.remove('access_token');

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Déconnexion réussie. À bientôt !'),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );

    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (r) => false);
  }

  String _initials(String? name) {
    if (name == null || name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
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


  String _formatZones(dynamic zones) {
  if (zones == null) return 'Non renseigné';
  
  try {
    // Cas 1 : C'est déjà une List (parsée par le backend)
    List<dynamic> zonesList;
    if (zones is List) {
      zonesList = zones;
    } 
    // Cas 2 : C'est une String JSON, on la parse
    else if (zones is String && zones.isNotEmpty) {
      zonesList = jsonDecode(zones) as List;
    } else {
      return 'Non renseigné';
    }

    if (zonesList.isEmpty) return 'Non renseigné';

    // Formater selon le contenu
    return zonesList.map((zone) {
      if (zone is Map) {
        // Si c'est un objet avec 'name' ou 'nom'
        return zone['name']?.toString() ?? 
               zone['nom']?.toString() ?? 
               zone['zone']?.toString() ?? 
               zone.toString();
      }
      return zone.toString();
    }).join(', '); // Joint avec des virgules
    
  } catch (e) {
    // Si le parsing échoue, on retourne tel quel
    return zones.toString();
  }
}

  DocStatus _getDocumentStatus(String? path) {
    if (path == null || path.isEmpty) return DocStatus.missing;
    return DocStatus.verified;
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
    final l = _livreurData!;
    final isLivreur = p['is_livreur'] == true || p['is_livreur'] == 1;
    final isVerified = p['is_verified'] == 1 || p['is_verified'] == true;
    final role = p['role']?.toString().toLowerCase() ?? '';
    final totalLivraisons = p['total_livraisons']?.toString() ?? '0';
    final noteMoyenne = p['note_moyenne']?.toString() ?? '0';
    final tauxAcceptation = p['taux_acceptation']?.toString() ?? '0';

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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.black, AppColors.blackSoft],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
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
                            border: Border.all(color: AppColors.orange, width: 3),
                          ),
                          child: CircleAvatar(
                            radius: 43,
                            backgroundColor: AppColors.orange,
                            backgroundImage: p['avatar'] != null &&
                                    p['avatar'].toString().isNotEmpty
                                ? NetworkImage('${p['avatar']}')
                                : null,
                            child: p['avatar'] == null ||
                                    p['avatar'].toString().isEmpty
                                ? Text(
                                    _initials(p['name']?.toString()),
                                    style: const TextStyle(
                                      color: AppColors.orange,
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
                            border: Border.all(color: AppColors.black, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              color: Colors.white, size: 15),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          p['name']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 5),
                        if (isVerified)
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.verified_rounded,
                                color: AppColors.orange, size: 14),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Livreur depuis ${_computeSeniority(p['created_at']?.toString())}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isVerified)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.green.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border:
                              Border.all(color: AppColors.green.withOpacity(0.4)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded,
                                color: AppColors.green, size: 14),
                            SizedBox(width: 5),
                            Text(
                              'Profil vérifié',
                              style: TextStyle(
                                color: AppColors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // ─── Stats rapides ───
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
                            value: totalLivraisons, label: 'Livraisons'),
                      ),
                      const _StatDivider(),
                      Expanded(
                        child: _ProfileStat(
                            value: '${noteMoyenne}★', label: 'Note'),
                      ),
                      const _StatDivider(),
                      Expanded(
                        child: _ProfileStat(
                            value: '${tauxAcceptation}%', label: 'Acceptation'),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Section Informations (avec édition) ───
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
                        icon: Icons.person_rounded,
                        title: 'Modifier le profil',
                        subtitle: 'Nom, téléphone, adresse',
                        color: AppColors.orange,
                        onTap: () async {
                          final updated = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EditProfileScreen(
                                profile: _profile!,
                                isSeller: false, // 👈 livreur (pas vendeur)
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
                        color: AppColors.black,
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.email_rounded,
                        title: 'Email',
                        subtitle: p['email']?.toString() ?? 'Non renseigné',
                        color: AppColors.black,
                      ),
                      if ((p['address']?.toString() ?? '').isNotEmpty) ...[
                        const _TileDivider(),
                        _ProfileTile(
                          icon: Icons.location_on_rounded,
                          title: 'Adresse',
                          subtitle:
                              '${p['address']}, ${p['city']}, ${p['country']}',
                          color: AppColors.black,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // ─── Section Documents (KYC) ───
            const SliverToBoxAdapter(
              child: _SectionTitle(title: 'Documents & vérification'),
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
                      _DocumentTile(
                        icon: Icons.badge_rounded,
                        title: "Pièce d'identité",
                        subtitle: 'CNI gabonaise',
                        status: _getDocumentStatus(
                            l['photo_piece_identite_path']?.toString()),
                      ),
                      const _TileDivider(),
                      _DocumentTile(
                        icon: Icons.two_wheeler_rounded,
                        title: 'Photo du véhicule',
                        subtitle:
                            l['numero_plaque']?.toString().isNotEmpty == true
                                ? 'Immatriculation: ${l['numero_plaque']}'
                                : 'À fournir',
                        status: _getDocumentStatus(
                            l['photo_moto_path']?.toString()),
                      ),
                      const _TileDivider(),
                      _DocumentTile(
                        icon: Icons.face_rounded,
                        title: "Photo d'identité",
                        subtitle: 'Photo de profil',
                        status: _getDocumentStatus(
                            l['photo_identite_path']?.toString()),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Section Véhicule ───
            const SliverToBoxAdapter(
              child: _SectionTitle(title: 'Mon véhicule'),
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
                        icon: Icons.two_wheeler_rounded,
                        title: 'Véhicule',
                        subtitle:
                            l['numero_plaque']?.toString().isNotEmpty == true
                                ? 'Immatriculation: ${l['numero_plaque']}'
                                : 'Non renseigné',
                        color: AppColors.orange,
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.tire_repair_rounded,
                        title: 'État du véhicule',
                        subtitle: l['etat_moto']?.toString().isNotEmpty == true
                            ? l['etat_moto']
                            : 'Non renseigné',
                        color: AppColors.green,
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.star_rounded,
                        title: 'Expérience',
                        subtitle:
                            l['experience']?.toString().isNotEmpty == true
                                ? l['experience']
                                : 'Non renseigné',
                        color: AppColors.orange,
                      ),
                      const _TileDivider(),
                     _ProfileTile(
                        icon: Icons.location_on_rounded,
                        title: 'Zones de livraison',
                        subtitle: _formatZones(l['zones_livraison']), 
                        color: AppColors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ─── Section Paramètres ───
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
                        color: AppColors.orange,
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.language_rounded,
                        title: 'Langue',
                        subtitle: 'Français',
                        color: AppColors.black,
                      ),
                      const _TileDivider(),
                      _ProfileTile(
                        icon: Icons.lock_rounded,
                        title: 'Sécurité',
                        subtitle: 'Changer le mot de passe',
                        color: AppColors.blackSoft,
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
                                content: Text(
                                    'Mot de passe modifié avec succès'),
                                backgroundColor: Colors.green,
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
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

            // ─── Section Aide & support ───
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
                        title: "Centre d'aide",
                        subtitle: 'FAQ et guides',
                        color: AppColors.orange,
                      ),
                      _TileDivider(),
                      _ProfileTile(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Contacter le support',
                        subtitle: 'Réponse sous 24h',
                        color: AppColors.black,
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
                            color: AppColors.red,
                          ),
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
}

class _ProfileStat extends StatelessWidget {
  final String value;
  final String label;
  const _ProfileStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.grey,
          ),
        ),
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
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.grey,
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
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
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.grey,
                    ),
                  ),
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

class _DocumentTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final DocStatus status;

  const _DocumentTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  Color get _statusColor {
    switch (status) {
      case DocStatus.verified:
        return AppColors.green;
      case DocStatus.pending:
        return AppColors.orange;
      case DocStatus.missing:
        return AppColors.red;
    }
  }

  String get _statusLabel {
    switch (status) {
      case DocStatus.verified:
        return 'Vérifié';
      case DocStatus.pending:
        return 'En attente';
      case DocStatus.missing:
        return 'Manquant';
    }
  }

  IconData get _statusIcon {
    switch (status) {
      case DocStatus.verified:
        return Icons.check_circle_rounded;
      case DocStatus.pending:
        return Icons.schedule_rounded;
      case DocStatus.missing:
        return Icons.error_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.orange, // ✅ Corrigé (orange sur orange)
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppColors.orange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.grey,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_statusIcon, color: _statusColor, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    _statusLabel,
                    style: TextStyle(
                      color: _statusColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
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
      padding: const EdgeInsets.only(left: 68),
      child: Container(height: 1, color: AppColors.greyLight),
    );
  }
}