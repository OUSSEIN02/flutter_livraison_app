import 'package:delivo/screens/seller/details/order_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart'; 

enum OrderStatus { all, pending, enRoute, pickedUp, delivered, cancelled }

/// Modèle de commande local (adapté depuis la réponse Laravel)
class Order {
  final int backendId;
  final String id;
  final String customer;
  final String from;
  final String to;
  final int amount;
  final String time;
  final OrderStatus status;

  const Order({
    required this.backendId,
    required this.id,
    required this.customer,
    required this.from,
    required this.to,
    required this.amount,
    required this.time,
    required this.status,
  });

  /// Factory : convertit la réponse Laravel en modèle local
  factory Order.fromJson(Map<String, dynamic> json) {
    final int rawId = json['id'] ?? 0;
    final String formattedId = '#CMD-${rawId.toString().padLeft(4, '0')}';

    // Montant : total_amount prioritaire, fallback sur declared_value
    double amount = _parseDouble(json['total_amount']);
    if (amount == 0) amount = _parseDouble(json['declared_value']);

    // Customer : vendeur.name, sinon pickup_name, sinon fallback
    String customer = 'Client';
    final vendeur = json['vendeur'];
    if (vendeur != null && vendeur['name'] != null) {
      customer = vendeur['name'].toString();
    } else {
      customer = (json['pickup_name'] ?? 'Client').toString();
    }

    return Order(
      backendId: rawId,
      id: formattedId,
      customer: customer,
      from: (json['pickup_name'] ?? '—').toString(),
      to: (json['dropoff_name'] ?? '—').toString(),
      amount: amount.toInt(),
      time: _formatDate(json['created_at']?.toString()),
      status: _mapStatus(json['status']?.toString() ?? ''),
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  /// Formatage intelligent de la date :
  /// - Aujourd'hui → "HH:mm"
  /// - Hier → "Hier"
  /// - Plus ancien → "dd MMM"
  static String _formatDate(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '—';
    try {
      final DateTime date = DateTime.parse(isoDate).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateOnly = DateTime(date.year, date.month, date.day);

      if (dateOnly == today) {
        return DateFormat('HH:mm').format(date);
      } else if (dateOnly == yesterday) {
        return 'Hier';
      } else {
        return DateFormat('dd MMM', 'fr_FR').format(date);
      }
    } catch (_) {
      return '—';
    }
  }

  /// Mapping des statuts backend Laravel → enum frontend
  static OrderStatus _mapStatus(String status) {
    switch (status.toLowerCase()) {
      case 'en_attente':
      case 'pending':
        return OrderStatus.pending;
      case 'en_cours':
      case 'en_route':
      case 'assigned':
      case 'assigned_to_driver':
        return OrderStatus.enRoute;
      case 'recupere':
      case 'picked_up':
      case 'pris_en_charge':
        return OrderStatus.pickedUp;
      case 'livre':
      case 'delivered':
      case 'termine':
        return OrderStatus.delivered;
      case 'annule':
      case 'annulee':
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }
}

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  OrderStatus _filter = OrderStatus.all;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<Order> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        withAuth: true,
      );

      final List<dynamic> data = response['data'] ?? [];
      final orders = data
          .map((json) => Order.fromJson(Map<String, dynamic>.from(json)))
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

  /// Filtre combiné : statut + recherche textuelle
  List<Order> get _filtered {
    var result = _orders;

    // 1. Filtre par statut
    if (_filter != OrderStatus.all) {
      result = result.where((o) => o.status == _filter).toList();
    }

    // 2. Filtre par recherche textuelle
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((o) {
        return o.id.toLowerCase().contains(q) ||
            o.customer.toLowerCase().contains(q) ||
            o.from.toLowerCase().contains(q) ||
            o.to.toLowerCase().contains(q);
      }).toList();
    }

    return result;
  }

  void _setFilter(OrderStatus v) => setState(() => _filter = v);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ===== Header =====
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Commandes',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isLoading
                      ? 'Chargement…'
                      : '${_orders.length} commandes au total',
                  style: const TextStyle(fontSize: 13, color: AppColors.grey),
                ),
              ],
            ),
          ),

          // ===== Barre de recherche =====
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.greyLight),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  const Icon(Icons.search_rounded,
                      color: AppColors.grey, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Rechercher une commande…',
                        hintStyle:
                            TextStyle(fontSize: 13, color: AppColors.grey),
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: AppColors.grey, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ===== Filtres horizontaux =====
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _FilterChip(
                    label: 'Toutes',
                    value: OrderStatus.all,
                    current: _filter,
                    onChanged: _setFilter),
                _FilterChip(
                    label: 'En attente',
                    value: OrderStatus.pending,
                    current: _filter,
                    onChanged: _setFilter),
                _FilterChip(
                    label: 'En route',
                    value: OrderStatus.enRoute,
                    current: _filter,
                    onChanged: _setFilter),
                _FilterChip(
                    label: 'Récupérées',
                    value: OrderStatus.pickedUp,
                    current: _filter,
                    onChanged: _setFilter),
                _FilterChip(
                    label: 'Livrées',
                    value: OrderStatus.delivered,
                    current: _filter,
                    onChanged: _setFilter),
                _FilterChip(
                    label: 'Annulées',
                    value: OrderStatus.cancelled,
                    current: _filter,
                    onChanged: _setFilter),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ===== Contenu principal =====
          Expanded(
            child: _isLoading
                ? const _LoadingState()
                : _error != null
                    ? _ErrorState(message: _error!, onRetry: _fetchOrders)
                    : RefreshIndicator(
                        color: AppColors.orange,
                        onRefresh: _fetchOrders,
                        child: _filtered.isEmpty
                            ? ListView(
                                // nécessaire pour que RefreshIndicator fonctionne
                                children: [
                                  SizedBox(
                                    height:
                                        MediaQuery.of(context).size.height *
                                            0.5,
                                    child: _filtered.isEmpty &&
                                            _orders.isNotEmpty
                                        ? const _NoFilterMatchState()
                                        : const _EmptyState(),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 0, 20, 20),
                                physics:
                                    const AlwaysScrollableScrollPhysics(),
                                itemCount: _filtered.length,
                               itemBuilder: (context, index) {
                                  final order = _filtered[index];
                                  return GestureDetector(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => OrderDetailScreen(orderId: order.backendId),
                                        ),
                                      );
                                    },
                                    child: _OrderRow(order: order),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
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
      child: CircularProgressIndicator(
        color: AppColors.orange,
        strokeWidth: 2.5,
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
              child: Icon(Icons.error_outline_rounded,
                  color: Colors.red.shade400, size: 36),
            ),
            const SizedBox(height: 16),
            const Text(
              'Erreur de chargement',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: AppColors.grey),
            ),
            const SizedBox(height: 16),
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
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// FILTRES
// ═══════════════════════════════════════════════════════

class _FilterChip extends StatelessWidget {
  final String label;
  final OrderStatus value;
  final OrderStatus current;
  final ValueChanged<OrderStatus> onChanged;

  const _FilterChip({
    required this.label,
    required this.value,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final active = current == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: active ? AppColors.orange : AppColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: active ? AppColors.orange : AppColors.greyLight),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? AppColors.white : AppColors.black,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// LIGNE DE COMMANDE
// ═══════════════════════════════════════════════════════

class _OrderRow extends StatelessWidget {
  final Order order;
  const _OrderRow({required this.order});

  Color get _color {
    switch (order.status) {
      case OrderStatus.pending:
        return AppColors.orange;
      case OrderStatus.enRoute:
        return AppColors.blue;
      case OrderStatus.pickedUp:
        return AppColors.orange;
      case OrderStatus.delivered:
        return AppColors.green;
      case OrderStatus.cancelled:
        return AppColors.red;
      case OrderStatus.all:
        return AppColors.grey;
    }
  }

  IconData get _icon {
    switch (order.status) {
      case OrderStatus.pending:
        return Icons.access_time_rounded;
      case OrderStatus.enRoute:
        return Icons.two_wheeler_rounded;
      case OrderStatus.pickedUp:
        return Icons.inventory_2_outlined;
      case OrderStatus.delivered:
        return Icons.check_circle_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_rounded;
      case OrderStatus.all:
        return Icons.receipt_long;
    }
  }

  String get _label {
    switch (order.status) {
      case OrderStatus.pending:
        return 'En attente';
      case OrderStatus.enRoute:
        return 'En route';
      case OrderStatus.pickedUp:
        return 'Récupérée';
      case OrderStatus.delivered:
        return 'Livrée';
      case OrderStatus.cancelled:
        return 'Annulée';
      case OrderStatus.all:
        return '';
    }
  }

  String get _amountLabel {
    if (order.amount == 0) return '—';
    final s = order.amount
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
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, color: _color, size: 20),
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
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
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
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  order.customer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.grey,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.from} → ${order.to}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.grey),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(order.time,
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.grey)),
              const SizedBox(height: 4),
              Text(
                _amountLabel,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded,
              color: AppColors.grey, size: 20),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ÉTATS VIDES
// ═══════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: AppColors.orangeLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.receipt_long_rounded,
                color: AppColors.orange, size: 36),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aucune commande',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tirez vers le bas pour actualiser',
            style: TextStyle(fontSize: 12.5, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}

/// Affiché quand la recherche/filtre ne trouve rien,
/// mais qu'il y a bien des commandes au total.
class _NoFilterMatchState extends StatelessWidget {
  const _NoFilterMatchState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded,
              size: 56, color: AppColors.grey.withOpacity(0.5)),
          const SizedBox(height: 12),
          const Text(
            'Aucun résultat',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black),
          ),
          const SizedBox(height: 4),
          const Text(
            'Aucune commande ne correspond à vos critères',
            style: TextStyle(fontSize: 12.5, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}