import 'dart:async';
import 'dart:math';

import 'package:delivo/screens/seller/NewOrders/order_tracking_screen.dart';
import 'package:delivo/services/api_client.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

class OrderSearchingScreen extends StatefulWidget {
  final int orderId;
  final double pickupLat;
  final double pickupLng;
  final String pickupAddress;
  final String dropoffAddress;
  final double distance;
  final double totalPrice;

  const OrderSearchingScreen({
    super.key,
    required this.orderId,
    required this.pickupLat,
    required this.pickupLng,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.distance,
    required this.totalPrice,
  });

  @override
  State<OrderSearchingScreen> createState() => _OrderSearchingScreenState();
}

class _OrderSearchingScreenState extends State<OrderSearchingScreen>
    with TickerProviderStateMixin {
  // État de la recherche
  double _currentRadius = 2.0; // km
  bool _isSearching = true;
  bool _livreurFound = false;
  int _searchStep = 0; // 0: 2km, 1: 3km, 2: 5km

  // Animations
  late AnimationController _radarController;
  late AnimationController _pulseController;
  late Animation<double> _radarAnimation;
  late Animation<double> _pulseAnimation;

  // Livreurs simulés (utilisés en fallback si l'API échoue)
  List<Map<String, dynamic>> _availableLivreurs = [];
  Map<String, dynamic>? _selectedLivreur;

  // NOUVELLES VARIABLES POUR LE POLLING
  Timer? _pollingTimer;
  Timer? _radiusTimer;
  bool _livreurAccepted = false;
  bool _isCheckingLivreur = false;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _generateMockLivreurs();
    _startSearchProcess();
  }

  void _initAnimations() {
    _radarController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _radarAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _radarController, curve: Curves.easeOut),
    );

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  // ═══════════════════════════════════════════════════════
  // DONNÉES SIMULÉES (fallback si l'API échoue)
  // ═══════════════════════════════════════════════════════

  void _generateMockLivreurs() {
    final random = Random();
    _availableLivreurs = List.generate(8, (index) {
      final distance = (random.nextDouble() * 6 + 0.5).roundToDouble();
      return {
        'id': index + 1,
        'name': _generateRandomName(index),
        'distance': distance,
        'rating': (3.5 + random.nextDouble() * 1.5).roundToDouble() / 10,
        'photo': 'https://i.pravatar.cc/150?img=${index + 10}',
        'vehicle': random.nextBool() ? 'Moto' : 'Vélo',
        'status': 'available',
      };
    });
  }

  String _generateRandomName(int index) {
    final names = [
      'Jean Mboumba',
      'Paul Obame',
      'Pierre Ndong',
      'Marc Ella',
      'Alain Mba',
      'Roger Ondo',
      'Patrick Nguema',
      'Bruno Biyoghe',
    ];
    return names[index % names.length];
  }

  // ═══════════════════════════════════════════════════════
  // RECHERCHE PROGRESSIVE AVEC POLLING
  // ═══════════════════════════════════════════════════════

  /// Lance la recherche progressive : 2km → 3km → 5km
  void _startSearchProcess() {
    _livreurAccepted = false;
    _searchStep = 0;
    _currentRadius = 2.0;
    _isSearching = true;
    _livreurFound = false;
    _startRadiusSearch();
  }

  /// Démarre la recherche pour le rayon actuel
  void _startRadiusSearch() {
    if (_livreurAccepted) return;

    // Appel API immédiat
    _checkForLivreur();

    // Polling toutes les 5 secondes
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_livreurAccepted) {
        _pollingTimer?.cancel();
        return;
      }
      _checkForLivreur();
    });

    // Timer de 2 minutes pour passer au rayon suivant
    _radiusTimer?.cancel();
    _radiusTimer = Timer(const Duration(minutes: 2), () {
      if (!_livreurAccepted) {
        _moveToNextRadius();
      }
    });
  }

  /// Vérifie si un livreur est disponible dans le rayon actuel
  Future<void> _checkForLivreur() async {
    // Éviter les appels simultanés
    if (_isCheckingLivreur || _livreurAccepted) return;

    _isCheckingLivreur = true;

    try {
      final response = await ApiClient.get(
        '/livreur/nearby'
        '?order_id=${widget.orderId}'
        '&lat=${widget.pickupLat}'
        '&lng=${widget.pickupLng}'
        '&radius=$_currentRadius',
        withAuth: true,
      );

      if (!mounted) return;

      if (response is Map && response['success'] == true) {
        // Vérifier si un livreur a accepté la commande
        if (response['assigned'] == true && response['data'] is List) {
          final livreurs =
              (response['data'] as List).cast<Map<String, dynamic>>();
          if (livreurs.isNotEmpty) {
            _onLivreurAccepted(livreurs.first);
            return;
          }
        }

        // Pas de livreur accepté, on continue le polling
        debugPrint('Aucun livreur accepté dans le rayon $_currentRadius km');
      }
    } catch (e) {
      debugPrint('Erreur API nearby: $e → fallback sur données simulées');
      _searchWithMockData(_currentRadius);
    } finally {
      _isCheckingLivreur = false;
    }
  }

  /// Appelé quand un livreur accepte la commande
  void _onLivreurAccepted(Map<String, dynamic> livreur) {
    if (_livreurAccepted) return;

    _livreurAccepted = true;
    _stopAllTimers();
    _selectLivreur(livreur);
  }

  /// Passe au rayon suivant
  void _moveToNextRadius() {
    if (_livreurAccepted) return;

    _stopAllTimers();

    if (_searchStep == 0) {
      // Passe à 3 km
      setState(() {
        _searchStep = 1;
        _currentRadius = 3.0;
      });
      _startRadiusSearch();
    } else if (_searchStep == 1) {
      // Passe à 5 km
      setState(() {
        _searchStep = 2;
        _currentRadius = 5.0;
      });
      _startRadiusSearch();
    } else {
      // Aucun livreur trouvé même à 5 km
      _showNoLivreurFound();
    }
  }

  /// Arrête tous les timers proprement
  void _stopAllTimers() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _radiusTimer?.cancel();
    _radiusTimer = null;
  }

  /// Fallback : recherche dans les données simulées si l'API a échoué
  void _searchWithMockData(double radius) {
    if (_livreurAccepted) return;

    final livreursInRadius = _availableLivreurs
        .where((l) => (l['distance'] as double) <= radius)
        .toList();

    if (livreursInRadius.isNotEmpty) {
      _onLivreurAccepted(livreursInRadius.first);
    }
    // Sinon on continue le polling normalement
  }

  // ═══════════════════════════════════════════════════════
  // SÉLECTION & NAVIGATION
  // ═══════════════════════════════════════════════════════

  void _selectLivreur(Map<String, dynamic> livreur) {
    setState(() {
      _isSearching = false;
      _livreurFound = true;
      _selectedLivreur = livreur;
    });

    _radarController.stop();
    _pulseController.stop();

    // Navigation vers la page de suivi après 2 secondes
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      _navigateToTracking();
    });
  }

  Future<void> _navigateToTracking() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderTrackingScreen(
          livreur: _selectedLivreur!,
          pickupAddress: widget.pickupAddress,
          dropoffAddress: widget.dropoffAddress,
          distance: widget.distance,
          totalPrice: widget.totalPrice,
        ),
      ),
    );

    if (!mounted) return;

    if (result is Map<String, dynamic>) {
      if (result['completed'] == true) {
        Navigator.pop(context, {'success': true, 'completed': true});
      } else if (result['cancelled'] == true) {
        Navigator.pop(context, {'success': false, 'cancelled': true});
      }
    } else {
      Navigator.pop(context);
    }
  }

  void _showNoLivreurFound() {
    setState(() {
      _isSearching = false;
    });

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.orange, size: 24),
            SizedBox(width: 8),
            Text('Aucun livreur disponible'),
          ],
        ),
        content: const Text(
          'Aucun livreur n\'est disponible dans un rayon de 5 km. '
          'Veuillez réessayer plus tard.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context); // Retour au récapitulatif
            },
            child: const Text('Retour'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              // Relance la recherche
              setState(() {
                _isSearching = true;
                _livreurFound = false;
              });
              _radarController.repeat();
              _pulseController.repeat(reverse: true);
              _startSearchProcess();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopAllTimers();
    _radarController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Recherche de livreur',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ═══ ZONE DE RECHERCHE AVEC RADAR ═══
            Expanded(
              flex: 3,
              child: Center(
                child: AnimatedBuilder(
                  animation:
                      Listenable.merge([_radarController, _pulseController]),
                  builder: (context, child) {
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        ..._buildRadiusCircles(),
                        if (_isSearching)
                          CustomPaint(
                            size: const Size(300, 300),
                            painter: RadarPainter(
                              progress: _radarAnimation.value,
                              color: AppColors.orange,
                            ),
                          ),
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.orange.withOpacity(0.5),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                        if (_livreurFound && _selectedLivreur != null)
                          _buildLivreurBadge(_selectedLivreur!),
                      ],
                    );
                  },
                ),
              ),
            ),

            // ═══ INFORMATIONS ═══
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _livreurFound
                          ? Colors.green.withOpacity(0.1)
                          : AppColors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _livreurFound
                            ? Colors.green.withOpacity(0.3)
                            : AppColors.orange.withOpacity(0.3),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isSearching)
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.orange,
                                ),
                              )
                            else if (_livreurFound)
                              const Icon(Icons.check_circle,
                                  color: Colors.green, size: 24),
                            const SizedBox(width: 12),
                            Text(
                              _livreurFound
                                  ? 'Livreur trouvé !'
                                  : 'Recherche en cours...',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: _livreurFound
                                    ? Colors.green
                                    : AppColors.black,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _livreurFound
                              ? 'Connexion avec le livreur...'
                              : 'Rayon de recherche : ${_currentRadius.toStringAsFixed(0)} km',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Détails de la course',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          icon: Icons.location_on_outlined,
                          label: 'Départ',
                          value: widget.pickupAddress,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: Icons.flag_outlined,
                          label: 'Arrivée',
                          value: widget.dropoffAddress,
                        ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _InfoChip(
                              icon: Icons.route,
                              label: '${widget.distance.toStringAsFixed(1)} km',
                            ),
                            _InfoChip(
                              icon: Icons.payments,
                              label: '${widget.totalPrice.toStringAsFixed(0)} FCFA',
                            ),
                          ],
                        ),
                      ],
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

  List<Widget> _buildRadiusCircles() {
    final circles = <Widget>[];
    final radii = [2.0, 3.0, 5.0];

    for (int i = 0; i < radii.length; i++) {
      final isActive = i <= _searchStep;
      final size = 100.0 * (i + 1);

      circles.add(
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive
                  ? AppColors.orange.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.1),
              width: isActive ? 2 : 1,
            ),
          ),
        ),
      );

      if (isActive && i == _searchStep && _isSearching) {
        circles.add(
          Positioned(
            top: (300 - size) / 2 - 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${radii[i].toInt()} km',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      }
    }

    return circles;
  }

  Widget _buildLivreurBadge(Map<String, dynamic> livreur) {
    return Positioned(
      top: 50,
      right: 50,
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          return Transform.scale(
            scale: _pulseAnimation.value,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.4),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 24,
                backgroundImage: NetworkImage(livreur['photo'] as String),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PAINTER POUR L'ANIMATION RADAR
// ═══════════════════════════════════════════════════════

class RadarPainter extends CustomPainter {
  final double progress;
  final Color color;

  RadarPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final paint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final angle = progress * 2 * pi;
    final endPoint = Offset(
      center.dx + radius * cos(angle),
      center.dy + radius * sin(angle),
    );

    canvas.drawLine(center, endPoint, paint);

    final sweepPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          color.withOpacity(0.0),
          color.withOpacity(0.2),
        ],
        startAngle: angle - 0.5,
        endAngle: angle,
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        angle - 0.5,
        0.5,
        false,
      )
      ..close();

    canvas.drawPath(path, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════
// WIDGETS
// ═══════════════════════════════════════════════════════

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.grey),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.grey,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.orange.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.orange),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.orange,
            ),
          ),
        ],
      ),
    );
  }
}