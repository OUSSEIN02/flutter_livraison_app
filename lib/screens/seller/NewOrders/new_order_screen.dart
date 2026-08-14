import 'dart:io';
import 'dart:math';

import 'package:delivo/screens/seller/NewOrders/OrderSearchingScreen.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';
import 'package:delivo/widgets/map_picker_screen.dart';

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key});

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  static const int MAX_FILE_SIZE = 5 * 1024 * 1024; // 5 Mo

  final _formKey = GlobalKey<FormState>();

  // Contrôleurs
  final _pickupNameCtrl = TextEditingController();
  final _pickupAddressCtrl = TextEditingController();
  final _dropoffNameCtrl = TextEditingController();
  final _dropoffAddressCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _declaredValueCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  // Coordonnées GPS
  double? _pickupLat, _pickupLng, _dropoffLat, _dropoffLng;
  double? _distance;

  // Autres champs
  bool _isFragile = false;
  String _deliveryType = 'immediat';
  DateTime? _scheduledDate;
  XFile? _packagePhoto;

  bool _isLoading = false;
  Map<String, String> _errors = {};

  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _pickupNameCtrl.dispose();
    _pickupAddressCtrl.dispose();
    _dropoffNameCtrl.dispose();
    _dropoffAddressCtrl.dispose();
    _weightCtrl.dispose();
    _declaredValueCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════
  // CALCUL DE LA DISTANCE (Haversine)
  // ═══════════════════════════════════════════════════════

  double _degToRad(double deg) => deg * (pi / 180);

  double _calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) *
            cos(_degToRad(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  void _updateDistance() {
    if (_pickupLat != null &&
        _pickupLng != null &&
        _dropoffLat != null &&
        _dropoffLng != null) {
      final dist = _calculateDistance(
        _pickupLat!, _pickupLng!,
        _dropoffLat!, _dropoffLng!,
      );
      setState(() => _distance = dist);
    } else {
      setState(() => _distance = null);
    }
  }

  // ═══════════════════════════════════════════════════════
  // SÉLECTION SUR LA CARTE
  // ═══════════════════════════════════════════════════════

  Future<void> _pickOnMap({required bool isPickup}) async {
    final result = await Navigator.push<MapPickerResult>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(
          initialLat: isPickup ? _pickupLat : _dropoffLat,
          initialLng: isPickup ? _pickupLng : _dropoffLng,
        ),
      ),
    );

    if (result == null) return;

    setState(() {
      if (isPickup) {
        _pickupLat = result.lat;
        _pickupLng = result.lng;
        _pickupAddressCtrl.text = result.address;
        if (_pickupNameCtrl.text.isEmpty) {
          _pickupNameCtrl.text = result.address.split(',').first;
        }
        _errors.remove('pickup_address');
      } else {
        _dropoffLat = result.lat;
        _dropoffLng = result.lng;
        _dropoffAddressCtrl.text = result.address;
        if (_dropoffNameCtrl.text.isEmpty) {
          _dropoffNameCtrl.text = result.address.split(',').first;
        }
        _errors.remove('dropoff_address');
      }
    });

    _updateDistance();
  }

  // ═══════════════════════════════════════════════════════
  // PHOTO DU COLIS
  // ═══════════════════════════════════════════════════════

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir depuis la galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (file == null) return;

      final size = await file.length();
      if (size > MAX_FILE_SIZE) {
        _showSnack('La photo ne doit pas dépasser 5 Mo.', color: Colors.red);
        return;
      }

      setState(() {
        _packagePhoto = file;
        _errors.remove('package_photo');
      });
    } catch (_) {
      _showSnack('Impossible de récupérer la photo.', color: Colors.red);
    }
  }

  void _removePhoto() => setState(() => _packagePhoto = null);

  // ═══════════════════════════════════════════════════════
  // DATE PROGRAMMÉE
  // ═══════════════════════════════════════════════════════

  Future<void> _pickScheduledDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: _scheduledDate != null
          ? TimeOfDay.fromDateTime(_scheduledDate!)
          : const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null) return;

    setState(() {
      _scheduledDate = DateTime(
        date.year, date.month, date.day, time.hour, time.minute,
      );
      _errors.remove('scheduled_date');
    });
  }

  // ═══════════════════════════════════════════════════════
  // NAVIGATION VERS RÉCAPITULATIF
  // ═══════════════════════════════════════════════════════

  Future<void> _goToSummary() async {
    final localErrors = <String, String>{};
    if (_pickupNameCtrl.text.trim().isEmpty) {
      localErrors['pickup_name'] = 'Le lieu de récupération est requis.';
    }
    if (_pickupAddressCtrl.text.trim().isEmpty) {
      localErrors['pickup_address'] = 'L\'adresse de récupération est requise.';
    }
    if (_dropoffNameCtrl.text.trim().isEmpty) {
      localErrors['dropoff_name'] = 'Le destinataire est requis.';
    }
    if (_dropoffAddressCtrl.text.trim().isEmpty) {
      localErrors['dropoff_address'] = 'L\'adresse de livraison est requise.';
    }
    if (_deliveryType == 'programme' && _scheduledDate == null) {
      localErrors['scheduled_date'] = 'Choisissez une date et une heure.';
    }
    if (_distance == null) {
      _showSnack('Veuillez sélectionner les deux adresses sur la carte.', color: Colors.red);
      return;
    }

    if (localErrors.isNotEmpty) {
      setState(() => _errors = localErrors);
      _showSnack(localErrors.values.first, color: Colors.red);
      return;
    }

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderSummaryScreen(
          pickupName: _pickupNameCtrl.text.trim(),
          pickupAddress: _pickupAddressCtrl.text.trim(),
          pickupLat: _pickupLat!,
          pickupLng: _pickupLng!,
          dropoffName: _dropoffNameCtrl.text.trim(),
          dropoffAddress: _dropoffAddressCtrl.text.trim(),
          dropoffLat: _dropoffLat!,
          dropoffLng: _dropoffLng!,
          distance: _distance!,
          weight: _weightCtrl.text.trim(),
          declaredValue: _declaredValueCtrl.text.trim(),
          isFragile: _isFragile,
          deliveryType: _deliveryType,
          scheduledDate: _scheduledDate,
          instructions: _instructionsCtrl.text.trim(),
          packagePhoto: _packagePhoto,
        ),
      ),
    );

    if (result == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  void _showSnack(String msg, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
    ));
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
          'Nouvelle commande',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            const Text(
              'Nouvelle commande de livraison',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Remplissez les détails pour créer une demande de livraison.',
              style: TextStyle(fontSize: 13, color: AppColors.grey),
            ),
            const SizedBox(height: 20),

            _FormCard(
              title: 'Adresses',
              icon: Icons.location_on_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AddressField(
                    label: 'Lieu de récupération (Expéditeur)',
                    required: true,
                    nameController: _pickupNameCtrl,
                    nameHint: 'Nom du lieu / Contact',
                    addressController: _pickupAddressCtrl,
                    addressHint: 'Adresse de récupération…',
                    geolocated: _pickupLat != null && _pickupLng != null,
                    errorName: _errors['pickup_name'],
                    errorAddress: _errors['pickup_address'],
                    onPickOnMap: () => _pickOnMap(isPickup: true),
                    onNameChanged: () => _errors.remove('pickup_name'),
                    onAddressChanged: () => _errors.remove('pickup_address'),
                  ),
                  const Divider(height: 28),
                  _AddressField(
                    label: 'Lieu de livraison (Destinataire)',
                    required: true,
                    nameController: _dropoffNameCtrl,
                    nameHint: 'Nom du destinataire',
                    addressController: _dropoffAddressCtrl,
                    addressHint: 'Adresse de livraison…',
                    geolocated: _dropoffLat != null && _dropoffLng != null,
                    errorName: _errors['dropoff_name'],
                    errorAddress: _errors['dropoff_address'],
                    onPickOnMap: () => _pickOnMap(isPickup: false),
                    onNameChanged: () => _errors.remove('dropoff_name'),
                    onAddressChanged: () => _errors.remove('dropoff_address'),
                  ),
                  if (_distance != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.orange.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.orange.withOpacity(0.25)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.route_rounded,
                              color: AppColors.orange, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Distance estimée : ${_distance!.toStringAsFixed(2)} km',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            _FormCard(
              title: 'Détails du colis',
              icon: Icons.inventory_2_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _LabeledField(
                          label: 'Poids / Volume approx.',
                          child: TextField(
                            controller: _weightCtrl,
                            decoration: _deco(hint: 'Ex : 2.5 kg'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _LabeledField(
                          label: 'Valeur déclarée (FCFA)',
                          child: TextField(
                            controller: _declaredValueCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _deco(
                              hint: 'Optionnel',
                              error: _errors['declared_value'],
                            ),
                            onChanged: (_) =>
                                _errors.remove('declared_value'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isFragile
                          ? Colors.amber.shade50
                          : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isFragile
                            ? Colors.amber.shade300
                            : Colors.grey.shade200,
                      ),
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.orange,
                      value: _isFragile,
                      onChanged: (v) => setState(() => _isFragile = v),
                      title: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              size: 18,
                              color: _isFragile
                                  ? Colors.amber.shade700
                                  : AppColors.grey),
                          const SizedBox(width: 8),
                          const Text(
                            'Colis fragile',
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _LabeledField(
                    label: 'Photo du colis',
                    required: true,
                    child: _packagePhoto == null
                        ? InkWell(
                            onTap: _pickPhoto,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 110,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _errors['package_photo'] != null
                                      ? Colors.red
                                      : Colors.grey.shade300,
                                  style: BorderStyle.solid,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.camera_alt_outlined,
                                      size: 30, color: AppColors.grey),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Importer une photo du colis',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.grey),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(_packagePhoto!.path),
                                  height: 160,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: _removePhoto,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white, width: 2),
                                    ),
                                    child: const Icon(Icons.close,
                                        color: Colors.white, size: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (_errors['package_photo'] != null)
                    _ErrorText(message: _errors['package_photo']!),
                  const SizedBox(height: 6),
                  const Text(
                    'Formats acceptés : JPG, PNG. Taille maximale : 5 Mo.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.grey),
                  ),
                ],
              ),
            ),

            _FormCard(
              title: 'Créneau et instructions',
              icon: Icons.schedule_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Type de livraison',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.grey),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _RadioCard(
                          label: 'Immédiat',
                          icon: Icons.flash_on_rounded,
                          active: _deliveryType == 'immediat',
                          onTap: () =>
                              setState(() => _deliveryType = 'immediat'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _RadioCard(
                          label: 'Programmé',
                          icon: Icons.event_outlined,
                          active: _deliveryType == 'programme',
                          onTap: () =>
                              setState(() => _deliveryType = 'programme'),
                        ),
                      ),
                    ],
                  ),
                  if (_deliveryType == 'programme') ...[
                    const SizedBox(height: 14),
                    _LabeledField(
                      label: 'Date et heure souhaitées',
                      required: true,
                      child: InkWell(
                        onTap: _pickScheduledDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _errors['scheduled_date'] != null
                                  ? Colors.red
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month_outlined,
                                  size: 18, color: AppColors.orange),
                              const SizedBox(width: 10),
                              Text(
                                _scheduledDate != null
                                    ? DateFormat('dd MMM yyyy à HH:mm',
                                            'fr_FR')
                                        .format(_scheduledDate!)
                                    : 'Choisir une date et une heure',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: _scheduledDate != null
                                      ? AppColors.black
                                      : AppColors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_errors['scheduled_date'] != null)
                      _ErrorText(message: _errors['scheduled_date']!),
                  ],
                  const SizedBox(height: 14),
                  _LabeledField(
                    label: 'Instructions spécifiques',
                    child: TextField(
                      controller: _instructionsCtrl,
                      maxLines: 3,
                      decoration: _deco(
                        hint: 'Code d\'entrée, étage, contact client…',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      bottomNavigationBar: Container(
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
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _goToSummary,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text('Voir le récapitulatif',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }

  InputDecoration _deco({String? hint, String? error}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      errorText: error,
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// PAGE DE RÉCAPITULATIF AVEC PRIX DYNAMIQUE DEPUIS LE BACKEND
// ═══════════════════════════════════════════════════════

class OrderSummaryScreen extends StatefulWidget {
  final String pickupName;
  final String pickupAddress;
  final double pickupLat;
  final double pickupLng;
  final String dropoffName;
  final String dropoffAddress;
  final double dropoffLat;
  final double dropoffLng;
  final double distance;
  final String weight;
  final String declaredValue;
  final bool isFragile;
  final String deliveryType;
  final DateTime? scheduledDate;
  final String instructions;
  final XFile? packagePhoto;

  const OrderSummaryScreen({
    super.key,
    required this.pickupName,
    required this.pickupAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.dropoffName,
    required this.dropoffAddress,
    required this.dropoffLat,
    required this.dropoffLng,
    required this.distance,
    required this.weight,
    required this.declaredValue,
    required this.isFragile,
    required this.deliveryType,
    required this.scheduledDate,
    required this.instructions,
    required this.packagePhoto,
  });

  @override
  State<OrderSummaryScreen> createState() => _OrderSummaryScreenState();
}

class _OrderSummaryScreenState extends State<OrderSummaryScreen> {
  // Valeurs par défaut (fallback si l'API échoue)
  static const double DEFAULT_PRICE_PER_KM = 500;
  static const double MIN_FEE = 1500;
  static const double FRAGILE_SURCHARGE = 500;

  double? _pricePerKm;
  double? _minFee;
  double? _fragileSurcharge;
  bool _isLoadingPrice = true;
  String? _priceError;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchPricingConfig();
  }

  // ═══════════════════════════════════════════════════════
  // RÉCUPÉRATION DU PRIX PAR KM DEPUIS LE BACKEND
  // ═══════════════════════════════════════════════════════

  Future<void> _fetchPricingConfig() async {
    setState(() {
      _isLoadingPrice = true;
      _priceError = null;
    });

    try {
     
      final response = await ApiClient.get('/dashboard/pricing', withAuth: true);

      if (!mounted) return;

      setState(() {
     
        _pricePerKm = _parseDouble(response['price_per_km']) ?? DEFAULT_PRICE_PER_KM;
        _minFee = _parseDouble(response['min_fee']) ?? MIN_FEE;
        _fragileSurcharge = _parseDouble(response['fragile_surcharge']) ?? FRAGILE_SURCHARGE;
        _isLoadingPrice = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _priceError = e.displayMessage;
        _isLoadingPrice = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _priceError = 'Impossible de charger la tarification.';
        _isLoadingPrice = false;
      });
    }
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  double get _totalPrice {
    if (_pricePerKm == null) return 0;

    double basePrice = widget.distance * _pricePerKm!;
    double surcharge = widget.isFragile ? (_fragileSurcharge ?? FRAGILE_SURCHARGE) : 0;
    double total = basePrice + surcharge;

    final minFee = _minFee ?? MIN_FEE;
    if (total < minFee) {
      total = minFee.toDouble();
    }

    return total;
  }

  Future<void> _submitOrder() async {
    if (_pricePerKm == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tarification non disponible. Réessayez.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final fields = <String, String>{
        'pickup_name': widget.pickupName,
        'pickup_address': widget.pickupAddress,
        'pickup_lat': widget.pickupLat.toString(),
        'pickup_lng': widget.pickupLng.toString(),
        'dropoff_name': widget.dropoffName,
        'dropoff_address': widget.dropoffAddress,
        'dropoff_lat': widget.dropoffLat.toString(),
        'dropoff_lng': widget.dropoffLng.toString(),
        'distance': widget.distance.toStringAsFixed(2),
        'weight': widget.weight,
        'is_fragile': widget.isFragile ? '1' : '0',
        'declared_value': widget.declaredValue.isEmpty ? '0' : widget.declaredValue,
        'delivery_type': widget.deliveryType,
        'instructions': widget.instructions,
        'price_per_km': _pricePerKm!.toStringAsFixed(2),
        'total_price': _totalPrice.toStringAsFixed(2),
      };

      if (widget.deliveryType == 'programme' && widget.scheduledDate != null) {
        fields['scheduled_date'] =
            DateFormat("yyyy-MM-dd'T'HH:mm").format(widget.scheduledDate!);
      }

      final files = <String, XFile>{};
      if (widget.packagePhoto != null) files['package_photo'] = widget.packagePhoto!;

      final response = await ApiClient.postMultipart(
        '/orders',
        fields,
        files,
        withAuth: true,
      );

    final orderId = response['data']['order_id'];

    if (!mounted) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderSearchingScreen(
          orderId: orderId,
          pickupLat: widget.pickupLat,
          pickupLng: widget.pickupLng,
          pickupAddress: widget.pickupAddress,
          dropoffAddress: widget.dropoffAddress,
          distance: widget.distance,
          totalPrice: _totalPrice,
        ),
      ),
    );

 
      // ScaffoldMessenger.of(context).showSnackBar(
      //   const SnackBar(
      //     content: Text('Commande créée avec succès !'),
      //     backgroundColor: Colors.green,
      //     behavior: SnackBarBehavior.floating,
      //   ),
      // );

      // Future.delayed(const Duration(milliseconds: 800), () {
      //   if (mounted) Navigator.pop(context, true);
      // });
    } on ApiException catch (e) {
      // if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.displayMessage),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Une erreur est survenue.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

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
          'Récapitulatif',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: _isLoadingPrice
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.orange),
                  SizedBox(height: 16),
                  Text(
                    'Chargement de la tarification…',
                    style: TextStyle(fontSize: 14, color: AppColors.grey),
                  ),
                ],
              ),
            )
          : _priceError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 48),
                        const SizedBox(height: 16),
                        Text(
                          _priceError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: AppColors.grey),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _fetchPricingConfig,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Réessayer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                  children: [
                    const Text(
                      'Récapitulatif de votre commande',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 20),

                    _SummaryCard(
                      title: 'Trajet',
                      icon: Icons.route_rounded,
                      children: [
                        _SummaryRow(
                          icon: Icons.location_on_outlined,
                          label: 'Départ',
                          value: widget.pickupAddress,
                        ),
                        const SizedBox(height: 12),
                        _SummaryRow(
                          icon: Icons.flag_outlined,
                          label: 'Arrivée',
                          value: widget.dropoffAddress,
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.orange.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.route, color: AppColors.orange, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                'Distance : ${widget.distance.toStringAsFixed(2)} km',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    _SummaryCard(
                      title: 'Détails du colis',
                      icon: Icons.inventory_2_outlined,
                      children: [
                        if (widget.weight.isNotEmpty)
                          _SummaryRow(
                            icon: Icons.scale_outlined,
                            label: 'Poids',
                            value: widget.weight,
                          ),
                        if (widget.declaredValue.isNotEmpty)
                          _SummaryRow(
                            icon: Icons.monetization_on_outlined,
                            label: 'Valeur déclarée',
                            value: '${widget.declaredValue} FCFA',
                          ),
                        _SummaryRow(
                          icon: widget.isFragile ? Icons.warning_amber : Icons.check_circle_outline,
                          label: 'Fragile',
                          value: widget.isFragile ? 'Oui' : 'Non',
                        ),
                      ],
                    ),

                    _SummaryCard(
                      title: 'Type de livraison',
                      icon: Icons.schedule_outlined,
                      children: [
                        _SummaryRow(
                          icon: widget.deliveryType == 'immediat'
                              ? Icons.flash_on_rounded
                              : Icons.event_outlined,
                          label: 'Type',
                          value: widget.deliveryType == 'immediat' ? 'Immédiat' : 'Programmé',
                        ),
                        if (widget.deliveryType == 'programme' && widget.scheduledDate != null)
                          _SummaryRow(
                            icon: Icons.calendar_month_outlined,
                            label: 'Date',
                            value: DateFormat('dd MMM yyyy à HH:mm', 'fr_FR')
                                .format(widget.scheduledDate!),
                          ),
                        if (widget.instructions.isNotEmpty)
                          _SummaryRow(
                            icon: Icons.notes_outlined,
                            label: 'Instructions',
                            value: widget.instructions,
                          ),
                      ],
                    ),

                    _SummaryCard(
                      title: 'Tarification',
                      icon: Icons.payments_outlined,
                      children: [
                        _PriceRow(
                          label: 'Prix par km',
                          value: '${_pricePerKm!.toStringAsFixed(0)} FCFA',
                        ),
                        _PriceRow(
                          label: 'Distance',
                          value: '${widget.distance.toStringAsFixed(2)} km',
                        ),
                        _PriceRow(
                          label: 'Sous-total',
                          value: '${(widget.distance * _pricePerKm!).toStringAsFixed(0)} FCFA',
                        ),
                        if (widget.isFragile)
                          _PriceRow(
                            label: 'Supplément fragile',
                            value: '+${(_fragileSurcharge ?? FRAGILE_SURCHARGE).toStringAsFixed(0)} FCFA',
                          ),
                        const Divider(height: 20),
                        _PriceRow(
                          label: 'Total estimé',
                          value: '${_totalPrice.toStringAsFixed(0)} FCFA',
                          isTotal: true,
                        ),
                      ],
                    ),
                  ],
                ),

      bottomNavigationBar: _isLoadingPrice || _priceError != null
          ? null
          : Container(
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
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submitOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: AppColors.white,
                    disabledBackgroundColor: AppColors.orange.withOpacity(0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    elevation: 0,
                  ),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: AppColors.white),
                        )
                      : const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(_isLoading ? 'Traitement…' : 'Confirmer la commande',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// WIDGETS POUR LE RÉCAPITULATIF
// ═══════════════════════════════════════════════════════

class _SummaryCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SummaryCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
              Text(
                title,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryRow({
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
                  fontSize: 12,
                  color: AppColors.grey,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.black,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isTotal;

  const _PriceRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 15 : 13,
              fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
              color: isTotal ? AppColors.orange : AppColors.grey,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
              color: isTotal ? AppColors.orange : AppColors.black,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// WIDGETS RÉUTILISABLES
// ═══════════════════════════════════════════════════════

class _FormCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _FormCard({required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
              Text(
                title,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final bool required;
  final Widget child;

  const _LabeledField({
    required this.label,
    required this.child,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
            children: [
              if (required)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String message;
  const _ErrorText({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        message,
        style: const TextStyle(fontSize: 11.5, color: Colors.red),
      ),
    );
  }
}

class _RadioCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _RadioCard({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: active ? AppColors.orange.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? AppColors.orange : Colors.grey.shade300,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18, color: active ? AppColors.orange : AppColors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? AppColors.orange : AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressField extends StatelessWidget {
  final String label;
  final bool required;
  final TextEditingController nameController;
  final String nameHint;
  final TextEditingController addressController;
  final String addressHint;
  final bool geolocated;
  final String? errorName;
  final String? errorAddress;
  final VoidCallback onPickOnMap;
  final VoidCallback onNameChanged;
  final VoidCallback onAddressChanged;

  const _AddressField({
    required this.label,
    required this.nameController,
    required this.nameHint,
    required this.addressController,
    required this.addressHint,
    required this.onPickOnMap,
    required this.onNameChanged,
    required this.onAddressChanged,
    this.required = false,
    this.geolocated = false,
    this.errorName,
    this.errorAddress,
  });

  @override
  Widget build(BuildContext context) {
    final deco = InputDecoration(
      hintText: nameHint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      errorText: errorName,
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
      ),
    );

    final addressDeco = InputDecoration(
      hintText: addressHint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      errorText: errorAddress,
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      suffixIcon: IconButton(
        icon: const Icon(Icons.map_outlined, color: AppColors.orange),
        onPressed: onPickOnMap,
        tooltip: 'Choisir sur la carte',
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
            children: [
              if (required)
                const TextSpan(text: ' *', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: nameController,
          onChanged: (_) => onNameChanged(),
          decoration: deco,
        ),
        const SizedBox(height: 10),
        TextField(
          controller: addressController,
          onChanged: (_) => onAddressChanged(),
          decoration: addressDeco,
        ),
        if (geolocated)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: const [
                Icon(Icons.check_circle, color: Colors.green, size: 14),
                SizedBox(width: 5),
                Text(
                  'Adresse géolocalisée avec succès',
                  style: TextStyle(fontSize: 11.5, color: Colors.green),
                ),
              ],
            ),
          ),
      ],
    );
  }
}