import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

class OrderTrackingScreen extends StatefulWidget {
  final Map<String, dynamic> livreur;
  final String pickupAddress;
  final String dropoffAddress;
  final double distance;
  final double totalPrice;
  final String orderId; // Optionnel : ID de la commande

  const OrderTrackingScreen({
    super.key,
    required this.livreur,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.distance,
    required this.totalPrice,
    this.orderId = 'DEL-2026-0845',
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen>
    with TickerProviderStateMixin {
  // Étapes de la livraison (simulées)
  final List<Map<String, dynamic>> _steps = [
    {
      'title': 'Commande acceptée',
      'subtitle': 'Le livreur a accepté votre course',
      'icon': Icons.check_circle,
      'time': '',
    },
    {
      'title': 'En route vers le lieu de récupération',
      'subtitle': 'Le livreur arrive bientôt',
      'icon': Icons.directions_bike,
      'time': '',
    },
    {
      'title': 'Colis récupéré',
      'subtitle': 'Votre colis est en sécurité',
      'icon': Icons.inventory_2,
      'time': '',
    },
    {
      'title': 'En route vers la destination',
      'subtitle': 'Votre colis arrive chez le destinataire',
      'icon': Icons.local_shipping,
      'time': '',
    },
    {
      'title': 'Livré',
      'subtitle': 'Merci d\'avoir utilisé Delivo !',
      'icon': Icons.celebration,
      'time': '',
    },
  ];

  int _currentStepIndex = 0;
  Timer? _stepTimer;
  bool _isCancelled = false;
  bool _isCompleted = false;

  // Animation du livreur sur la carte
  late AnimationController _mapController;
  late Animation<double> _livreurPosition;

  // Temps estimé
  int _remainingMinutes = 25;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startSimulation();
  }

  void _initAnimations() {
    _mapController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );

    _livreurPosition = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _mapController, curve: Curves.easeInOut),
    );
  }

  void _startSimulation() {
    // Marque la première étape comme accomplie immédiatement
    setState(() {
      _steps[0]['time'] = _formatTime();
    });

    // Passe à l'étape suivante toutes les 6 secondes (simulation)
    _stepTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_currentStepIndex < _steps.length - 1) {
        setState(() {
          _currentStepIndex++;
          _steps[_currentStepIndex]['time'] = _formatTime();
          _remainingMinutes = max(0, _remainingMinutes - 5);
        });

        _mapController.forward(from: 0);

        // Dernière étape : livraison terminée
        if (_currentStepIndex == _steps.length - 1) {
          timer.cancel();
          setState(() => _isCompleted = true);
          Future.delayed(const Duration(seconds: 1), () {
            if (mounted) _showCompletionDialog();
          });
        }
      } else {
        timer.cancel();
      }
    });
  }

  String _formatTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 50,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Livraison terminée !',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Votre colis a été livré avec succès.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.grey,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                5,
                (index) => const Icon(
                  Icons.star,
                  color: Colors.amber,
                  size: 24,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Notez votre livreur',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.grey,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context, {'completed': true});
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Terminer',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCancelDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Annuler la commande ?',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        content: const Text(
          'Êtes-vous sûr de vouloir annuler cette commande ? '
          'Le livreur a déjà été assigné.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Oui, annuler'),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      setState(() {
        _isCancelled = true;
      });
      _stepTimer?.cancel();

      if (mounted) {
        Navigator.pop(context, {'cancelled': true});
      }
    }
  }

  void _callLivreur() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Appel en cours vers ${widget.livreur['name']}...'),
        backgroundColor: AppColors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _messageLivreur() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Fonctionnalité de messagerie bientôt disponible.'),
        backgroundColor: AppColors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            // ═══ EN-TÊTE AVEC BOUTON RETOUR ═══
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                    onPressed: _isCompleted
                        ? () => Navigator.pop(context, {'completed': true})
                        : _showCancelDialog,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Suivi de livraison',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Commande #${widget.orderId}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.withOpacity(0.3)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle,
                              color: Colors.green, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'Livré',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: AppColors.orange.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.orange,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'En cours',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // ═══ CARTE SIMULÉE ═══
            _buildSimulatedMap(),

            // ═══ CONTENU DÉFILANT ═══
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Carte livreur
                  _buildLivreurCard(),

                  const SizedBox(height: 16),

                  // Temps estimé
                  if (!_isCompleted) _buildEtaCard(),

                  const SizedBox(height: 16),

                  // Timeline des étapes
                  _buildTimeline(),

                  const SizedBox(height: 16),

                  // Résumé de la commande
                  _buildOrderSummary(),
                ],
              ),
            ),

            // Boutons d'action en bas
            _buildBottomActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildSimulatedMap() {
    return Container(
      height: 200,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        image: const DecorationImage(
          image: NetworkImage(
            'https://images.unsplash.com/photo-1524661135-423995f22d0b?w=800',
          ),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black38,
            BlendMode.darken,
          ),
        ),
      ),
      child: Stack(
        children: [
          // Point de départ
          Positioned(
            left: 40,
            top: 100,
            child: Container(
              padding: const EdgeInsets.all(6),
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
              child: const Icon(Icons.location_on, color: Colors.white, size: 16),
            ),
          ),

          // Ligne du trajet (pointillés)
          Positioned.fill(
            child: CustomPaint(
              painter: DottedLinePainter(
                start: const Offset(48, 108),
                end: const Offset(280, 90),
                color: Colors.white.withOpacity(0.7),
              ),
            ),
          ),

          // Point d'arrivée
          Positioned(
            right: 40,
            top: 80,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.5),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(Icons.flag, color: Colors.white, size: 16),
            ),
          ),

          // Livreur animé
          if (!_isCompleted && _currentStepIndex > 0)
            AnimatedBuilder(
              animation: _livreurPosition,
              builder: (context, child) {
                final progress = _livreurPosition.value;
                // Position dynamique selon l'étape
                final stepProgress =
                    (_currentStepIndex + progress) / _steps.length;
                final x = 48 + (280 - 48) * stepProgress;
                final y = 108 + (90 - 108) * stepProgress;

                return Positioned(
                  left: x - 15,
                  top: y - 15,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 12,
                      backgroundImage: NetworkImage(widget.livreur['photo']),
                    ),
                  ),
                );
              },
            ),

          // Badge temps
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time, size: 14, color: AppColors.orange),
                  const SizedBox(width: 4),
                  Text(
                    _isCompleted
                        ? 'Livré'
                        : 'Arrive dans $_remainingMinutes min',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLivreurCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundImage: NetworkImage(widget.livreur['photo']),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.check,
                      color: Colors.white, size: 10),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.livreur['name'],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.livreur['vehicule'] == 'Moto'
                                ? Icons.motorcycle
                                : Icons.pedal_bike,
                            size: 12,
                            color: AppColors.orange,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.livreur['vehicule'],
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 14, color: Colors.amber),
                        const SizedBox(width: 2),
                        Text(
                          '${widget.livreur['rating']}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            children: [
              _ActionButton(
                icon: Icons.phone,
                color: Colors.green,
                onTap: _callLivreur,
              ),
              const SizedBox(height: 6),
              _ActionButton(
                icon: Icons.message,
                color: AppColors.orange,
                onTap: _messageLivreur,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEtaCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.orange,
            AppColors.orange.withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.orange.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _EtaItem(
            icon: Icons.access_time,
            label: 'Temps estimé',
            value: '$_remainingMinutes min',
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.3),
          ),
          _EtaItem(
            icon: Icons.route,
            label: 'Distance',
            value: '${widget.distance.toStringAsFixed(1)} km',
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.3),
          ),
          _EtaItem(
            icon: Icons.payments,
            label: 'Total',
            value: '${widget.totalPrice.toStringAsFixed(0)} F',
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Progression',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(_steps.length, (index) {
            final step = _steps[index];
            final isCompleted = index <= _currentStepIndex;
            final isCurrent = index == _currentStepIndex;
            final isLast = index == _steps.length - 1;

            return _TimelineStep(
              title: step['title'],
              subtitle: step['subtitle'],
              icon: step['icon'],
              time: step['time'],
              isCompleted: isCompleted,
              isCurrent: isCurrent,
              isLast: isLast,
              showLine: !isLast,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildOrderSummary() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Détails de la livraison',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _DetailRow(
            icon: Icons.location_on_outlined,
            label: 'Départ',
            value: widget.pickupAddress,
          ),
          const SizedBox(height: 10),
          _DetailRow(
            icon: Icons.flag_outlined,
            label: 'Arrivée',
            value: widget.dropoffAddress,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    if (_isCompleted || _isCancelled) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.fromLTRB(
        16, 12, 16, MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showCancelDialog,
              icon: const Icon(Icons.close, size: 18),
              label: const Text(
                'Annuler',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _callLivreur,
              icon: const Icon(Icons.phone, size: 18),
              label: const Text(
                'Contacter le livreur',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// WIDGETS HELPER
// ═══════════════════════════════════════════════════════

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}

class _EtaItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _EtaItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.white.withOpacity(0.8),
          ),
        ),
      ],
    );
  }
}

class _TimelineStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final String time;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;
  final bool showLine;

  const _TimelineStep({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.time,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
    required this.showLine,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Colonne icône + ligne
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? Colors.green
                        : isCurrent
                            ? AppColors.orange
                            : Colors.grey.shade300,
                    shape: BoxShape.circle,
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: AppColors.orange.withOpacity(0.3),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isCompleted
                        ? Icons.check
                        : isCurrent
                            ? Icons.circle
                            : icon,
                    color: Colors.white,
                    size: isCurrent ? 12 : 16,
                  ),
                ),
                if (showLine)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? Colors.green
                            : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Contenu
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                            color: isCompleted || isCurrent
                                ? AppColors.black
                                : AppColors.grey,
                          ),
                        ),
                      ),
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: isCurrent
                          ? AppColors.orange
                          : AppColors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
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

// ═══════════════════════════════════════════════════════
// PAINTER POUR LA LIGNE POINTILLÉE
// ═══════════════════════════════════════════════════════

class DottedLinePainter extends CustomPainter {
  final Offset start;
  final Offset end;
  final Color color;

  DottedLinePainter({
    required this.start,
    required this.end,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    const dashWidth = 6;
    const dashSpace = 4;

    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final distance = sqrt(dx * dx + dy * dy);
    final unitDx = dx / distance;
    final unitDy = dy / distance;

    double currentDistance = 0;
    while (currentDistance < distance) {
      final dashEnd = currentDistance + dashWidth;
      canvas.drawLine(
        Offset(
          start.dx + unitDx * currentDistance,
          start.dy + unitDy * currentDistance,
        ),
        Offset(
          start.dx + unitDx * (dashEnd < distance ? dashEnd : distance),
          start.dy + unitDy * (dashEnd < distance ? dashEnd : distance),
        ),
        paint,
      );
      currentDistance += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}