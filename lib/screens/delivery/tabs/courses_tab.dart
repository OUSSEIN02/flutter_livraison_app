import 'package:delivo/screens/delivery/delivery_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../services/api_client.dart'; 

class _Palette {
  static const bg = Color(0xFFF7F7FA);
  static const card = Colors.white;
  static const stroke = Color(0xFFEDEDF2);
  static const orange = Color(0xFFFF7A00);
  static const orangeDark = Color(0xFFE86A00);
  static const orangeSoft = Color(0xFFFFF0DF);
  static const black = Color(0xFF161616);
  static const blackSoft = Color(0xFF3E3E3E);
  static const green = Color(0xFF16A34A);
  static const red = Color(0xFFDC2626);
  static const blue = Color(0xFF2563EB);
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

// ✅ Ajout du statut "accepted" pour distinguer les courses déjà acceptées
enum CourseStatus { pending, accepted, delivered, cancelled }
class Course {
  final int backendId;
  final String id;
  final String customer;
  final String pickup;
  final String dropoff;
  final int amount;
  final String date;
  final String distance;
  final String duration;
  final String? packagePhoto;
  final CourseStatus status;
  
  // 🆕 Coordonnées GPS
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;

  const Course({
    required this.backendId,
    required this.id,
    required this.customer,
    required this.pickup,
    required this.dropoff,
    required this.amount,
    required this.date,
    required this.distance,
    required this.duration,
    this.packagePhoto,
    required this.status,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    final String formattedId = json['id']?.toString() ?? '#CMD-0';
    int backendId = json['backend_id'] ?? 0;
    
    if (backendId == 0) {
      try {
        final match = RegExp(r'\d+').firstMatch(formattedId);
        if (match != null) backendId = int.parse(match.group(0)!);
      } catch (_) {}
    }

    final String durationStr = json['duration']?.toString().trim() ?? '';

    return Course(
      backendId: backendId,
      id: formattedId,
      customer: (json['customer'] ?? 'Client').toString(),
      pickup: (json['pickup'] ?? '—').toString(),
      dropoff: (json['dropoff'] ?? '—').toString(),
      amount: _parseDouble(json['amount']).toInt(),
      date: _formatDate(json['date']?.toString()),
      distance: (json['distance'] ?? '—').toString(),
      duration: durationStr.isEmpty ? '—' : durationStr,
      packagePhoto: json['package_photo']?.toString(),
      pickupLat: _parseNullableDouble(json['pickup_lat']),
      pickupLng: _parseNullableDouble(json['pickup_lng']),
      dropoffLat: _parseNullableDouble(json['dropoff_lat']),
      dropoffLng: _parseNullableDouble(json['dropoff_lng']),
      status: _mapStatus(json['status']?.toString() ?? ''),
    );
  }

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static String _formatDate(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '—';
    try {
      final DateTime date = DateTime.parse(isoDate).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateOnly = DateTime(date.year, date.month, date.day);

      if (dateOnly == today) return DateFormat('HH:mm').format(date);
      if (dateOnly == yesterday) return 'Hier';
      return DateFormat('dd MMM', 'fr_FR').format(date);
    } catch (_) {
      return '—';
    }
  }

  static CourseStatus _mapStatus(String status) {
    switch (status.toLowerCase()) {
      case 'en_cours':
      case 'assignee':
        return CourseStatus.accepted;
      case 'recherche_en_cours':
      case 'elargissement':
      case 'en_attente_recherche':
      case 'en_attente':
      case 'pending':
        return CourseStatus.pending;
      case 'livree':
      case 'delivered':
        return CourseStatus.delivered;
      case 'annulee':
      case 'cancelled':
      case 'litige':
        return CourseStatus.cancelled;
      default:
        return CourseStatus.pending;
    }
  }
}
class CoursesTab extends StatefulWidget {
  const CoursesTab({super.key});

  @override
  State<CoursesTab> createState() => _CoursesTabState();
}

class _CoursesTabState extends State<CoursesTab> {
  CourseStatus _filter = CourseStatus.pending;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<Course> _courses = [];
  bool _isLoading = true;
  String? _error;
  int? _acceptingCourseId;

  @override
  void initState() {
    super.initState();
    _fetchCourses();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchCourses() async {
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

      final courses = data.map((json) {
        return Course.fromJson(Map<String, dynamic>.from(json as Map));
      }).toList();

      if (!mounted) return;
      setState(() {
        _courses = courses;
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
        _error = e.toString(); 
        _isLoading = false;
      });
    }
  }

  Future<void> _acceptCourse(Course course) async {
  setState(() => _acceptingCourseId = course.backendId);

  try {
    await ApiClient.post(
      '/delivery-requests/${course.backendId}/accept',
      {},
      withAuth: true,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Course ${course.id} acceptée avec succès'),
        backgroundColor: _Palette.green,
        duration: const Duration(seconds: 2),
      ),
    );

    // 🆕 Navigation vers la page de suivi
    if (course.pickupLat != null && course.pickupLng != null) {
      await Navigator.push(
        context,
       MaterialPageRoute(
        builder: (_) => DeliveryMapScreen(
          orderId: course.backendId,
          pickupAddress: course.pickup,
          dropoffAddress: course.dropoff,
          pickupLat: course.pickupLat,
          pickupLng: course.pickupLng,
          dropoffLat: course.dropoffLat,
          dropoffLng: course.dropoffLng,
          customer: course.customer,  // ✅ Changé de customerId à customer
          amount: course.amount,
        ),
      ),
      );
    }

    await _fetchCourses();
  } on ApiException catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(e.userFriendlyMessage ?? 'Erreur lors de l\'acceptation'),
        backgroundColor: _Palette.red,
      ),
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Une erreur inattendue est survenue'),
        backgroundColor: _Palette.red,
      ),
    );
  } finally {
    if (mounted) setState(() => _acceptingCourseId = null);
  }
}

  List<Course> get _filtered {
    var result = _courses;

    if (_filter != CourseStatus.pending || _filter != CourseStatus.accepted) {
      // Filtre exact pour tous les statuts
      result = result.where((c) => c.status == _filter).toList();
    } else {
      result = result.where((c) => c.status == _filter).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((c) {
        return c.id.toLowerCase().contains(q) ||
            c.customer.toLowerCase().contains(q) ||
            c.pickup.toLowerCase().contains(q) ||
            c.dropoff.toLowerCase().contains(q);
      }).toList();
    }

    return result;
  }

  int get _totalPending => _courses.where((c) => c.status == CourseStatus.pending).length;
  int get _totalAccepted => _courses.where((c) => c.status == CourseStatus.accepted).length;
  int get _totalDelivered => _courses.where((c) => c.status == CourseStatus.delivered).length;
  int get _totalCancelled => _courses.where((c) => c.status == CourseStatus.cancelled).length;

  void _setFilter(CourseStatus v) => setState(() => _filter = v);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        color: _Palette.orange,
        onRefresh: _fetchCourses,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(), 
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mes courses', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _Palette.textPrimary)),
                    SizedBox(height: 4),
                    Text('Gérez et consultez vos courses', style: TextStyle(fontSize: 13, color: _Palette.textSecondary)),
                  ],
                ),
              ),
            ),

            // ✅ 4 statistiques au lieu de 3
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _StatChip(icon: Icons.notifications_active_rounded, label: 'À accepter', value: '$_totalPending', color: _Palette.orange),
                    const SizedBox(width: 8),
                    _StatChip(icon: Icons.check_circle_outline_rounded, label: 'Acceptées', value: '$_totalAccepted', color: _Palette.blue),
                    const SizedBox(width: 8),
                    _StatChip(icon: Icons.check_circle_rounded, label: 'Livrées', value: '$_totalDelivered', color: _Palette.green),
                    const SizedBox(width: 8),
                    _StatChip(icon: Icons.cancel_rounded, label: 'Annulées', value: '$_totalCancelled', color: _Palette.red),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: _Palette.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _Palette.stroke),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      const Icon(Icons.search_rounded, color: _Palette.textSecondary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) => setState(() => _searchQuery = value),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Rechercher une course…',
                            hintStyle: TextStyle(fontSize: 13, color: _Palette.textSecondary),
                          ),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: _Palette.textSecondary, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // ✅ 4 filtres au lieu de 3
            SliverToBoxAdapter(
              child: SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _FilterChip(label: 'À accepter', value: CourseStatus.pending, current: _filter, count: _totalPending, onChanged: _setFilter),
                    _FilterChip(label: 'Acceptées', value: CourseStatus.accepted, current: _filter, count: _totalAccepted, onChanged: _setFilter),
                    _FilterChip(label: 'Livrées', value: CourseStatus.delivered, current: _filter, count: _totalDelivered, onChanged: _setFilter),
                    _FilterChip(label: 'Annulées', value: CourseStatus.cancelled, current: _filter, count: _totalCancelled, onChanged: _setFilter),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            if (_isLoading && _courses.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: _LoadingState())
            else if (_error != null && _courses.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _ErrorState(message: _error!, onRetry: _fetchCourses))
            else if (_filtered.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _courses.isNotEmpty ? const _NoFilterMatchState() : const _EmptyState())
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _CourseCard(
                      course: _filtered[i],
                      isAccepting: _acceptingCourseId == _filtered[i].backendId,
                      onAccept: () => _acceptCourse(_filtered[i]),
                    ),
                    childCount: _filtered.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator(color: _Palette.orange, strokeWidth: 2.5));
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
            Container(width: 80, height: 80, decoration: BoxDecoration(color: _Palette.red.withOpacity(0.1), shape: BoxShape.circle), child: const Icon(Icons.error_outline_rounded, color: _Palette.red, size: 36)),
            const SizedBox(height: 16),
            const Text('Erreur de chargement', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _Palette.textPrimary)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: _Palette.red)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(backgroundColor: _Palette.orange, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), elevation: 0),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 80, height: 80, decoration: const BoxDecoration(color: _Palette.orangeSoft, shape: BoxShape.circle), child: const Icon(Icons.receipt_long_rounded, color: _Palette.orange, size: 36)),
          const SizedBox(height: 16),
          const Text('Aucune course', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _Palette.textPrimary)),
          const SizedBox(height: 4),
          const Text('Tirez vers le bas pour actualiser', style: TextStyle(fontSize: 12.5, color: _Palette.textSecondary)),
        ],
      ),
    );
  }
}

class _NoFilterMatchState extends StatelessWidget {
  const _NoFilterMatchState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, size: 56, color: _Palette.textSecondary.withOpacity(0.5)),
          const SizedBox(height: 12),
          const Text('Aucun résultat', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _Palette.textPrimary)),
          const SizedBox(height: 4),
          const Text('Aucune course ne correspond à vos critères', style: TextStyle(fontSize: 12.5, color: _Palette.textSecondary)),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _StatChip({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(color: _Palette.card, borderRadius: BorderRadius.circular(14), boxShadow: _Palette.cardShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _Palette.textPrimary)),
            Text(label, style: const TextStyle(fontSize: 10, color: _Palette.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final CourseStatus value;
  final CourseStatus current;
  final int count;
  final ValueChanged<CourseStatus> onChanged;
  const _FilterChip({required this.label, required this.value, required this.current, required this.count, required this.onChanged});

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
            color: active ? _Palette.black : _Palette.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? _Palette.black : _Palette.stroke),
            boxShadow: active ? null : _Palette.cardShadow,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: TextStyle(color: active ? Colors.white : _Palette.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600)),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: active ? _Palette.orange : _Palette.orange.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                  child: Text('$count', style: TextStyle(color: active ? Colors.white : _Palette.orange, fontSize: 10.5, fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  final Course course;
  final bool isAccepting;
  final VoidCallback onAccept;
  
  const _CourseCard({
    required this.course,
    required this.isAccepting,
    required this.onAccept,
  });

  // ✅ Couleurs selon le statut
  Color get _statusColor {
    switch (course.status) {
      case CourseStatus.pending: return _Palette.orange;
      case CourseStatus.accepted: return _Palette.blue;
      case CourseStatus.delivered: return _Palette.green;
      case CourseStatus.cancelled: return _Palette.red;
    }
  }

  // ✅ Labels selon le statut
  String get _statusLabel {
    switch (course.status) {
      case CourseStatus.pending: return 'À accepter';
      case CourseStatus.accepted: return 'Acceptée';
      case CourseStatus.delivered: return 'Livrée';
      case CourseStatus.cancelled: return 'Annulée';
    }
  }

  // ✅ Icônes selon le statut
  IconData get _statusIcon {
    switch (course.status) {
      case CourseStatus.pending: return Icons.notifications_active_rounded;
      case CourseStatus.accepted: return Icons.check_circle_outline_rounded;
      case CourseStatus.delivered: return Icons.check_circle_rounded;
      case CourseStatus.cancelled: return Icons.cancel_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPending = course.status == CourseStatus.pending;
    final isAccepted = course.status == CourseStatus.accepted;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(18),
        // ✅ Bordure colorée selon le statut
        border: Border.all(
          color: isPending 
              ? _Palette.orange.withOpacity(0.4) 
              : isAccepted 
                  ? _Palette.blue.withOpacity(0.4) 
                  : _Palette.stroke,
          width: (isPending || isAccepted) ? 1.5 : 1,
        ),
        boxShadow: _Palette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Text(course.id, style: TextStyle(color: _statusColor, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Icon(_statusIcon, color: _statusColor, size: 14),
              const SizedBox(width: 4),
              Text(_statusLabel, style: TextStyle(color: _statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(course.date, style: const TextStyle(fontSize: 11, color: _Palette.textSecondary)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(width: 28, height: 28, decoration: BoxDecoration(color: _Palette.orange.withOpacity(0.15), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.store_rounded, color: _Palette.orange, size: 16)),
                  Container(width: 2, height: 14, color: _Palette.stroke),
                  Container(width: 28, height: 28, decoration: BoxDecoration(color: _Palette.green.withOpacity(0.15), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.location_on_rounded, color: _Palette.green, size: 16)),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.pickup, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _Palette.textPrimary)),
                    const SizedBox(height: 18),
                    Text(course.dropoff, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _Palette.textPrimary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.route_outlined, color: _Palette.textSecondary, size: 14),
              const SizedBox(width: 4),
              Text(course.distance, style: const TextStyle(fontSize: 12, color: _Palette.textSecondary)),
              const SizedBox(width: 12),
              const Icon(Icons.access_time_rounded, color: _Palette.textSecondary, size: 14),
              const SizedBox(width: 4),
              Text(course.duration, style: const TextStyle(fontSize: 12, color: _Palette.textSecondary)),
              const Spacer(),
              Text('${course.amount.toString().replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]} ")} FCFA', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _Palette.textPrimary)),
            ],
          ),
          
          // ✅ Boutons différents selon le statut
          if (isPending) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isAccepting ? null : onAccept,
                icon: isAccepting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline, size: 16),
                label: Text(
                  isAccepting ? 'Acceptation...' : 'Accepter la course',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _Palette.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ] else if (isAccepted) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  // TODO: Naviguer vers la page de suivi de livraison
                  // Navigator.push(context, MaterialPageRoute(builder: (_) => OrderTrackingScreen(courseId: course.backendId)));
                },
                icon: const Icon(Icons.navigation_rounded, size: 16),
                label: const Text(
                  'Continuer la livraison',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _Palette.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}