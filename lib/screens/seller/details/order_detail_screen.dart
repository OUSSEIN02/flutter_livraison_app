import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';
import 'dart:math';

class OrderDetailScreen extends StatefulWidget {
  final int orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? _order;
  bool _isLoading = true;
  String? _error;
  bool _isProcessingAction = false;

  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  LatLngBounds? _bounds;          // 👈 AJOUT
  double? _distanceMeters; 

  @override
  void initState() {
    super.initState();
    _fetchOrderDetails();
  }

  Future<void> _fetchOrderDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get(
        '/orders/${widget.orderId}',
        withAuth: true,
      );

      if (!mounted) return;
      setState(() {
        _order = Map<String, dynamic>.from(response['data'] ?? {});
        _isLoading = false;
      });

      _buildMarkers();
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

void _buildMarkers() {
  if (_order == null) return;

  final pickupLat = double.tryParse(_order!['pickup_lat']?.toString() ?? '');
  final pickupLng = double.tryParse(_order!['pickup_lng']?.toString() ?? '');
  final dropoffLat = double.tryParse(_order!['dropoff_lat']?.toString() ?? '');
  final dropoffLng = double.tryParse(_order!['dropoff_lng']?.toString() ?? '');

  if (pickupLat != null &&
      pickupLng != null &&
      dropoffLat != null &&
      dropoffLng != null) {
    
    final pickupPos = LatLng(pickupLat, pickupLng);
    final dropoffPos = LatLng(dropoffLat, dropoffLng);

    _markers = {
      Marker(
        markerId: const MarkerId('pickup'),
        position: pickupPos,
        infoWindow: InfoWindow(title: 'Départ: ${_order!['pickup_name'] ?? ''}'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      ),
      Marker(
        markerId: const MarkerId('dropoff'),
        position: dropoffPos,
        infoWindow: InfoWindow(title: 'Arrivée: ${_order!['dropoff_name'] ?? ''}'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
    };

    // 👇 Cadre qui englobe les 2 points (sud-ouest → nord-est)
    _bounds = LatLngBounds(
      southwest: LatLng(
        min(pickupLat, dropoffLat),
        min(pickupLng, dropoffLng),
      ),
      northeast: LatLng(
        max(pickupLat, dropoffLat),
        max(pickupLng, dropoffLng),
      ),
    );

    // 👇 Bonus : distance entre départ et arrivée
    _distanceMeters = _calculateDistance(pickupPos, dropoffPos);
  }
}


/// 🎯 Ajuste automatiquement la caméra pour voir les 2 points sans zoomer
Future<void> _fitCameraToMarkers() async {
  final controller = _mapController;
  if (controller == null || _bounds == null) return;

  final sw = _bounds!.southwest;
  final ne = _bounds!.northeast;

  // Si les 2 points sont quasi identiques (< 200 m), zoom fixe rapproché
  if (_calculateDistance(sw, ne) < 200) {
    await controller.animateCamera(
      CameraUpdate.newLatLngZoom(_getMapCenter(), 15),
    );
    return;
  }

  // Sinon : cadre automatique avec 50px de marge autour des marqueurs
  try {
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(_bounds!, 50),
    );
  } catch (_) {
    // Retry si la carte n'était pas encore prête
    await Future.delayed(const Duration(milliseconds: 300));
    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(_bounds!, 50),
      );
    } catch (_) {}
  }
}

/// Distance entre 2 points (formule de Haversine) en mètres
double _calculateDistance(LatLng a, LatLng b) {
  const R = 6371000.0; // rayon de la Terre en mètres
  final dLat = _toRad(b.latitude - a.latitude);
  final dLng = _toRad(b.longitude - a.longitude);
  final la1 = _toRad(a.latitude);
  final la2 = _toRad(b.latitude);

  final h = sin(dLat / 2) * sin(dLat / 2) +
      cos(la1) * cos(la2) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * R * asin(sqrt(h));
}

double _toRad(double deg) => deg * pi / 180;

/// Texte formaté de la distance ("512 km" ou "850 m")
String? get _distanceText {
  if (_distanceMeters == null) return null;
  if (_distanceMeters! < 1000) {
    return '${_distanceMeters!.round()} m';
  }
  return '${(_distanceMeters! / 1000).toStringAsFixed(1)} km';
}
  // ═══════════════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════════════

  String _getStatusLabel(String? status) {
    switch (status) {
      case 'en_attente':
        return 'En attente';
      case 'assignee':
        return 'Assignée';
      case 'en_cours':
      case 'en_route':
        return 'En cours';
      case 'livree':
      case 'livre':
        return 'Livrée';
      case 'annulee':
      case 'annule':
        return 'Annulée';
      case 'litige':
        return 'Litige';
      default:
        return status ?? '—';
    }
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'en_attente':
        return Colors.amber;
      case 'assignee':
      case 'en_cours':
      case 'en_route':
        return Colors.blue;
      case 'livree':
      case 'livre':
        return Colors.green;
      case 'annulee':
      case 'annule':
        return Colors.red;
      case 'litige':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  String _formatAmount(String? value) {
    if (value == null) return '0';
    final num = double.tryParse(value) ?? 0;
    return NumberFormat('#,###', 'fr_FR').format(num.toInt());
  }

  String _formatDate(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return 'Non spécifié';
    try {
      final date = DateTime.parse(isoDate).toLocal();
      return DateFormat('dd MMM yyyy • HH:mm', 'fr_FR').format(date);
    } catch (_) {
      return 'Non spécifié';
    }
  }

 String _buildImageUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  
  final baseHost = ApiClient.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
  
  // Normalise le path
  final cleanPath = path.startsWith('/') ? path : '/$path';
  
  final finalUrl = '$baseHost$cleanPath';
  return finalUrl;
}

  // ═══════════════════════════════════════════════════════
  // ACTIONS
  // ═══════════════════════════════════════════════════════

  Future<void> _markAsPaid() async {
    if (_isProcessingAction || _order == null) return;

    setState(() => _isProcessingAction = true);

    try {
      final response = await ApiClient.post(
        '/orders/${_order!['id']}/mark-as-paid',
        {},
        withAuth: true,
      );

      if (!mounted) return;

      // Mise à jour optimiste
      setState(() {
        _order!['status'] = 'livree';
        _order!['is_paid'] = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(response['message'] ?? 'Commande marquée comme payée.'),
          backgroundColor: Colors.green.shade400,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.userFriendlyMessage ?? 'Erreur lors du paiement.'),
          backgroundColor: Colors.red.shade400,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessingAction = false);
    }
  }

  void _showDeliveryConfirmationModal() {
    final TextEditingController noteController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Finaliser la livraison'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confirmer la livraison pour la commande ${_order!['reference'] ?? '#${_order!['id']}'} ?',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            const Text(
              'Commentaire (optionnel) :',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Ex: Colis remis en main propre...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              // TODO : appeler l'API de livraison
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Livraison confirmée')),
              );
            },
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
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
          icon: const Icon(Icons.arrow_back_ios_new,
              color: AppColors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _order != null
              ? 'Détails ${_order!['reference'] ?? '#${_order!['id']}'}'
              : 'Détails de la commande',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.black,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.grey),
            onPressed: _isLoading ? null : _fetchOrderDetails,
          ),
        ],
      ),
      body: _isLoading
          ? const _LoadingState()
          : _error != null || _order == null
              ? _ErrorState(
                  message: _error ?? 'Commande introuvable.',
                  onRetry: _fetchOrderDetails,
                )
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    final order = _order!;
    final status = order['status']?.toString();
    final statusColor = _getStatusColor(status);
    final hasCoordinates = _markers.isNotEmpty;
    final imageUrl = _buildImageUrl(order['package_photo_url']?.toString());

    return Stack(
      children: [
        // Contenu scrollable
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sous-titre
              const Text(
                'Informations détaillées sur la livraison, le client et les preuves.',
                style: TextStyle(fontSize: 13, color: AppColors.grey),
              ),
              const SizedBox(height: 16),

              // 1. CARTE DE LIVRAISON
            _SectionCard(
  title: 'Itinéraire de livraison',
  icon: Icons.location_on_outlined,
  child: hasCoordinates
      ? Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 220,
                child: Stack(
                  children: [
                    GoogleMap(
                      // 👇 Dès que la carte est prête → cadrage auto sur les 2 points
                      onMapCreated: (controller) {
                        _mapController = controller;
                        Future.delayed(const Duration(milliseconds: 400), () {
                          if (mounted) _fitCameraToMarkers();
                        });
                      },
                      initialCameraPosition: CameraPosition(
                        target: _getMapCenter(),
                        zoom: 11, // fallback avant le cadrage auto
                      ),
                      markers: _markers,
                      zoomControlsEnabled: false,
                      myLocationButtonEnabled: false,
                      mapToolbarEnabled: false,
                      padding: const EdgeInsets.all(40),
                    ),

                    // 👇 Bouton "recentrer" (si l'utilisateur a déplacé la carte)
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        elevation: 3,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _fitCameraToMarkers,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(
                              Icons.center_focus_strong_rounded,
                              color: AppColors.orange,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 👇 Bonus : distance entre les 2 points
            if (_distanceText != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.orange.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.straighten_rounded,
                        size: 14, color: AppColors.orange),
                    const SizedBox(width: 6),
                    Text(
                      'Distance approximative : $_distanceText',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.orange,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            _AddressRow(
              color: Colors.green,
              label: 'Départ',
              address: order['pickup_address']?.toString() ?? '—',
            ),
            const SizedBox(height: 8),
            _AddressRow(
              color: Colors.red,
              label: 'Arrivée',
              address: order['dropoff_address']?.toString() ?? '—',
            ),
          ],
        )
      : const _NoCoordinatesWidget(),
),

              // 2. INFORMATIONS GÉNÉRALES
              _SectionCard(
                title: 'Informations générales',
                icon: Icons.info_outline,
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getStatusLabel(status),
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profil client
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.blue.shade50,
                          child: Text(
                            (order['dropoff_name']?.toString() ?? 'C')
                                .substring(0, 1)
                                .toUpperCase(),
                            style: TextStyle(
                              color: Colors.blue.shade700,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order['dropoff_name']?.toString() ??
                                    'Client inconnu',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.black,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                order['delivery_type'] == 'programme'
                                    ? 'Livraison programmée'
                                    : 'Livraison immédiate',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (order['livreur_phone'] != null &&
                            order['livreur_phone'].toString().isNotEmpty)
                          IconButton(
                            onPressed: () {
                              // TODO : appeler le livreur
                            },
                            icon: const Icon(Icons.phone_outlined,
                                color: AppColors.orange, size: 22),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),

                    // Grille d'infos
                    _InfoRow(
                      icon: Icons.local_shipping_outlined,
                      label: 'Type',
                      value: order['delivery_type'] == 'immediat'
                          ? 'Immédiat'
                          : 'Programmé',
                    ),
                    _InfoRow(
                      icon: Icons.inventory_2_outlined,
                      label: 'Poids / Valeur',
                      value:
                          '${order['weight'] ?? '—'} kg${_formatAmount(order['declared_value']?.toString()) != '0' ? ' • ${_formatAmount(order['declared_value']?.toString())} FCFA' : ''}',
                      trailing: order['is_fragile'] == true
                          ? Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Fragile',
                                style: TextStyle(
                                  color: Colors.amber.shade800,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          : null,
                    ),
                    _InfoRow(
                      icon: Icons.calendar_today_outlined,
                      label: 'Date',
                      value: _formatDate(order['created_at']?.toString()),
                    ),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      label: 'Départ',
                      value:
                          order['pickup_address']?.toString() ?? 'Non spécifié',
                      multiline: true,
                    ),
                    _InfoRow(
                      icon: Icons.flag_outlined,
                      label: 'Arrivée',
                      value:
                          order['dropoff_address']?.toString() ?? 'Non spécifié',
                      multiline: true,
                    ),
                    if (order['instructions'] != null &&
                        order['instructions'].toString().isNotEmpty)
                      _InfoRow(
                        icon: Icons.notes_outlined,
                        label: 'Instructions',
                        value: order['instructions'].toString(),
                        italic: true,
                        multiline: true,
                      ),
                  ],
                ),
              ),

              // 3. PREUVE DU COLIS
              _SectionCard(
                title: 'Preuve de colis',
                icon: Icons.image_outlined,
                child: imageUrl.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              imageUrl,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return Container(
                                  height: 200,
                                  color: Colors.grey.shade100,
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.orange,
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  height: 200,
                                  color: Colors.grey.shade100,
                                  child: const Icon(Icons.broken_image,
                                      color: AppColors.grey, size: 48),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Photo du colis',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.black,
                                      ),
                                    ),
                                    Text(
                                      'image/jpeg',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  // TODO : ouvrir l'image en plein écran
                                },
                                icon: const Icon(Icons.open_in_new, size: 16),
                                label: const Text('Voir'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.orange,
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : const _NoPhotoWidget(),
              ),

              // 4. RÉSUMÉ DE LA MISSION
              _SectionCard(
                title: 'Résumé de la mission',
                icon: Icons.receipt_long_outlined,
                child: Column(
                  children: [
                    _SummaryRow(
                        label: 'Vendeur',
                        value: order['vendeur_company']?.toString() ?? 'N/A'),
                    _SummaryRow(
                      label: 'Livreur assigné',
                      value: order['livreur_name']?.toString() ?? 'Non assigné',
                      valueColor: order['livreur_name'] == 'Non assigné'
                          ? AppColors.grey
                          : AppColors.black,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1),
                    ),
                    _SummaryRow(
                      label: 'Montant total',
                      value: _formatAmount(order['total_amount']?.toString()) !=
                              '0'
                          ? '${_formatAmount(order['total_amount']?.toString())} FCFA'
                          : 'En calcul',
                      isBold: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Barre d'actions en bas
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _BottomActionsBar(
            status: status,
            isProcessing: _isProcessingAction,
            onMarkAsDelivered: _showDeliveryConfirmationModal,
            onMarkAsPaid: _markAsPaid,
            onReportProblem: () {
              // TODO : signaler problème
            },
          ),
        ),
      ],
    );
  }

  LatLng _getMapCenter() {
    if (_markers.isNotEmpty) {
      final latSum = _markers
          .map((m) => m.position.latitude)
          .reduce((a, b) => a + b);
      final lngSum = _markers
          .map((m) => m.position.longitude)
          .reduce((a, b) => a + b);
      return LatLng(latSum / _markers.length, lngSum / _markers.length);
    }
    // Libreville par défaut
    return const LatLng(0.4162, 9.4673);
  }
}

// ═══════════════════════════════════════════════════════
// WIDGETS D'ÉTAT
// ═══════════════════════════════════════════════════════

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            color: AppColors.orange,
            strokeWidth: 2.5,
          ),
          SizedBox(height: 16),
          Text(
            'Chargement des détails...',
            style: TextStyle(fontSize: 13, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline,
                  color: Colors.red.shade400, size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Erreur de chargement',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 0,
              ),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// WIDGETS UI
// ═══════════════════════════════════════════════════════

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
        border: Border.all(color: AppColors.greyLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.orange, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _AddressRow extends StatelessWidget {
  final Color color;
  final String label;
  final String address;

  const _AddressRow({
    required this.color,
    required this.label,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(top: 5),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label : ',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                TextSpan(
                  text: address,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final bool italic;
  final bool multiline;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.italic = false,
    this.multiline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.grey),
          const SizedBox(width: 8),
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.grey,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: multiline ? 4 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.black,
                fontWeight: FontWeight.w500,
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.grey,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 15 : 13,
              color: valueColor ?? AppColors.black,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoCoordinatesWidget extends StatelessWidget {
  const _NoCoordinatesWidget();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(Icons.location_off_outlined,
              size: 48, color: AppColors.grey.withOpacity(0.5)),
          const SizedBox(height: 8),
          const Text(
            'Coordonnées GPS non disponibles',
            style: TextStyle(fontSize: 13, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}

class _NoPhotoWidget extends StatelessWidget {
  const _NoPhotoWidget();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(Icons.image_not_supported_outlined,
              size: 48, color: AppColors.grey.withOpacity(0.5)),
          const SizedBox(height: 8),
          const Text(
            'Aucune photo du colis fournie',
            style: TextStyle(fontSize: 13, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}

class _BottomActionsBar extends StatelessWidget {
  final String? status;
  final bool isProcessing;
  final VoidCallback onMarkAsDelivered;
  final VoidCallback onMarkAsPaid;
  final VoidCallback onReportProblem;

  const _BottomActionsBar({
    required this.status,
    required this.isProcessing,
    required this.onMarkAsDelivered,
    required this.onMarkAsPaid,
    required this.onReportProblem,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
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
          // Bouton Signaler problème (si pas livré ni litige)
          if (status != 'livree' &&
              status != 'livre' &&
              status != 'litige')
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isProcessing ? null : onReportProblem,
                icon: const Icon(Icons.warning_amber_rounded, size: 18),
                label: const Text('Signaler'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.amber.shade700,
                  side: BorderSide(color: Colors.amber.shade300),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),

          if (status != 'livree' &&
              status != 'livre' &&
              status != 'litige')
            const SizedBox(width: 8),

          // Bouton Marquer comme livré (si en cours)
          if (status == 'en_cours' || status == 'en_route')
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: isProcessing ? null : onMarkAsDelivered,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Livré'),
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

          // Bouton Marquer comme payé
          if (status != 'livree' && status != 'livre') ...[
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: isProcessing ? null : onMarkAsPaid,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: isProcessing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : const Text('Payé'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}