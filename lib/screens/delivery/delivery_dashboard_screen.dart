import 'dart:async';
import 'dart:convert';

import 'package:delivo/screens/delivery/tabs/chat_tab.dart';
import 'package:delivo/screens/delivery/tabs/courses_tab.dart';
import 'package:delivo/screens/delivery/tabs/earnings_tab.dart';
import 'package:delivo/screens/delivery/tabs/profile_tab.dart';
import 'package:delivo/services/api_client.dart';
import 'package:delivo/services/location_tracking_service.dart';
import 'package:delivo/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Palette dédiée à cet écran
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

// ═══════════════════════════════════════════════════════════════
// 🎯 MODÈLE LOCAL (pour cette page)
// ═══════════════════════════════════════════════════════════════

enum _CourseStatus { pending, accepted, delivered, cancelled }

class _HomeCourse {
  final int backendId;
  final String id;
  final String customer;
  final String pickup;
  final String dropoff;
  final int amount;
  final String date;
  final String distance;
  final String duration;
  final String? packagePhoto; // 🆕 Ajout
  final _CourseStatus status;

  const _HomeCourse({
    required this.backendId,
    required this.id,
    required this.customer,
    required this.pickup,
    required this.dropoff,
    required this.amount,
    required this.date,
    required this.distance,
    required this.duration,
    required this.packagePhoto, // 🆕
    required this.status,
  });

  factory _HomeCourse.fromJson(Map<String, dynamic> json) {
    final String formattedId = json['id']?.toString() ?? '#CMD-0';
    int backendId = 0;
    try {
      final match = RegExp(r'\d+').firstMatch(formattedId);
      if (match != null) backendId = int.parse(match.group(0)!);
    } catch (_) {}

    final String durationStr = json['duration']?.toString().trim() ?? '';

    return _HomeCourse(
      backendId: backendId,
      id: formattedId,
      customer: (json['customer'] ?? 'Client').toString(),
      pickup: (json['pickup'] ?? '—').toString(),
      dropoff: (json['dropoff'] ?? '—').toString(),
      amount: _parseDouble(json['amount']).toInt(),
      date: _formatDate(json['date']?.toString()),
      distance: (json['distance'] ?? '—').toString(),
      duration: durationStr.isEmpty ? '15 min' : durationStr,
      packagePhoto: json['package_photo']?.toString(), // 🆕
      status: _mapStatus(json['status']?.toString() ?? ''),
    );
  }

  static double _parseDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }

  static String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final d = DateTime.parse(iso).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateOnly = DateTime(d.year, d.month, d.day);
      if (dateOnly == today) return DateFormat('HH:mm').format(d);
      if (dateOnly == yesterday) return 'Hier';
      return DateFormat('dd MMM', 'fr_FR').format(d);
    } catch (_) {
      return '—';
    }
  }

  static _CourseStatus _mapStatus(String s) {
    switch (s.toLowerCase()) {
      case 'en_cours':
      case 'assignee':
        return _CourseStatus.accepted;
      case 'recherche_en_cours':
      case 'elargissement':
      case 'en_attente_recherche':
      case 'en_attente':
      case 'pending':
        return _CourseStatus.pending;
      case 'livree':
      case 'delivered':
        return _CourseStatus.delivered;
      case 'annulee':
      case 'cancelled':
      case 'litige':
        return _CourseStatus.cancelled;
      default:
        return _CourseStatus.pending;
    }
  }
}

// ═══════════════════════════════════════════════════════════════

class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen>
    with WidgetsBindingObserver {
  int _currentTab = 0;
  int _unreadCount = 3;

  final _trackingService = LocationTrackingService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupTrackingCallbacks();
  }

  void _setupTrackingCallbacks() {
    _trackingService.onStatusChanged = (status) {
      debugPrint('📍 Statut livreur : $status');
    };

    _trackingService.onLocationUpdate = (position) {
      debugPrint('📍 Position : ${position.latitude}, ${position.longitude}');
    };

    _trackingService.onError = (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _trackingService.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      _trackingService.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _Palette.bg,
      body: IndexedStack(
        index: _currentTab,
        children: const [
          _HomeTab(),
          CoursesTab(),
          ChatTab(),
          EarningsTab(),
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
// 🏠 ONGLET ACCUEIL — avec RefreshIndicator global
// ═══════════════════════════════════════════════════════════════

class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final GlobalKey<_AvailableRideSectionState> _ridesKey =
      GlobalKey<_AvailableRideSectionState>();
  final GlobalKey<_DashboardHeaderState> _headerKey =
      GlobalKey<_DashboardHeaderState>();

  Future<void> _refreshAll() async {
    // Rafraîchit toutes les sections en parallèle
    await Future.wait([
      _ridesKey.currentState?.refresh() ?? Future.value(),
      _headerKey.currentState?.refresh() ?? Future.value(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshAll,
      color: _Palette.orange,
      backgroundColor: Colors.white,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(child: _DashboardHeader(key: _headerKey)),
          const SliverToBoxAdapter(child: SizedBox(height: 18)),
          const SliverToBoxAdapter(child: _AvailabilityCard()),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          const SliverToBoxAdapter(child: _EarningsCard()),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
          const SliverToBoxAdapter(child: _QuickActionsRow()),
          SliverToBoxAdapter(child: _AvailableRideSection(key: _ridesKey)),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
          const SliverToBoxAdapter(child: _PerformanceSection()),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
          const SliverToBoxAdapter(child: _WalletCard()),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}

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
          _avatarUrl = data['avatar2']?.toString();
        });
      } catch (e) {
        debugPrint('Erreur lors du chargement du profil: $e');
      }
    }
  }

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
    } catch (_) {}
  }

  String _getFirstName(String fullName) {
    final parts = fullName.trim().split(' ');
    return parts.isNotEmpty ? parts.first : fullName;
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String? _buildAvatarUrl() => _avatarUrl;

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
              Expanded(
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
                            firstName,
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
              _NotificationButton(
                unreadCount: _unreadNotifications,
                onTap: () {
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

// ─── DISPONIBILITÉ ─────────────────────────────────────────────

class _AvailabilityCard extends StatefulWidget {
  const _AvailabilityCard();

  @override
  State<_AvailabilityCard> createState() => _AvailabilityCardState();
}

class _AvailabilityCardState extends State<_AvailabilityCard> {
  final _trackingService = LocationTrackingService.instance;

  bool _available = false;
  bool _isLoading = false;
  DateTime? _lastUpdate;

  @override
  void initState() {
    super.initState();
    _available = _trackingService.isTracking;

    _trackingService.onSentToServer = (sentAt) {
      if (mounted) setState(() => _lastUpdate = sentAt);
    };

    _trackingService.onStatusChanged = (status) {
      if (mounted) {
        setState(() {
          _available = status == 'available' || status == 'busy';
        });
      }
    };
  }

  Future<void> _toggleAvailability(bool newValue) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    if (newValue) {
      final success = await _trackingService.startTracking();
      if (success && mounted) {
        setState(() {
          _available = true;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tracking GPS activé — vous recevrez des courses à proximité',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        if (mounted) {
          setState(() {
            _available = false;
            _isLoading = false;
          });
        }
      }
    } else {
      _trackingService.stopTracking();
      if (mounted) {
        setState(() {
          _available = false;
          _isLoading = false;
          _lastUpdate = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tracking désactivé — vous ne recevrez plus de courses'),
            backgroundColor: Color(0xFF6B7280),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  String _formatLastUpdate() {
    if (_lastUpdate == null) return 'En attente...';
    final diff = DateTime.now().difference(_lastUpdate!);
    if (diff.inSeconds < 5) return 'À l\'instant';
    if (diff.inSeconds < 60) return 'Il y a ${diff.inSeconds}s';
    if (diff.inMinutes < 60) return 'Il y a ${diff.inMinutes} min';
    return 'Il y a ${diff.inHours}h';
  }

  @override
  Widget build(BuildContext context) {
    final color = _available ? const Color(0xFF16A34A) : _Palette.textSecondary;
    final softColor =
        _available ? const Color(0xFFDCFCE7) : const Color(0xFFEDEDF2);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: softColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _available ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _available
                            ? 'Vous êtes disponible'
                            : 'Vous n\'êtes pas disponible',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _available
                            ? 'Tracking GPS actif — position envoyée au serveur'
                            : 'Activez-vous pour recevoir des courses',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: color.withOpacity(0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _available,
                  activeColor: Colors.white,
                  activeTrackColor: color,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: _Palette.stroke,
                  onChanged: _isLoading ? null : _toggleAvailability,
                ),
              ],
            ),
            if (_available && _lastUpdate != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sync, size: 13, color: color),
                    const SizedBox(width: 6),
                    Text(
                      'Dernière MAJ : ${_formatLastUpdate()}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── CARTE GAINS ───────────────────────────────────────────────
class _EarningsCard extends StatelessWidget {
  const _EarningsCard();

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
              child: Icon(Icons.location_on_outlined, color: _accent, size: 22),
            ),
            Positioned(
              right: -50,
              top: 8,
              bottom: 0,
              child: Image.asset("assets/delivery_man.png", fit: BoxFit.contain),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Gains aujourd'hui",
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
                    children: [
                      const Text(
                        '16 000',
                        style: TextStyle(
                          color: _accent,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'FCFA',
                        style: TextStyle(
                          color: _accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_upward_rounded,
                                color: _accent, size: 13),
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
                      _buildStatItem('Courses', '6'),
                      _buildStatSeparator(),
                      _buildStatItem('Distance', '32 km'),
                      _buildStatSeparator(),
                      _buildStatItem('En ligne', '4h 20'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Prochaine livraison',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.access_time_rounded,
                          color: Colors.white.withOpacity(0.85), size: 15),
                      const SizedBox(width: 6),
                      const Text(
                        'Dans 10 min',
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
        Text(label,
            style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 11)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            )),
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
class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Row(
        children: const [
          _QuickActionButton(
            icon: Icons.my_location_rounded,
            label: 'Courses\ndisponibles',
            isActive: true,
          ),
          SizedBox(width: 10),
          _QuickActionButton(icon: Icons.map_outlined, label: 'Carte'),
          SizedBox(width: 10),
          _QuickActionButton(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Gains',
          ),
          SizedBox(width: 10),
          _QuickActionButton(icon: Icons.bar_chart_rounded, label: 'Stats'),
          SizedBox(width: 10),
          _QuickActionButton(icon: Icons.more_horiz_rounded, label: 'Plus'),
        ],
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

// ═══════════════════════════════════════════════════════════════
// 🚨 SECTION COURSES DISPONIBLES (DYNAMIQUE)
// ═══════════════════════════════════════════════════════════════

class _AvailableRideSection extends StatefulWidget {
  const _AvailableRideSection({super.key});

  @override
  State<_AvailableRideSection> createState() => _AvailableRideSectionState();
}

class _AvailableRideSectionState extends State<_AvailableRideSection> {
  List<_HomeCourse> _courses = [];
  bool _isLoading = true;
  String? _error;
  int? _acceptingId;

  @override
  void initState() {
    super.initState();
    _fetchPendingCourses();
  }

  /// Méthode publique appelée par le RefreshIndicator parent
  Future<void> refresh() async {
    await _fetchPendingCourses();
  }

  Future<void> _fetchPendingCourses() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get(
        '/delivery-requests',
        withAuth: true,
      );

      List<dynamic> data = [];
      if (response is Map && response['data'] is List) {
        data = response['data'] as List<dynamic>;
      } else if (response is List) {
        data = response as List<dynamic>;
      }

      final allCourses = data
          .map((j) =>
              _HomeCourse.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList();

      // Filtre : uniquement les courses à accepter (pending)
      final pending = allCourses
          .where((c) => c.status == _CourseStatus.pending)
          .toList();

      if (!mounted) return;
      setState(() {
        _courses = pending;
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
        _error = 'Erreur de chargement';
        _isLoading = false;
      });
    }
  }

  Future<void> _acceptCourse(_HomeCourse course) async {
    setState(() => _acceptingId = course.backendId);

    try {
      await ApiClient.post(
        '/delivery-requests/${course.backendId}/accept',
        {},
        withAuth: true,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Course ${course.id} acceptée avec succès !'),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );

      await _fetchPendingCourses();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.userFriendlyMessage ?? 'Erreur lors de l\'acceptation'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Une erreur inattendue est survenue'),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _acceptingId = null);
    }
  }

  Future<void> _ignoreCourse(_HomeCourse course) async {
    // Animation de disparition
    setState(() {
      _courses = _courses.where((c) => c.backendId != course.backendId).toList();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Course ${course.id} ignorée'),
        backgroundColor: Colors.grey.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── HEADER ───
          Row(
            children: [
              const Text(
                'Courses disponibles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _Palette.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              if (!_isLoading && _courses.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _Palette.orange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_courses.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              const Spacer(),
              if (_isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _Palette.orange,
                  ),
                )
              else
                Text(
                  _courses.isEmpty
                      ? 'Aucune'
                      : '${_courses.length} nouvelle${_courses.length > 1 ? 's' : ''}',
                  style: const TextStyle(
                    color: _Palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // ─── CONTENU ───
          if (_isLoading && _courses.isEmpty)
            const _RideLoadingSkeleton()
          else if (_error != null && _courses.isEmpty)
            _RideErrorCard(message: _error!, onRetry: _fetchPendingCourses)
          else if (_courses.isEmpty)
            const _RideEmptyCard()
          else
            ..._courses.take(3).map((course) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RideOfferCard(
                    course: course,
                    isAccepting: _acceptingId == course.backendId,
                    onAccept: () => _acceptCourse(course),
                    onIgnore: () => _ignoreCourse(course),
                  ),
                )),
        ],
      ),
    );
  }
}

// ─── Carte de course (avec countdown 20s) ──────────────────────
class _RideOfferCard extends StatefulWidget {
  final _HomeCourse course;
  final bool isAccepting;
  final VoidCallback onAccept;
  final VoidCallback? onIgnore;

  const _RideOfferCard({
    required this.course,
    required this.isAccepting,
    required this.onAccept,
    this.onIgnore,
  });

  @override
  State<_RideOfferCard> createState() => _RideOfferCardState();
}

class _RideOfferCardState extends State<_RideOfferCard> {
  int _secondsRemaining = 20;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isExpired = _secondsRemaining <= 0;
    final amountFormatted = widget.course.amount
        .toString()
        .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');

    return Container(
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(
          color: _Palette.orange.withOpacity(isExpired ? 0 : 0.25),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── BANDEAU SUPÉRIEUR AVEC IMAGE ───
          Stack(
            children: [
              // Image du colis ou placeholder
              Container(
                height: 130,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: widget.course.packagePhoto != null
                        ? [Colors.transparent, Colors.black.withOpacity(0.4)]
                        : [
                            _Palette.orange.withOpacity(0.15),
                            _Palette.orange.withOpacity(0.05),
                          ],
                  ),
                ),
                child: widget.course.packagePhoto != null
                    ? Image.network(
                        widget.course.packagePhoto!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const _PackagePlaceholder(),
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const _PackagePlaceholder(isLoading: true);
                        },
                      )
                    : const _PackagePlaceholder(),
              ),

              // Overlay gradient pour lisibilité
              if (widget.course.packagePhoto != null)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.5),
                        ],
                        stops: const [0.4, 1.0],
                      ),
                    ),
                  ),
                ),

              // Badge "Immédiate" en haut à gauche
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _Palette.orange,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: _Palette.orange.withOpacity(0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.flash_on_rounded,
                          color: Colors.white, size: 13),
                      SizedBox(width: 3),
                      Text(
                        'Immédiate',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Countdown en haut à droite
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _secondsRemaining <= 5
                        ? const Color(0xFFDC2626)
                        : Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        color: Colors.white,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_secondsRemaining}s',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ID de la commande en bas à gauche
              Positioned(
                bottom: 10,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    widget.course.id,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),

              // Client en bas à droite
              Positioned(
                bottom: 10,
                right: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        size: 14,
                        color: _Palette.orange,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      widget.course.customer,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ─── CONTENU PRINCIPAL ───
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Prix en grand
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      amountFormatted,
                      style: const TextStyle(
                        color: _Palette.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'FCFA',
                      style: TextStyle(
                        color: _Palette.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.credit_card_rounded,
                              color: Color(0xFF16A34A), size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Paiement en ligne',
                            style: TextStyle(
                              color: Color(0xFF16A34A),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Trajet pickup → dropoff
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _Palette.bg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Indicateurs de points
                      Column(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _Palette.orange.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.store_rounded,
                                color: _Palette.orange, size: 16),
                          ),
                          Container(
                            width: 2,
                            height: 16,
                            color: _Palette.stroke,
                          ),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _Palette.black.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.location_on_rounded,
                                color: _Palette.black, size: 16),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),

                      // Adresses
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.course.pickup,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _Palette.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 18),
                            Text(
                              widget.course.dropoff,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _Palette.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Stats (distance + durée)
                Row(
                  children: [
                    _MiniStat(
                      icon: Icons.route_outlined,
                      label: widget.course.distance,
                    ),
                    const SizedBox(width: 8),
                    _MiniStat(
                      icon: Icons.access_time_rounded,
                      label: widget.course.duration,
                    ),
                    const Spacer(),
                    Text(
                      widget.course.date,
                      style: const TextStyle(
                        fontSize: 11,
                        color: _Palette.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Boutons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            isExpired || widget.isAccepting ? null : widget.onIgnore,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _Palette.textPrimary,
                          side: const BorderSide(color: _Palette.stroke),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Ignorer',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5)),
                      ),
                    ),
                    const SizedBox(width: 10),

                   Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: isExpired
                            ? null
                            : [
                                BoxShadow(
                                  color: _Palette.orange.withOpacity(0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                      ),
                      child: ElevatedButton(
                        onPressed: isExpired || widget.isAccepting
                            ? null
                            : widget.onAccept,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isExpired ? Colors.grey.shade400 : _Palette.orange,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: widget.isAccepting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isExpired ? 'Expirée' : 'Accepter',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Widget pour l'image du colis ─────────────────────────────
class _PackagePlaceholder extends StatelessWidget {
  final bool isLoading;
  const _PackagePlaceholder({this.isLoading = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _Palette.bg,
      child: Center(
        child: isLoading
            ? const SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _Palette.orange,
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _Palette.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.inventory_2_rounded,
                      color: _Palette.orange,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Colis à récupérer',
                    style: TextStyle(
                      color: _Palette.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ─── Mini statistique ─────────────────────────────────────────
class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MiniStat({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _Palette.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _Palette.textSecondary, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: _Palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
// ─── Skeleton de chargement ────────────────────────────────────
class _RideLoadingSkeleton extends StatelessWidget {
  const _RideLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 70,
                height: 20,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const Spacer(),
              Container(
                width: 60,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Carte vide ────────────────────────────────────────────────
class _RideEmptyCard extends StatelessWidget {
  const _RideEmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _Palette.stroke),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: _Palette.orangeSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_shipping_outlined,
              color: _Palette.orange,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Aucune course disponible',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Les nouvelles courses apparaîtront ici automatiquement',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: _Palette.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '↓ Tirez vers le bas pour actualiser',
            style: TextStyle(
              fontSize: 11,
              color: _Palette.orange,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Carte erreur ──────────────────────────────────────────────
class _RideErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _RideErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Erreur de chargement',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.red.shade700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}

// ─── PERFORMANCES ──────────────────────────────────────────────
class _PerformanceSection extends StatelessWidget {
  const _PerformanceSection();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _Palette.card,
          borderRadius: BorderRadius.circular(18),
          boxShadow: _Palette.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Vos performances',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _Palette.textPrimary,
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Cette semaine',
                      style: TextStyle(
                          fontSize: 12,
                          color: _Palette.textSecondary,
                          fontWeight: FontWeight.w600),
                    ),
                    Icon(Icons.keyboard_arrow_down_rounded,
                        color: _Palette.textSecondary, size: 18),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                _PerfStat(
                    icon: Icons.star_rounded,
                    color: _Palette.orange,
                    value: '4.9',
                    label: 'Note moyenne'),
                _PerfStat(
                    icon: Icons.check_circle_rounded,
                    color: _Palette.black,
                    value: '98%',
                    label: "Taux d'acceptation"),
                _PerfStat(
                    icon: Icons.access_time_filled_rounded,
                    color: _Palette.orangeLight,
                    value: '22 min',
                    label: 'Temps moyen'),
                _PerfStat(
                    icon: Icons.sentiment_satisfied_alt_rounded,
                    color: _Palette.orange,
                    value: '96%',
                    label: 'Taux de complétion'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PerfStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  const _PerfStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: _Palette.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 9.5, color: _Palette.textSecondary, height: 1.2),
          ),
        ],
      ),
    );
  }
}

// ─── PORTEFEUILLE ──────────────────────────────────────────────
class _WalletCard extends StatelessWidget {
  const _WalletCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _Palette.card,
          borderRadius: BorderRadius.circular(18),
          boxShadow: _Palette.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _Palette.orangeSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: _Palette.orange,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Solde disponible',
                    style: TextStyle(
                        fontSize: 12, color: _Palette.textSecondary),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: const [
                      Text(
                        '125 000',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: _Palette.textPrimary,
                        ),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'FCFA',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _Palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _Palette.black,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Retirer',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      color: _Palette.orange, size: 16),
                ],
              ),
            ),
          ],
        ),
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
    this.unreadMessagesCount = 3,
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
      label: 'Courses',
    ),
    _NavItem(
      icon: Icons.chat_bubble_outline_rounded,
      activeIcon: Icons.chat_bubble_rounded,
      label: 'Messages',
      isCenter: true,
    ),
    _NavItem(
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
      label: 'Gains',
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_items.length, (i) {
            final item = _items[i];
            final isActive = currentIndex == i;
            return item.isCenter
                ? _CenterNavItem(
                    item: item,
                    isActive: isActive,
                    badge: unreadMessagesCount,
                    onTap: () => onTap(i),
                  )
                : _BottomNavItem(
                    item: item,
                    isActive: isActive,
                    onTap: () => onTap(i),
                  );
          }),
        ),
      ),
    );
  }
}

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
    final iconColor = isActive ? Colors.white : _Palette.textSecondary;
    final labelColor = isActive ? _Palette.black : _Palette.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 42,
                height: 30,
                decoration: BoxDecoration(
                  color: isActive ? _Palette.black : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Icon(
                  isActive ? item.activeIcon : item.icon,
                  color: iconColor,
                  size: 20,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 10.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: const Offset(0, -14),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: _Palette.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: _Palette.orange.withOpacity(0.4),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        isActive ? item.activeIcon : item.icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    if (badge > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 20,
                            minHeight: 20,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            badge > 99 ? '99+' : '$badge',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -8),
                child: Text(
                  item.label,
                  style: TextStyle(
                    color: isActive ? _Palette.orange : _Palette.textSecondary,
                    fontSize: 10.5,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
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