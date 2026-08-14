import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';

enum InvoiceStatus { paid, pending, overdue }

class Invoice {
  final int backendId;
  final String id;
  final String period;
  final int amount;
  final String date;
  final InvoiceStatus status;
  final String? orderReference;

  const Invoice({
    required this.backendId,
    required this.id,
    required this.period,
    required this.amount,
    required this.date,
    required this.status,
    this.orderReference,
  });

  /// Convertit la réponse Laravel en modèle local
  factory Invoice.fromJson(Map<String, dynamic> json) {
    final int rawId = json['id'] ?? 0;
    final String invoiceNumber =
        json['invoice_number']?.toString() ?? 'FAC-$rawId';

    // Période : utilise order_reference si disponible, sinon la période de facture
    String period = json['period']?.toString() ?? '';
    if (period.isEmpty) {
      final orderRef = json['order_reference']?.toString();
      if (orderRef != null && orderRef.isNotEmpty) {
        period = 'Commande $orderRef';
      } else if (json['order_id'] != null) {
        period = 'Commande #${json['order_id']}';
      } else {
        period = invoiceNumber;
      }
    }

    return Invoice(
      backendId: rawId,
      id: invoiceNumber,
      period: period,
      amount: _parseInt(json['amount']),
      date: _formatDate(json['issued_at'] ?? json['created_at']),
      status: _mapStatus(json['status']?.toString() ?? ''),
      orderReference: json['order_reference']?.toString(),
    );
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static String _formatDate(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '-';
    try {
      final date = DateTime.parse(isoDate).toLocal();
      return DateFormat('dd MMM yyyy', 'fr_FR').format(date);
    } catch (_) {
      return '-';
    }
  }

  static InvoiceStatus _mapStatus(String status) {
    switch (status.toLowerCase()) {
      case 'payee':
      case 'paid':
      case 'reglee':
        return InvoiceStatus.paid;
      case 'en_attente':
      case 'pending':
      case 'unpaid':
        return InvoiceStatus.pending;
      case 'en_retard':
      case 'overdue':
      case 'late':
        return InvoiceStatus.overdue;
      default:
        return InvoiceStatus.pending;
    }
  }
}

class InvoicesTab extends StatefulWidget {
  const InvoicesTab({super.key});

  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  List<Invoice> _invoices = [];
  bool _isLoading = true;
  String? _error;

  // Pagination
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalItems = 0;

  // Loading spécifique pour une action (téléchargement/ouverture)
  int? _loadingInvoiceId;

  @override
  void initState() {
    super.initState();
    _fetchInvoices();
  }

  Future<void> _fetchInvoices({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await ApiClient.get(
        '/invoices',
        queryParams: {'page': page.toString()},
        withAuth: true,
      );

      final List<dynamic> data = response['data'] ?? [];
      final invoices = data
          .map((json) => Invoice.fromJson(Map<String, dynamic>.from(json)))
          .toList();

      // Extraction des métadonnées de pagination
      int lastPage = 1;
      int total = 0;
      if (response['meta'] is Map) {
        final meta = response['meta'] as Map;
        lastPage = (meta['last_page'] ?? 1) as int;
        total = (meta['total'] ?? 0) as int;
      } else if (response['pagination'] is Map) {
        // Fallback si ton backend utilise "pagination" au lieu de "meta"
        final pag = response['pagination'] as Map;
        lastPage = (pag['last_page'] ?? 1) as int;
        total = (pag['total'] ?? 0) as int;
      }

      if (!mounted) return;
      setState(() {
        _invoices = invoices;
        _currentPage = page;
        _lastPage = lastPage;
        _totalItems = total;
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
        _error = 'Erreur inattendue lors du chargement.';
        _isLoading = false;
      });
    }
  }

  int get _totalPending => _invoices
      .where((i) => i.status == InvoiceStatus.pending)
      .fold(0, (sum, i) => sum + i.amount);

  /// Télécharge le PDF, le sauvegarde dans le cache, puis l'ouvre
  Future<void> _viewInvoice(Invoice invoice) async {
    await _handleInvoiceFile(
      invoice: invoice,
      action: 'view',
    );
  }

  /// Télécharge le PDF et le sauvegarde dans les documents
  Future<void> _downloadInvoice(Invoice invoice) async {
    await _handleInvoiceFile(
      invoice: invoice,
      action: 'download',
    );
  }

  Future<void> _handleInvoiceFile({
    required Invoice invoice,
    required String action,
  }) async {
    setState(() => _loadingInvoiceId = invoice.backendId);

    try {
      final result = await ApiClient.downloadFile(
        '/invoices/${invoice.backendId}/download',
        withAuth: true,
      );

      final fileName = '${invoice.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';
      final directory = action == 'download'
          ? await getApplicationDocumentsDirectory()
          : await getTemporaryDirectory();

      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(result.bytes);

      if (!mounted) return;

      if (action == 'view') {
        // Ouvrir avec l'app PDF native
        final openResult = await OpenFilex.open(file.path);
        if (openResult.type != ResultType.done) {
          _showSnack(
            "Impossible d'ouvrir le PDF. Installez une application PDF.",
            color: Colors.red,
          );
        }
      } else {
        _showSnack(
          'Facture téléchargée : ${file.path}',
          color: Colors.green,
          duration: const Duration(seconds: 3),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      _showSnack(
        e.displayMessage,
        color: Colors.red,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnack(
        'Impossible de récupérer la facture : $e',
        color: Colors.red,
      );
    } finally {
      if (mounted) setState(() => _loadingInvoiceId = null);
    }
  }

  void _showSnack(String msg, {Color? color, Duration? duration}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      duration: duration ?? const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        color: AppColors.orange,
        onRefresh: () => _fetchInvoices(page: _currentPage),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ─── Header ───
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Factures',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isLoading
                          ? 'Chargement...'
                          : _totalItems > 0
                              ? '$_totalItems facture(s) générée(s).'
                              : 'Historique et suivi de vos factures',
                      style:
                          const TextStyle(fontSize: 13, color: AppColors.grey),
                    ),
                  ],
                ),
              ),
            ),

            // ─── Carte "À payer" (total dynamique) ───
            if (!_isLoading && _totalPending > 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.orangeLight,
                      borderRadius: BorderRadius.circular(18),
                      border:
                          Border.all(color: AppColors.orange.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.warning_rounded,
                              color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('À payer',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.grey,
                                      fontWeight: FontWeight.w500)),
                              const SizedBox(height: 2),
                              Text(
                                '${_formatAmount(_totalPending)} FCFA',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.orange,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('Payer',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // ─── États globaux ───
            if (_isLoading && _invoices.isEmpty)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.orange),
                ),
              )
            else if (_error != null && _invoices.isEmpty)
              SliverFillRemaining(
                child: _ErrorState(
                  message: _error!,
                  onRetry: () => _fetchInvoices(page: 1),
                ),
              )
            else if (_invoices.isEmpty)
              const SliverFillRemaining(
                child: _EmptyState(),
              )
            else ...[
              // ─── Titre section ───
              const SliverToBoxAdapter(
                child: Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Text(
                    'Historique',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ),

              // ─── Liste des factures ───
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _InvoiceCard(
                      invoice: _invoices[i],
                      isLoading: _loadingInvoiceId == _invoices[i].backendId,
                      onView: () => _viewInvoice(_invoices[i]),
                      onDownload: () => _downloadInvoice(_invoices[i]),
                    ),
                    childCount: _invoices.length,
                  ),
                ),
              ),

              // ─── Pagination ───
              if (_lastPage > 1)
                SliverToBoxAdapter(
                  child: _PaginationBar(
                    currentPage: _currentPage,
                    lastPage: _lastPage,
                    isLoading: _isLoading,
                    onPageChanged: (page) => _fetchInvoices(page: page),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ],
        ),
      ),
    );
  }

  String _formatAmount(int value) {
    return value
        .toString()
        .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');
  }
}

// ═══════════════════════════════════════════════════════
// CARTE DE FACTURE AVEC BOUTONS D'ACTION
// ═══════════════════════════════════════════════════════

class _InvoiceCard extends StatelessWidget {
  final Invoice invoice;
  final bool isLoading;
  final VoidCallback onView;
  final VoidCallback onDownload;

  const _InvoiceCard({
    required this.invoice,
    required this.isLoading,
    required this.onView,
    required this.onDownload,
  });

  Color get _color {
    switch (invoice.status) {
      case InvoiceStatus.paid:
        return AppColors.green;
      case InvoiceStatus.pending:
        return AppColors.orange;
      case InvoiceStatus.overdue:
        return AppColors.red;
    }
  }

  String get _label {
    switch (invoice.status) {
      case InvoiceStatus.paid:
        return 'Payée';
      case InvoiceStatus.pending:
        return 'En attente';
      case InvoiceStatus.overdue:
        return 'En retard';
    }
  }

  IconData get _icon {
    switch (invoice.status) {
      case InvoiceStatus.paid:
        return Icons.check_circle_rounded;
      case InvoiceStatus.pending:
        return Icons.schedule_rounded;
      case InvoiceStatus.overdue:
        return Icons.error_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final formatted = invoice.amount
        .toString()
        .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]} ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon, color: _color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.period,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 12, color: AppColors.grey),
                        const SizedBox(width: 4),
                        Text(
                          invoice.id,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      invoice.date,
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.grey.withOpacity(0.8)),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$formatted FCFA',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _label,
                      style: TextStyle(
                          color: _color,
                          fontSize: 10,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // ─── Boutons d'action ───
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.visibility_outlined,
                  label: 'Voir',
                  color: AppColors.black,
                  isLoading: isLoading,
                  onTap: onView,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  icon: Icons.download_outlined,
                  label: 'Télécharger',
                  color: AppColors.orange,
                  isLoading: isLoading,
                  onTap: onDownload,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLoading;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: isLoading
            ? const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PAGINATION
// ═══════════════════════════════════════════════════════

class _PaginationBar extends StatelessWidget {
  final int currentPage;
  final int lastPage;
  final bool isLoading;
  final ValueChanged<int> onPageChanged;

  const _PaginationBar({
    required this.currentPage,
    required this.lastPage,
    required this.isLoading,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.cardShadow,
        ),
        child: Row(
          children: [
            IconButton(
              onPressed:
                  isLoading || currentPage == 1 ? null : () => onPageChanged(currentPage - 1),
              icon: const Icon(Icons.chevron_left_rounded),
              color: AppColors.black,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
            Expanded(
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Page $currentPage / $lastPage',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
              ),
            ),
            IconButton(
              onPressed: isLoading || currentPage == lastPage
                  ? null
                  : () => onPageChanged(currentPage + 1),
              icon: const Icon(Icons.chevron_right_rounded),
              color: AppColors.black,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ÉTATS
// ═══════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 56, color: AppColors.grey.withOpacity(0.4)),
            const SizedBox(height: 12),
            const Text(
              'Aucune facture',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Aucune facture disponible pour le moment.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.grey),
            ),
          ],
        ),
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
            Icon(Icons.error_outline,
                size: 48, color: Colors.red.shade400),
            const SizedBox(height: 12),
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
                foregroundColor: Colors.white,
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