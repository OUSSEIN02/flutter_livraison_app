import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Résultat retourné au formulaire
class MapPickerResult {
  final double lat;
  final double lng;
  final String address;

  const MapPickerResult({
    required this.lat,
    required this.lng,
    required this.address,
  });
}

class MapPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;

  const MapPickerScreen({super.key, this.initialLat, this.initialLng});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late LatLng _center;
  String _currentAddress = 'Déplacez la carte pour choisir le lieu…';
  bool _loadingAddress = false;
  Timer? _debounce;

  // Suggestions d'adresses
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _suggestions = [];
  Timer? _searchDebounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _center = LatLng(widget.initialLat ?? 0.4162, widget.initialLng ?? 9.4673);
    _reverseGeocode();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════
  // NOMINATIM (OpenStreetMap) — gratuit, sans clé API
  // ═══════════════════════════════════════════════════════

  /// Adresse depuis coordonnées (reverse geocoding)
  Future<void> _reverseGeocode() async {
    setState(() => _loadingAddress = true);
    try {
      final res = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2'
          '&lat=${_center.latitude}&lon=${_center.longitude}',
        ),
        headers: {'User-Agent': 'MonAppLivraison/1.0'},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          _currentAddress =
              data['display_name'] ?? 'Adresse introuvable';
          _loadingAddress = false;
        });
      } else {
        setState(() => _loadingAddress = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentAddress =
            'Lat ${_center.latitude.toStringAsFixed(5)}, Lng ${_center.longitude.toStringAsFixed(5)}';
        _loadingAddress = false;
      });
    }
  }

  /// Autocomplétion d'adresses
  Future<void> _searchPlaces(String query) async {
    if (query.trim().length < 3) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() => _searching = true);
    try {
      final res = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/search?format=jsonv2&limit=5'
          '&q=${Uri.encodeComponent(query)}',
        ),
        headers: {'User-Agent': 'MonAppLivraison/1.0'},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        setState(() {
          _suggestions = data.cast<Map<String, dynamic>>();
          _searching = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 600), () {
      _searchPlaces(value);
    });
  }

  void _selectSuggestion(Map<String, dynamic> place) {
    final lat = double.tryParse(place['lat'].toString());
    final lng = double.tryParse(place['lon'].toString());
    if (lat == null || lng == null) return;

    setState(() {
      _center = LatLng(lat, lng);
      _suggestions = [];
      _searchController.clear();
    });
    _reverseGeocode();
  }

  void _onCameraIdle() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _reverseGeocode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Choisir un lieu',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: [
          // ===== Carte =====
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _center, zoom: 14),
            onCameraIdle: _onCameraIdle,
            onCameraMove: (pos) => _center = pos.target,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
          ),

          // ===== Pin fixe au centre =====
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.location_on, color: Colors.red, size: 42),
                SizedBox(height: 40), // compense la pointe du pin
              ],
            ),
          ),

          // ===== Barre de recherche =====
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Rechercher une adresse…',
                        hintStyle: const TextStyle(fontSize: 14),
                        prefixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                ),
                              )
                            : const Icon(Icons.search, size: 20),
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                    if (_suggestions.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _suggestions.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final place = _suggestions[i];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined,
                                  size: 18, color: Colors.grey),
                              title: Text(
                                place['display_name'] ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                              onTap: () => _selectSuggestion(place),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // ===== Carte du bas : adresse + confirmer =====
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.place, color: Colors.red, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _currentAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_loadingAddress)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF7A00),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () {
                          Navigator.pop(
                            context,
                            MapPickerResult(
                              lat: _center.latitude,
                              lng: _center.longitude,
                              address: _currentAddress,
                            ),
                          );
                        },
                        child: const Text(
                          'Confirmer ce lieu',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}