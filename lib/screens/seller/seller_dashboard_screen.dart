import 'dart:convert';

import 'package:delivo/screens/seller/NewOrders/new_order_screen.dart';
import 'package:delivo/screens/seller/tabs/chat_tab.dart';
import 'package:delivo/screens/seller/tabs/orders_screen.dart';
import 'package:delivo/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tabs/orders_tab.dart';
import 'package:flutter/services.dart';
import 'tabs/drivers_tab.dart';
import 'tabs/invoices_tab.dart';
import 'tabs/profile_tab.dart';
import 'package:delivo/services/api_client.dart'; // 👈 adapte le chemin si besoin
import 'package:intl/intl.dart'; //

/// Palette dédiée à cet écran — thème clair, couleurs de marque
/// (orange, noir, blanc) reprises du logo.
class _Palette {
  static const bg = Color(0xFFF7F7FA);
  static const card = Colors.white;
  static const stroke = Color(0xFFEDEDF2);

  static const orange = Color(0xFFFF7A00);
  static const orangeDark = Color(0xFFE86A00);
  static const orangeSoft = Color(0xFFFFF0DF);
  static const orangeLight = Color(0xFFFFB067);

  static const black = Color(0xFF161616);
  static const blackSoft = Color(0xFF3E3E3E);

  static const textPrimary = Color(0xFF161616);
  static const textSecondary = Color(0xFF8B8B93);

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];
}

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  int _currentTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _Palette.bg,
      body: IndexedStack(
        index: _currentTab,
        children: const [
          _HomeTab(),
          OrdersTab(),      
          ChatTab(),     
          InvoicesTab(),     
          ProfileTab(),      
        ],
      ),
      bottomNavigationBar: _CustomBottomNav(
        currentIndex: _currentTab,
        onTap: (i) => setState(() => _currentTab = i),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 🏠 ONGLET ACCUEIL
// ═══════════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════════
// 🏠 ONGLET ACCUEIL
// ═══════════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════════
// 🏠 ONGLET ACCUEIL
// ═══════════════════════════════════════════════════════════════
class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  // Clés globales pour accéder aux méthodes des widgets enfants
  final GlobalKey<_DashboardHeaderState> _headerKey = GlobalKey();
  final GlobalKey<_QuickActionsRowState> _quickActionsKey = GlobalKey();
  final GlobalKey<_OngoingOrdersSectionState> _ongoingOrdersKey = GlobalKey();

  /// 🔄 Rafraîchit toutes les données du dashboard en parallèle
  Future<void> _refreshAll() async {
    debugPrint('🔄 Actualisation du dashboard...');
    
    await Future.wait([
      _headerKey.currentState?.refresh() ?? Future.value(),
      _quickActionsKey.currentState?.refresh() ?? Future.value(),
      _ongoingOrdersKey.currentState?.refresh() ?? Future.value(),
    ]);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Données mises à jour'),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        color: _Palette.orange,
        onRefresh: _refreshAll,
        child: CustomScrollView(
          // Important : AlwaysScrollableScrollPhysics permet de pull-to-refresh
          // même si le contenu est plus court que l'écran
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(child: _DashboardHeader(key: _headerKey)),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
            const SliverToBoxAdapter(child: _RevenueCard()),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
            SliverToBoxAdapter(child: _QuickActionsRow(key: _quickActionsKey)),
            const SliverToBoxAdapter(child: _NewOrderCta()),
            SliverToBoxAdapter(child: _OngoingOrdersSection(key: _ongoingOrdersKey)),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ],
        ),
      ),
    );
  }
}

// ─── HEADER ────────────────────────────────────────────────────


// ─── HEADER ────────────────────────────────────────────────────

class _DashboardHeader extends StatefulWidget {
  const _DashboardHeader({super.key});

  @override
  State<_DashboardHeader> createState() => _DashboardHeaderState();
}

class _DashboardHeaderState extends State<_DashboardHeader> {
  String _userName = 'Utilisateur';
  String? _avatarUrl;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadNotificationCount();
  }



 Future<void> refresh() async {
    await Future.wait([
      _loadUserData(),
      _loadNotificationCount(),
    ]);
  }
 
 Future<void> _loadUserData() async {
  final prefs = await SharedPreferences.getInstance();
  final userStr = prefs.getString('user_data');

  if (userStr != null) {
    try {
      final data = jsonDecode(userStr);

      final user = data['user'] ?? {};
      final seller = data['seller'];

      setState(() {
        _userName = seller?['company_name']?.toString() ??
            user['name']?.toString() ??
            'Utilisateur';

        // L'API renvoie déjà l'URL complète
        _avatarUrl = data['avatar']?.toString();
      });
    } catch (e) {
      debugPrint('Erreur lors du chargement du profil: $e');
    }
  }
}

  /// 🔔 Charge le nombre de notifications non lues (à connecter à ton API)
  Future<void> _loadNotificationCount() async {
    try {
      final response = await ApiClient.get(
        '/notifications/unread-count',
        withAuth: true,
      );
      if (mounted) {
        setState(() {
          _unreadNotifications = (response['count'] ?? 0) as int;
        });
      }
    } catch (_) {
      // Silencieux : on garde 0 si l'API échoue
    }
  }

  /// Extrait le prénom du nom complet
  String _getFirstName(String fullName) {
    final parts = fullName.trim().split(' ');
    return parts.isNotEmpty ? parts.first : fullName;
  }

  /// Génère les initiales à partir du nom complet
  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Construit l'URL complète de l'avatar
String? _buildAvatarUrl() {
  return _avatarUrl;
}

  @override
  Widget build(BuildContext context) {
    final firstName = _getFirstName(_userName);
    final initials = _getInitials(_userName);
    final avatarUrl = _buildAvatarUrl();

    return Container(
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: Row(
            children: [
              // ─── Avatar + salutation (cliquable → profil) ───
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    // Naviguer vers l'onglet Profil (index 4)
                    // On remonte jusqu'au parent via InheritedWidget ou callback
                    final state = context.findAncestorStateOfType<_SellerDashboardScreenState>();
                    if (state != null) {
                      state.setState(() => state._currentTab = 4);
                    }
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.orange.withOpacity(0.4),
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          child: avatarUrl != null
                              ? Image.network(
                                  avatarUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _AvatarFallback(initials: initials),
                                )
                              : _AvatarFallback(initials: initials),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bonjour,',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              firstName, // 👈 Nom réel affiché ici
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF151515),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ─── Notifications ───
              _NotificationButton(
                unreadCount: _unreadNotifications,
                onTap: () {
                  // TODO : naviguer vers la page des notifications
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Page notifications bientôt disponible'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Widget avatar avec initiales (fallback) ─────────────────
class _AvatarFallback extends StatelessWidget {
  final String initials;
  const _AvatarFallback({required this.initials});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.orange.withOpacity(0.15),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppColors.orange,
        ),
      ),
    );
  }
}

// ─── Bouton notifications avec badge numérique ───────────────
class _NotificationButton extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onTap;

  const _NotificationButton({
    required this.unreadCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              size: 25,
              color: Color(0xFF181818),
            ),
            // Badge numérique ou point rouge
            if (unreadCount > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.shade500,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              Positioned(
                top: 9,
                right: 9,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.orange,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  const _HeaderIconButton({required this.icon, this.showDot = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _Palette.cardShadow,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, color: _Palette.black, size: 22),
          if (showDot)
            Positioned(
              top: 9,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _Palette.orange,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _buildStatItem(String label, String value) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: Colors.white.withOpacity(0.6),
          fontSize: 11,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );
}

// ─── REVENUE CARD ──────────────────────────────────────────────
class _RevenueCard extends StatelessWidget {
  const _RevenueCard();

  static const Color _accent = Color(0xFFA8E000);
  static const Color _bg = Color(0xFF161C10);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _accent.withOpacity(0.12),
                      _accent.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(painter: _DottedRoutePainter()),
            ),
            Positioned(
              right: 16,
              top: 14,
              child: Icon(
                Icons.location_on_outlined,
                color: _accent,
                size: 22,
              ),
            ),
            Positioned(
              right: -50,
              top: 8,
              bottom: 0,
              child: Image.asset(
                "assets/delivery_man.png",
                fit: BoxFit.contain,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "CA aujourd'hui",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: const [
                      Text(
                        '124 500',
                        style: TextStyle(
                          color: _accent,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'FCFA',
                        style: TextStyle(
                          color: _accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              Icons.arrow_upward_rounded,
                              color: _accent,
                              size: 13,
                            ),
                            SizedBox(width: 3),
                            Text(
                              '18%',
                              style: TextStyle(
                                color: _accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'vs hier',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.55),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FractionallySizedBox(
                    widthFactor: 0.62,
                    alignment: Alignment.centerLeft,
                    child: Divider(
                      color: Colors.white.withOpacity(0.12),
                      height: 1,
                      thickness: 1,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _buildStatItem('Commandes', '28'),
                      _buildStatSeparator(),
                      _buildStatItem('En cours', '6'),
                      _buildStatSeparator(),
                      _buildStatItem('Livrées', '22'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Temps moyen',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time_rounded,
                        color: Colors.white.withOpacity(0.85),
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '22 min',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.55),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildStatSeparator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        width: 1,
        height: 26,
        color: Colors.white.withOpacity(0.12),
      ),
    );
  }
}

class _DottedRoutePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFA8E000).withOpacity(0.35)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(size.width * 0.55, size.height * 0.80)
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.70,
        size.width * 0.90,
        size.height * 0.20,
      );

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + 5).clamp(0, metric.length);
        canvas.drawPath(
          metric.extractPath(distance.toDouble(), end.toDouble()),
          paint,
        );
        distance += 11;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}



// ─── ACTIONS RAPIDES ───────────────────────────────────────────

// ─── ACTIONS RAPIDES (DYNAMIQUE) ─────────────────────────────

class _QuickActionsRow extends StatefulWidget {
  const _QuickActionsRow({super.key});

  @override
  State<_QuickActionsRow> createState() => _QuickActionsRowState();
}

class _QuickActionsRowState extends State<_QuickActionsRow> {
  _DashboardStats _stats = const _DashboardStats();
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

 Future<void> refresh() async {
    await _fetchStats();
  }
  /// 🔌 Récupère les statistiques depuis l'API Laravel
  Future<void> _fetchStats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get(
        '/dashboard/overview',
        withAuth: true,
      );

      final data = response['data'] ?? {};
      final statsJson = Map<String, dynamic>.from(data['stats'] ?? {});

      if (!mounted) return;
      setState(() {
        _stats = _DashboardStats.fromJson(statsJson);
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userFriendlyMessage ?? e.displayMessage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur inattendue lors du chargement des statistiques.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              title: 'Total',
              value: _formatNumber(_stats.total),
              icon: Icons.shopping_bag_rounded,
              color: const Color(0xFF3B82F6), // bleu
              isLoading: _isLoading,
              hasError: _error != null,
              onTap: _fetchStats,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatCard(
              title: 'En attente',
              value: _formatNumber(_stats.enAttente),
              icon: Icons.hourglass_empty_rounded,
              color: AppColors.orange,
              isLoading: _isLoading,
              hasError: _error != null,
              onTap: _fetchStats,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatCard(
              title: 'En cours',
              value: _formatNumber(_stats.enCours),
              icon: Icons.delivery_dining_rounded,
              color: const Color(0xFF8B5CF6), // violet
              isLoading: _isLoading,
              hasError: _error != null,
              onTap: _fetchStats,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatCard(
              title: 'Terminées',
              value: _formatNumber(_stats.livree),
              icon: Icons.check_circle_rounded,
              color: AppColors.green,
              isLoading: _isLoading,
              hasError: _error != null,
              onTap: _fetchStats,
            ),
          ),
        ],
      ),
    );
  }

  /// Formate un nombre avec séparateurs de milliers (ex: 1 234)
  String _formatNumber(int value) {
    return value
        .toString()
        .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');
  }
}

/// Modèle des statistiques du dashboard
class _DashboardStats {
  final int total;
  final int enAttente;
  final int enCours;
  final int livree;
  final int annulee;

  const _DashboardStats({
    this.total = 0,
    this.enAttente = 0,
    this.enCours = 0,
    this.livree = 0,
    this.annulee = 0,
  });

  factory _DashboardStats.fromJson(Map<String, dynamic> json) {
    return _DashboardStats(
      total: _parseInt(json['total']),
      enAttente: _parseInt(json['en_attente']),
      enCours: _parseInt(json['en_cours']),
      livree: _parseInt(json['livree']),
      annulee: _parseInt(json['annulee']),
    );
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}

/// Carte de statistique avec état loading/error
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final bool isLoading;
  final bool hasError;
  final VoidCallback? onTap;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.isLoading = false,
    this.hasError = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: hasError ? onTap : null, // Retry si erreur
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icône dans un cercle coloré
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 8),
            
            // Valeur ou loader
            if (isLoading && value == '0')
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                ),
              )
            else if (hasError)
              Icon(
                Icons.error_outline,
                size: 20,
                color: Colors.red.shade400,
              )
            else
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.black,
                ),
              ),
            
            const SizedBox(height: 2),
            
            // Label
            Text(
              hasError ? 'Erreur' : title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: hasError ? Colors.red.shade400 : const Color(0xFF9A9A9A),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}



class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  const _QuickActionButton({
    required this.icon,
    required this.label,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              color: _Palette.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive ? _Palette.orange : _Palette.stroke,
                width: isActive ? 1.6 : 1,
              ),
              boxShadow: _Palette.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isActive ? _Palette.orange : _Palette.black,
                  size: 22,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: isActive ? _Palette.orange : _Palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── CTA NOUVELLE COMMANDE ─────────────────────────────────────
class _NewOrderCta extends StatelessWidget {
  const _NewOrderCta();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            // 👇 Redirection vers la page de nouvelle commande
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const NewOrderScreen(),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: _Palette.black,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: _Palette.orange,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nouvelle commande',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Créer une livraison',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _Palette.orange,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _Order {
  final int backendId;
  final String id;
  final String from;
  final String to;
  final double amount;
  final String time;
  final _OrderStatus status;

  const _Order({
    required this.backendId,
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    required this.time,
    required this.status,
  });

  /// Factory : convertit une commande API en modèle local
  factory _Order.fromJson(Map<String, dynamic> json) {
    final int rawId = json['id'] ?? 0;
    
    // Formatage de l'ID : #CMD-0001
    final String formattedId = '#CMD-${rawId.toString().padLeft(4, '0')}';

    // Montant : on prend total_amount si > 0, sinon declared_value en fallback
    double amount = _parseDouble(json['total_amount']);
    if (amount == 0) {
      amount = _parseDouble(json['declared_value']);
    }

    // Heure : parsing ISO → HH:mm
    String time = '--:--';
    final createdAt = json['created_at']?.toString();
    if (createdAt != null && createdAt.isNotEmpty) {
      try {
        final DateTime date = DateTime.parse(createdAt).toLocal();
        time = DateFormat('HH:mm').format(date);
      } catch (_) {}
    }

    return _Order(
      backendId: rawId,
      id: formattedId,
      from: (json['pickup_name'] ?? '—').toString(),
      to: (json['dropoff_name'] ?? '—').toString(),
      amount: amount,
      time: time,
      status: _mapStatus(json['status']?.toString() ?? ''),
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  /// Mapping des statuts backend (Laravel) vers le frontend
  static _OrderStatus _mapStatus(String status) {
    switch (status.toLowerCase()) {
      case 'en_attente':
      case 'pending':
        return _OrderStatus.pending;
      case 'en_cours':
      case 'en_route':
      case 'assigned':
      case 'assigned_to_driver':
        return _OrderStatus.enRoute;
      case 'recupere':
      case 'picked_up':
      case 'pris_en_charge':
        return _OrderStatus.pickedUp;
      case 'livre':
      case 'delivered':
      case 'termine':
        return _OrderStatus.delivered;
      default:
        return _OrderStatus.pending;
    }
  }
}

/// Statuts possibles pour une commande
enum _OrderStatus { pending, enRoute, pickedUp, delivered }

/// =====================================================
/// SECTION : Commandes en cours (dynamique)
/// =====================================================
class _OngoingOrdersSection extends StatefulWidget {
  const _OngoingOrdersSection({super.key});

  @override
  State<_OngoingOrdersSection> createState() => _OngoingOrdersSectionState();
}

class _OngoingOrdersSectionState extends State<_OngoingOrdersSection> {
  List<_Order> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  Future<void> refresh() async {
    await _fetchOrders();
  }
  /// 🔌 Récupère les commandes depuis l'API Laravel
  Future<void> _fetchOrders() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get(
        '/orders',
        withAuth: true, // 👈 envoie le Bearer token
      );

      final List<dynamic> data = response['data'] ?? [];
      final orders = data
          .map((json) => _Order.fromJson(Map<String, dynamic>.from(json)))
          .toList();

      if (!mounted) return;
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userFriendlyMessage ?? e.displayMessage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Une erreur inattendue est survenue.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ===== Titre + Voir tout =====
        Row(
        children: [
          const Text(
            'Commandes en cours',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _Palette.textPrimary,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OrdersScreen(), 
                ),
              );
            },
            child: const Text(
              'Voir tout',
              style: TextStyle(
                color: _Palette.orange,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
          const SizedBox(height: 10),

          // ===== Contenu selon l'état =====
          if (_isLoading)
            const _LoadingOrders()
          else if (_error != null)
            _ErrorOrders(message: _error!, onRetry: _fetchOrders)
          else if (_orders.isEmpty)
            const _EmptyOrders()
          else
            ..._orders.map((o) => _OrderRow(order: o)),
        ],
      ),
    );
  }
}

/// =====================================================
/// Widget : état chargement
/// =====================================================
class _LoadingOrders extends StatelessWidget {
  const _LoadingOrders();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      alignment: Alignment.center,
      child: const CircularProgressIndicator(
        color: _Palette.orange,
        strokeWidth: 2.5,
      ),
    );
  }
}

/// =====================================================
/// Widget : état erreur avec bouton Retry
/// =====================================================
class _ErrorOrders extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorOrders({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade400, size: 32),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.red.shade700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Réessayer',
              style: TextStyle(
                color: _Palette.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// =====================================================
/// Widget : état vide
/// =====================================================
class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: _Palette.cardShadow,
      ),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 48,
            color: _Palette.textSecondary.withOpacity(0.4),
          ),
          const SizedBox(height: 12),
          const Text(
            'Aucune commande en cours',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Les nouvelles commandes apparaîtront ici.',
            style: TextStyle(
              fontSize: 12.5,
              color: _Palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// =====================================================
/// Widget : Ligne de commande (inchangé)
/// =====================================================
class _OrderRow extends StatelessWidget {
  final _Order order;
  const _OrderRow({required this.order});

  Color get _color {
    switch (order.status) {
      case _OrderStatus.pending:
        return _Palette.orange;
      case _OrderStatus.enRoute:
        return _Palette.black;
      case _OrderStatus.pickedUp:
        return _Palette.orangeLight;
      case _OrderStatus.delivered:
        return _Palette.blackSoft;
    }
  }

  IconData get _icon {
    switch (order.status) {
      case _OrderStatus.pending:
        return Icons.access_time_rounded;
      case _OrderStatus.enRoute:
        return Icons.two_wheeler_rounded;
      case _OrderStatus.pickedUp:
        return Icons.inventory_2_outlined;
      case _OrderStatus.delivered:
        return Icons.check_circle;
    }
  }

  String get _label {
    switch (order.status) {
      case _OrderStatus.pending:
        return 'En attente';
      case _OrderStatus.enRoute:
        return 'Livreur en route';
      case _OrderStatus.pickedUp:
        return 'Colis récupéré';
      case _OrderStatus.delivered:
        return 'Livré';
    }
  }

  String get _amountLabel {
    if (order.amount == 0) return '—';
    final s = order.amount
        .toInt()
        .toString()
        .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');
    return '$s FCFA';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: _Palette.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, color: _color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      order.id,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _Palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _color,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${order.from} → ${order.to}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: _Palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                order.time,
                style: TextStyle(
                  fontSize: 11.5,
                  color: _Palette.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _amountLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _Palette.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            color: _Palette.textSecondary.withOpacity(0.7),
            size: 20,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 🧭 BOTTOM NAVIGATION
// ═══════════════════════════════════════════════════════════════



class _CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadMessagesCount;

  const _CustomBottomNav({
    required this.currentIndex,
    required this.onTap,
    this.unreadMessagesCount = 0,
  });

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Accueil',
    ),
    _NavItem(
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      label: 'Commandes',
    ),
    _NavItem(
      icon: Icons.chat_bubble_outline_rounded,
      activeIcon: Icons.chat_bubble_rounded,
      label: 'Messages',
      isCenter: true,
    ),
   _NavItem(
    icon: Icons.description_outlined,
    activeIcon: Icons.description_rounded,
      label: 'Factures',
    ),
    _NavItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Barre de navigation standard (4 items)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Items de gauche
                  _buildNavItem(0),
                  _buildNavItem(1),
                  
                  // Espace pour le bouton central
                  const SizedBox(width: 70),
                  
                  // Items de droite
                  _buildNavItem(3),
                  _buildNavItem(4),
                ],
              ),
              
              // Bouton central surélevé
              Positioned(
                top: 0,
                child: _CenterNavItem(
                  item: _items[2],
                  isActive: currentIndex == 2,
                  badge: unreadMessagesCount,
                  onTap: () => _handleTap(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index) {
    final item = _items[index];
    final isActive = currentIndex == index;

    return Expanded(
      child: _BottomNavItem(
        item: item,
        isActive: isActive,
        onTap: () => _handleTap(index),
      ),
    );
  }

  void _handleTap(int index) {
    HapticFeedback.lightImpact();
    onTap(index);
  }
}

// ─── Modèle de données ────────────────────────────────────────
class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isCenter;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.isCenter = false,
  });
}

// ─── Onglet standard ──────────────────────────────────────────
class _BottomNavItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _BottomNavItem({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Indicateur visuel pour l'item actif
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isActive ? AppColors.orange.withOpacity(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                isActive ? item.activeIcon : item.icon,
                color: isActive ? AppColors.orange : AppColors.grey,
                size: 22,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                color: isActive ? AppColors.black : AppColors.grey,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(item.label),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Bouton central "Messages" surélevé avec badge ────────────
class _CenterNavItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final int badge;
  final VoidCallback onTap;

  const _CenterNavItem({
    required this.item,
    required this.isActive,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Transform.translate(
        offset: const Offset(0, -20),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: AppColors.orange,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: [
              BoxShadow(
                color: AppColors.orange.withOpacity(0.4),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Icône centrée
              Center(
                child: Icon(
                  isActive ? item.activeIcon : item.icon,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              
              // Badge de notifications
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade600,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}