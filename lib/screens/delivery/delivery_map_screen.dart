import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../../services/api_client.dart';
import '../../theme/app_colors.dart';

// ═══════════════════════════════════════════════════════════════
// ⚙️  CONFIGURATION
// ═══════════════════════════════════════════════════════════════

const String kGoogleMapsApiKey = 'AIzaSyBrxBdAxOnIaNbco7_vFp6qVgC_1Rzr3c';

// ═══════════════════════════════════════════════════════════════
// 📦 MODÈLES
// ═══════════════════════════════════════════════════════════════

class NavStep {
  final String instruction;
  final String maneuver;
  final double distanceMeters;
  final LatLng start;
  final LatLng end;

  const NavStep({
    required this.instruction,
    required this.maneuver,
    required this.distanceMeters,
    required this.start,
    required this.end,
  });

  factory NavStep.fromJson(Map<String, dynamic> json) {
    return NavStep(
      instruction: (json['html_instructions'] as String? ?? 'Continuez tout droit')
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .replaceAll('&nbsp;', ' '),
      maneuver: (json['maneuver'] as String?) ?? 'straight',
      distanceMeters: (json['distance']?['value'] as num? ?? 0).toDouble(),
      start: LatLng(
        (json['start_location']['lat'] as num).toDouble(),
        (json['start_location']['lng'] as num).toDouble(),
      ),
      end: LatLng(
        (json['end_location']['lat'] as num).toDouble(),
        (json['end_location']['lng'] as num).toDouble(),
      ),
    );
  }
}

class RouteInfo {
  final List<LatLng> polylinePoints;
  final List<NavStep> steps;
  final LatLng destination;
  final double totalDistanceM;
  final int totalDurationS;

  const RouteInfo({
    required this.polylinePoints,
    required this.steps,
    required this.destination,
    required this.totalDistanceM,
    required this.totalDurationS,
  });
}

// ═══════════════════════════════════════════════════════════════
// 🛣️  SERVICE DIRECTIONS
// ═══════════════════════════════════════════════════════════════

class DirectionsService {
  static Future<RouteInfo?> getRoute(LatLng origin, LatLng destination) async {
    final google = await _getGoogleRoute(origin, destination);
    if (google != null) return google;
    debugPrint('⚠️ Google indisponible → bascule sur OSRM (gratuit)');
    return await _getOsrmRoute(origin, destination);
  }

  static Future<RouteInfo?> _getGoogleRoute(LatLng origin, LatLng destination) async {
    try {
      final url = 'https://maps.googleapis.com/maps/api/directions/json'
          '?origin=${origin.latitude},${origin.longitude}'
          '&destination=${destination.latitude},${destination.longitude}'
          '&mode=driving&language=fr&key=$kGoogleMapsApiKey';

      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['status'] != 'OK') {
        debugPrint('❌ Google: ${data['status']}');
        return null;
      }

      final route = (data['routes'] as List)[0] as Map<String, dynamic>;
      final leg = (route['legs'] as List)[0] as Map<String, dynamic>;

      debugPrint('✅ Itinéraire Google OK');
      return RouteInfo(
        polylinePoints: _decodePolyline(route['overview_polyline']['points'] as String),
        steps: (leg['steps'] as List)
            .map((s) => NavStep.fromJson(s as Map<String, dynamic>))
            .toList(),
        destination: destination,
        totalDistanceM: (leg['distance']['value'] as num).toDouble(),
        totalDurationS: (leg['duration']['value'] as num).toInt(),
      );
    } catch (e) {
      debugPrint('❌ Google exception: $e');
      return null;
    }
  }

  static Future<RouteInfo?> _getOsrmRoute(LatLng origin, LatLng destination) async {
    try {
      final url = 'https://router.project-osrm.org/route/v1/driving/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}'
          '?overview=full&geometries=polyline&steps=true';

      debugPrint('🗺️ OSRM: $url');
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') return null;

      final routes = data['routes'] as List;
      if (routes.isEmpty) return null;

      final route = routes[0] as Map<String, dynamic>;
      final stepsJson =
          ((route['legs'] as List)[0]['steps'] as List).cast<Map<String, dynamic>>();

      final steps = <NavStep>[];
      for (int i = 0; i < stepsJson.length; i++) {
        final s = stepsJson[i];
        final maneuver = s['maneuver'] as Map<String, dynamic>;
        final loc = maneuver['location'] as List;
        final start = LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble());

        LatLng end;
        if (i + 1 < stepsJson.length) {
          final nextLoc =
              (stepsJson[i + 1]['maneuver'] as Map<String, dynamic>)['location'] as List;
          end = LatLng((nextLoc[1] as num).toDouble(), (nextLoc[0] as num).toDouble());
        } else {
          end = destination;
        }

        steps.add(NavStep(
          instruction: _osrmInstruction(s),
          maneuver: _osrmManeuverKey(maneuver),
          distanceMeters: (s['distance'] as num).toDouble(),
          start: start,
          end: end,
        ));
      }

      debugPrint('✅ Itinéraire OSRM OK: ${steps.length} étapes');
      return RouteInfo(
        polylinePoints: _decodePolyline(route['geometry'] as String),
        steps: steps,
        destination: destination,
        totalDistanceM: (route['distance'] as num).toDouble(),
        totalDurationS: (route['duration'] as num).round(),
      );
    } catch (e) {
      debugPrint('❌ OSRM exception: $e');
      return null;
    }
  }

  static String _osrmInstruction(Map<String, dynamic> step) {
    final maneuver = step['maneuver'] as Map<String, dynamic>;
    final type = (maneuver['type'] as String?) ?? '';
    final modifier = (maneuver['modifier'] as String?) ?? '';
    final name = (step['name'] as String?) ?? '';
    final road = name.isNotEmpty ? ' sur $name' : '';

    switch (type) {
      case 'depart':
        return 'Départ$road';
      case 'arrive':
        return 'Vous êtes arrivé à destination';
      case 'roundabout':
      case 'rotary':
        return 'Au rond-point, prenez la ${maneuver['exit'] ?? 1}ère sortie$road';
      case 'exit roundabout':
      case 'exit rotary':
        return 'Sortez du rond-point$road';
      case 'fork':
        if (modifier.contains('left')) return 'Serrez à gauche à l\'embranchement$road';
        if (modifier.contains('right')) return 'Serrez à droite à l\'embranchement$road';
        return 'Continuez à l\'embranchement$road';
      case 'merge':
        return 'Insérez-vous sur la route$road';
      case 'on ramp':
        return 'Prenez la bretelle$road';
      case 'off ramp':
        return 'Prenez la sortie$road';
      case 'turn':
      case 'end of road':
      case 'continue':
        if (modifier.contains('uturn')) return 'Faites demi-tour$road';
        if (modifier.contains('sharp left')) return 'Tournez fortement à gauche$road';
        if (modifier.contains('sharp right')) return 'Tournez fortement à droite$road';
        if (modifier.contains('slight left')) return 'Tournez légèrement à gauche$road';
        if (modifier.contains('slight right')) return 'Tournez légèrement à droite$road';
        if (modifier.contains('left')) return 'Tournez à gauche$road';
        if (modifier.contains('right')) return 'Tournez à droite$road';
        return 'Continuez tout droit$road';
      default:
        return 'Continuez tout droit$road';
    }
  }

  static String _osrmManeuverKey(Map<String, dynamic> maneuver) {
    final type = (maneuver['type'] as String?) ?? '';
    final modifier = (maneuver['modifier'] as String?) ?? '';
    if (type == 'roundabout' || type == 'rotary') return 'roundabout';
    if (modifier.contains('uturn')) return 'uturn';
    if (modifier.contains('left')) return 'left';
    if (modifier.contains('right')) return 'right';
    return 'straight';
  }

  static List<LatLng> _decodePolyline(String encoded) {
    final points = <LatLng>[];
    int index = 0, lat = 0, lng = 0;

    while (index < encoded.length) {
      int shift = 0, result = 0, b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return points;
  }
}

// ═══════════════════════════════════════════════════════════════
// 🗺️  ÉCRAN DE LIVRAISON
// ═══════════════════════════════════════════════════════════════

enum _Phase { start, toPickup, toDropoff, completed }

class DeliveryMapScreen extends StatefulWidget {
  final int orderId;
  final String pickupAddress;
  final String dropoffAddress;
  final double? pickupLat;
  final double? pickupLng;
  final double? dropoffLat;
  final double? dropoffLng;
  final String customer;
  final int amount;

  const DeliveryMapScreen({
    super.key,
    required this.orderId,
    required this.pickupAddress,
    required this.dropoffAddress,
    this.pickupLat,
    this.pickupLng,
    this.dropoffLat,
    this.dropoffLng,
    required this.customer,
    required this.amount,
  });

  @override
  State<DeliveryMapScreen> createState() => _DeliveryMapScreenState();
}

class _DeliveryMapScreenState extends State<DeliveryMapScreen> {
  GoogleMapController? _mapController;

  _Phase _phase = _Phase.start;
  Position? _myPosition;
  StreamSubscription<Position>? _posSub;

  RouteInfo? _route;
  int _stepIndex = 0;
  double _remainingM = 0;
  int _remainingS = 0;
  bool _arrived = false;
  bool _follow = true;
  bool _muted = false;
  bool _loadingRoute = false;
  bool _confirming = false;

  DateTime? _lastCameraUpdate;

  // ═══════════════════════════════════════════════════════════
  // ⭐ NOUVEAU : Variables pour l'envoi temps réel au backend
  // ═══════════════════════════════════════════════════════════
  DateTime? _lastBackendUpdate;
  Position? _lastSentPosition;
  Timer? _periodicTimer;       // Timer pour forcer l'envoi toutes les X sec
  bool _isSendingLocation = false;

  // Configuration du throttling backend
  static const Duration _backendInterval = Duration(seconds: 3);   // Min 3s entre 2 envois
  static const double _backendDistanceThreshold = 20.0;            // OU 20m parcourus

  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};
  BitmapDescriptor? _driverIcon;

  final FlutterTts _tts = FlutterTts();

  static const double _arrivalThreshold = 40;

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadDriverIcon();
  }

  Future<void> _loadDriverIcon() async {
    try {
      _driverIcon = await BitmapDescriptor.asset(
        const ImageConfiguration(size: Size(48, 48)),
        'assets/delivery_bike.png',
      );
    } catch (e) {
      debugPrint('⚠️  Icône personnalisée non trouvée, utilisation du défaut');
      _driverIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
    }
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('fr-FR');
    await _tts.setSpeechRate(0.5);
  }

  void _speak(String text) async {
    if (_muted) return;
    await _tts.speak(text);
  }

  Future<void> _initLocation() async {
    bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      _snack('Activez la localisation pour naviguer', color: Colors.red);
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _snack('Permission GPS refusée', color: Colors.red);
      return;
    }

    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    if (!mounted) return;
    setState(() => _myPosition = pos);

    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(pos.latitude, pos.longitude),
            zoom: 17.5,
            bearing: pos.heading.isFinite ? pos.heading : 0.0,
            tilt: 40,
          ),
        ),
      );
    }

    LocationSettings locationSettings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
        forceLocationManager: false,
        intervalDuration: const Duration(milliseconds: 500),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationText: "Suivi de la position activé",
          notificationTitle: "Navigation en cours",
          enableWakeLock: true,
        ),
      );
    } else {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    }

    _posSub = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(_onPositionUpdate);

    _updateDriverMarker();
  }

  void _updateDriverMarker() {
    if (_myPosition == null || _driverIcon == null) return;

    final driverMarker = Marker(
      markerId: const MarkerId('driver'),
      position: LatLng(_myPosition!.latitude, _myPosition!.longitude),
      icon: _driverIcon!,
      rotation: _myPosition!.heading.isFinite ? _myPosition!.heading : 0,
      anchor: const Offset(0.5, 0.5),
      infoWindow: const InfoWindow(title: 'Vous'),
    );

    setState(() {
      _markers.removeWhere((m) => m.markerId.value == 'driver');
      _markers.add(driverMarker);
    });
  }

  LatLng? get _destination {
    if (_phase == _Phase.toPickup) {
      return widget.pickupLat != null
          ? LatLng(widget.pickupLat!, widget.pickupLng!)
          : null;
    } else if (_phase == _Phase.toDropoff) {
      return widget.dropoffLat != null
          ? LatLng(widget.dropoffLat!, widget.dropoffLng!)
          : null;
    }
    return null;
  }

  Future<void> _loadRoute() async {
    final dest = _destination;
    if (dest == null || _myPosition == null) {
      _snack('Coordonnées manquantes', color: Colors.red);
      return;
    }

    setState(() => _loadingRoute = true);

    final origin = LatLng(_myPosition!.latitude, _myPosition!.longitude);
    final route = await DirectionsService.getRoute(origin, dest);

    if (!mounted) return;

    if (route != null) {
      setState(() {
        _route = route;
        _stepIndex = 0;
        _arrived = false;
        _remainingM = route.totalDistanceM;
        _remainingS = route.totalDurationS;
        _loadingRoute = false;
        _buildMapOverlays();
      });

      if (_mapController != null) {
        _fitCameraToRoute();
      }

      if (route.steps.isNotEmpty) {
        _speak('Itinéraire calculé. ${route.steps.first.instruction}');
      }
    } else {
      setState(() => _loadingRoute = false);
      _snack('Impossible de calculer l\'itinéraire. Vérifiez votre connexion.', color: Colors.red);
    }
  }

  void _buildMapOverlays() {
    final markers = <Marker>{};

    if (_myPosition != null && _driverIcon != null) {
      markers.add(Marker(
        markerId: const MarkerId('driver'),
        position: LatLng(_myPosition!.latitude, _myPosition!.longitude),
        icon: _driverIcon!,
        rotation: _myPosition!.heading.isFinite ? _myPosition!.heading : 0,
        anchor: const Offset(0.5, 0.5),
        infoWindow: const InfoWindow(title: 'Vous'),
      ));
    }

    if (_phase != _Phase.start && widget.pickupLat != null) {
      markers.add(Marker(
        markerId: const MarkerId('pickup'),
        position: LatLng(widget.pickupLat!, widget.pickupLng!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(title: 'Récupération', snippet: widget.pickupAddress),
      ));
    }

    if (widget.dropoffLat != null) {
      markers.add(Marker(
        markerId: const MarkerId('dropoff'),
        position: LatLng(widget.dropoffLat!, widget.dropoffLng!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: 'Livraison', snippet: widget.dropoffAddress),
      ));
    }

    _markers = markers;

    if (_route != null && _route!.polylinePoints.isNotEmpty) {
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          color: _phase == _Phase.toPickup ? AppColors.orange : AppColors.green,
          width: 6,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
          points: _route!.polylinePoints,
        ),
      };
    } else {
      _polylines = {};
    }
  }

  void _fitCameraToRoute() {
    final points = _route?.polylinePoints ?? [];
    if (points.isEmpty || _mapController == null) return;

    try {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(
              points.map((p) => p.latitude).reduce((a, b) => a < b ? a : b),
              points.map((p) => p.longitude).reduce((a, b) => a < b ? a : b),
            ),
            northeast: LatLng(
              points.map((p) => p.latitude).reduce((a, b) => a > b ? a : b),
              points.map((p) => p.longitude).reduce((a, b) => a > b ? a : b),
            ),
          ),
          80,
        ),
      );
    } catch (e) {
      debugPrint('Erreur fit camera: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // 📡 ENVOI DE LA POSITION AU BACKEND (throttling intelligent)
  // ═══════════════════════════════════════════════════════════

  /// Vérifie si la position doit être envoyée au backend
  /// Envoie si :
  /// 1) Dernière position jamais envoyée
  /// 2) Plus de [_backendInterval] écoulée (ex: 3s)
  /// 3) OU plus de [_backendDistanceThreshold] parcourus (ex: 20m)
  bool _shouldSendToBackend(Position pos) {
    // Premier envoi
    if (_lastSentPosition == null) return true;

    final now = DateTime.now();
    // Condition temps
    if (_lastBackendUpdate == null ||
        now.difference(_lastBackendUpdate!) >= _backendInterval) {
      return true;
    }

    // Condition distance (pour les virages rapides même si < 3s)
    final distanceMoved = Geolocator.distanceBetween(
      _lastSentPosition!.latitude,
      _lastSentPosition!.longitude,
      pos.latitude,
      pos.longitude,
    );

    return distanceMoved >= _backendDistanceThreshold;
  }

  /// Envoie la position au backend sans bloquer l'UI
  Future<void> _sendLocationToBackend(Position pos) async {
    if (_isSendingLocation) return; // Évite les envois simultanés
    if (_phase == _Phase.start || _phase == _Phase.completed) return;

    _isSendingLocation = true;

    try {
      final body = {
        'orderId': widget.orderId,
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'heading': pos.heading.isFinite ? pos.heading : 0.0,
        'speed': pos.speed.isFinite ? pos.speed : 0.0,        // m/s
        'accuracy': pos.accuracy,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'phase': _phase.name,                                 // toPickup / toDropoff
      };

      // Appel à l'API (timeout court pour ne pas bloquer)
      final response = await ApiClient.post(
        '/deliveries/${widget.orderId}/location',
        body,
        withAuth: true,
      ).timeout(const Duration(seconds: 5));

      _lastSentPosition = pos;
      _lastBackendUpdate = DateTime.now();
      debugPrint('📡 Position envoyée: ${pos.latitude}, ${pos.longitude}');
    } catch (e) {
  
      debugPrint(' Échec envoi position: $e (sera retenté au prochain GPS update)');
    } finally {
      _isSendingLocation = false;
    }
  }



  void _onPositionUpdate(Position pos) {
    if (!mounted) return;

    setState(() {
      _myPosition = pos;

      if (_driverIcon != null) {
        final driverMarker = Marker(
          markerId: const MarkerId('driver'),
          position: LatLng(pos.latitude, pos.longitude),
          icon: _driverIcon!,
          rotation: pos.heading.isFinite ? pos.heading : 0,
          anchor: const Offset(0.5, 0.5),
          infoWindow: const InfoWindow(title: 'Vous'),
        );
        _markers.removeWhere((m) => m.markerId.value == 'driver');
        _markers.add(driverMarker);
      }
    });

    // ⭐ Envoi au backend (throttling intelligent)
    if (_shouldSendToBackend(pos)) {
      _sendLocationToBackend(pos);
    }

    final route = _route;
    if (route == null || _phase == _Phase.start || _phase == _Phase.completed) return;
    if (route.steps.isEmpty) return;

    final myPos = LatLng(pos.latitude, pos.longitude);

    final distToDest = Geolocator.distanceBetween(
      pos.latitude, pos.longitude,
      route.destination.latitude, route.destination.longitude,
    );

    if (distToDest <= _arrivalThreshold) {
      if (!_arrived) {
        setState(() {
          _arrived = true;
          _remainingM = 0;
          _remainingS = 0;
        });
        _speak('Vous êtes arrivé à destination');
      }
      return;
    }

    if (_stepIndex < route.steps.length - 1) {
      final stepEnd = route.steps[_stepIndex].end;
      final distToStepEnd = Geolocator.distanceBetween(
        pos.latitude, pos.longitude,
        stepEnd.latitude, stepEnd.longitude,
      );

      if (distToStepEnd <= _arrivalThreshold) {
        setState(() => _stepIndex++);
        _speak(route.steps[_stepIndex].instruction);
      }
    }

    double remaining = Geolocator.distanceBetween(
      pos.latitude, pos.longitude,
      route.steps[_stepIndex].end.latitude, route.steps[_stepIndex].end.longitude,
    );
    for (int i = _stepIndex + 1; i < route.steps.length; i++) {
      remaining += route.steps[i].distanceMeters;
    }

    final ratio = route.totalDistanceM > 0 ? remaining / route.totalDistanceM : 0.0;

    setState(() {
      _remainingM = remaining;
      _remainingS = (route.totalDurationS * ratio).round();
    });

    if (_follow && _mapController != null) {
      final now = DateTime.now();
      if (_lastCameraUpdate == null ||
          now.difference(_lastCameraUpdate!).inMilliseconds > 300) {
        _lastCameraUpdate = now;

        final bearing =
            (pos.heading.isFinite && pos.heading != 0) ? pos.heading : 0.0;

        _mapController!.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(
              target: myPos,
              zoom: 17.5,
              bearing: bearing,
              tilt: 40,
            ),
          ),
        );
      }
    }
  }

  // ═══════════════════════════════════════════════════════════
  // CONFIRMATIONS
  // ═══════════════════════════════════════════════════════════

  Future<void> _startCourse() async {
    setState(() => _confirming = true);

    try {
      if (!mounted) return;

      setState(() {
        _phase = _Phase.toPickup;
        _confirming = false;
      });

      _snack('🚀 Course démarrée ! Direction le point de récupération', color: AppColors.orange);

      // ⭐ Envoi immédiat de la position dès que la course démarre
      if (_myPosition != null) {
        _sendLocationToBackend(_myPosition!);
      }

      await _loadRoute();
    } catch (e) {
      if (mounted) {
        setState(() => _confirming = false);
        _snack('Erreur lors du démarrage', color: Colors.red);
      }
    }
  }

  Future<void> _confirmPickup() async {
    setState(() => _confirming = true);
    try {
      await ApiClient.post(
        '/orders/${widget.orderId}/pickup-confirmed',
        {},
        withAuth: true,
      );
      if (!mounted) return;

      setState(() {
        _phase = _Phase.toDropoff;
        _confirming = false;
        _arrived = false;
        _stepIndex = 0;
      });

      _snack('✅ Colis récupéré ! Direction le client', color: AppColors.green);
      await _loadRoute();
    } catch (e) {
      if (mounted) {
        setState(() => _confirming = false);
        _snack('Erreur lors de la confirmation', color: Colors.red);
      }
    }
  }

  Future<void> _confirmDelivery() async {
    setState(() => _confirming = true);
    try {
      await ApiClient.post(
        '/orders/${widget.orderId}/delivered',
        {},
        withAuth: true,
      );
      if (!mounted) return;

      setState(() {
        _phase = _Phase.completed;
        _confirming = false;
      });

      // ⭐ Stopper le timer et envoyer une dernière position
      _periodicTimer?.cancel();
      _periodicTimer = null;

      _showCompletionDialog();
    } catch (e) {
      if (mounted) {
        setState(() => _confirming = false);
        _snack('Erreur lors de la confirmation', color: Colors.red);
      }
    }
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.celebration_rounded, color: AppColors.green, size: 28),
            SizedBox(width: 12),
            Text('Livraison terminée !'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Félicitations, la course a été livrée avec succès.'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.payments, color: AppColors.orange),
                  const SizedBox(width: 8),
                  Text(
                    '+${widget.amount} FCFA',
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context, {'completed': true});
            },
            child: const Text("Retour à l'accueil"),
          ),
        ],
      ),
    );
  }

  void _snack(String msg, {Color color = AppColors.black}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _periodicTimer?.cancel();  // ⭐ Nettoyer le timer
    _tts.stop();
    _mapController?.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: (c) {
              _mapController = c;
              _initLocation();
              if (_route != null) _fitCameraToRoute();
            },
            initialCameraPosition: CameraPosition(
              target: LatLng(
                _myPosition?.latitude ?? widget.pickupLat ?? 6.8276,
                _myPosition?.longitude ?? widget.pickupLng ?? 1.2158,
              ),
              zoom: 14,
            ),
            markers: _markers,
            polylines: _polylines,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
            trafficEnabled: false,
            buildingsEnabled: true,
            onCameraMoveStarted: () {
              if (_follow) setState(() => _follow = false);
            },
          ),

          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(Icons.arrow_back_ios_new, size: 18),
              ),
            ),
          ),

          if (_phase != _Phase.start && _phase != _Phase.completed)
            Positioned(
              top: MediaQuery.of(context).padding.top + 66,
              left: 16,
              right: 16,
              child: _buildNavBanner(),
            ),

          if (_phase != _Phase.start)
            Positioned(
              right: 16,
              bottom: 320,
              child: Column(
                children: [
                  _FloatingBtn(
                    icon: _follow ? Icons.navigation_rounded : Icons.navigation_outlined,
                    active: _follow,
                    onTap: () {
                      setState(() => _follow = !_follow);
                      if (_follow && _myPosition != null) {
                        _mapController?.animateCamera(
                          CameraUpdate.newLatLngZoom(
                            LatLng(_myPosition!.latitude, _myPosition!.longitude),
                            17.5,
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _FloatingBtn(
                    icon: _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    active: !_muted,
                    onTap: () {
                      setState(() => _muted = !_muted);
                      if (_muted) _tts.stop();
                    },
                  ),
                  const SizedBox(height: 10),
                  _FloatingBtn(
                    icon: Icons.my_location_rounded,
                    active: false,
                    onTap: () {
                      if (_myPosition != null) {
                        _mapController?.animateCamera(
                          CameraUpdate.newCameraPosition(
                            CameraPosition(
                              target: LatLng(_myPosition!.latitude, _myPosition!.longitude),
                              zoom: 17.5,
                              bearing: _myPosition!.heading.isFinite
                                  ? _myPosition!.heading
                                  : 0.0,
                              tilt: 40,
                            ),
                          ),
                        );
                        setState(() => _follow = true);
                      }
                    },
                  ),
                ],
              ),
            ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildBottomPanel(),
          ),
        ],
      ),
    );
  }

  Widget _buildNavBanner() {
    if (_loadingRoute) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.orange),
            ),
            SizedBox(width: 12),
            Text('Calcul de l\'itinéraire…', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }

    final color = _phase == _Phase.toPickup ? AppColors.orange : AppColors.green;

    if (_arrived) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.flag_rounded, color: Colors.white, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vous êtes arrivé !',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _phase == _Phase.toPickup ? widget.pickupAddress : widget.dropoffAddress,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final route = _route;
    if (route == null || route.steps.isEmpty) return const SizedBox.shrink();

    final isLastStep = _stepIndex >= route.steps.length - 1;
    final step = route.steps[_stepIndex];

    final double distToManeuver = _myPosition == null
        ? step.distanceMeters
        : Geolocator.distanceBetween(
            _myPosition!.latitude,
            _myPosition!.longitude,
            step.end.latitude,
            step.end.longitude,
          );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _maneuverIcon(step.maneuver, isLastStep),
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _fmtDist(distToManeuver),
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isLastStep ? 'Arrivée : ${widget.customer}' : step.instruction,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomPanel() {
    if (_phase == _Phase.start) {
      return _buildStartPanel();
    } else if (_phase == _Phase.completed) {
      return const SizedBox.shrink();
    } else {
      return _buildNavigationPanel();
    }
  }

  Widget _buildStartPanel() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black, blurRadius: 20, offset: Offset(0, -4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Icon(Icons.play_circle_filled_rounded, size: 64, color: AppColors.orange),
            const SizedBox(height: 16),
            const Text(
              'Prêt à démarrer ?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Appuyez sur le bouton pour commencer la course',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _confirming ? null : _startCourse,
                icon: _confirming
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 24),
                label: Text(
                  _confirming ? 'Démarrage...' : 'Commencer la course',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationPanel() {
    final isPickup = _phase == _Phase.toPickup;
    final color = isPickup ? AppColors.orange : AppColors.green;
    final progress = (_route != null && _route!.totalDistanceM > 0)
        ? (1 - (_remainingM / _route!.totalDistanceM)).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black, blurRadius: 20, offset: Offset(0, -4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _StepDot(number: '1', label: 'Départ', state: 2, color: AppColors.orange),
                Expanded(
                  child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 8), color: AppColors.green),
                ),
                _StepDot(
                  number: '2',
                  label: 'Récupération',
                  state: isPickup ? 1 : 2,
                  color: AppColors.orange,
                ),
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: isPickup ? Colors.grey.shade300 : AppColors.green,
                  ),
                ),
                _StepDot(
                  number: '3',
                  label: 'Livraison',
                  state: isPickup ? 0 : 1,
                  color: AppColors.green,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.route_rounded, color: color, size: 20),
                const SizedBox(width: 6),
                Text(
                  _fmtDist(_remainingM),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
                ),
                const SizedBox(width: 16),
                Icon(Icons.schedule_rounded, color: AppColors.textSecondary, size: 18),
                const SizedBox(width: 6),
                Text(
                  _fmtTime(_remainingS),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    isPickup ? '→ Récupération' : '→ ${widget.customer}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _confirming
                    ? null
                    : (isPickup ? _confirmPickup : _confirmDelivery),
                icon: _confirming
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Icon(
                        isPickup ? Icons.inventory_2_rounded : Icons.check_circle_rounded,
                        size: 20,
                      ),
                label: Text(
                  isPickup ? 'J\'ai récupéré le colis' : 'Livraison effectuée',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _arrived ? color : color.withOpacity(0.85),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: _arrived ? 8 : 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _maneuverIcon(String maneuver, bool isLast) {
    if (isLast) return Icons.flag_rounded;
    if (maneuver.contains('left')) return Icons.turn_left_rounded;
    if (maneuver.contains('right')) return Icons.turn_right_rounded;
    if (maneuver.contains('uturn')) return Icons.u_turn_left_rounded;
    if (maneuver.contains('roundabout')) return Icons.roundabout_right_rounded;
    if (maneuver.contains('fork') || maneuver.contains('ramp') || maneuver.contains('merge')) {
      return Icons.alt_route_rounded;
    }
    return Icons.arrow_upward_rounded;
  }

  String _fmtDist(double m) => m < 1000
      ? '${m.round()} m'
      : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  String _fmtTime(int s) {
    final min = (s / 60).ceil();
    if (min < 60) return '$min min';
    return '${min ~/ 60} h ${min % 60}';
  }
}

class _FloatingBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _FloatingBtn({required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: active ? AppColors.orange : Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: active ? Colors.white : AppColors.black, size: 24),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  final String number;
  final String label;
  final int state;
  final Color color;

  const _StepDot({
    required this.number,
    required this.label,
    required this.state,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: state == 2 ? AppColors.green : state == 1 ? color : Colors.grey.shade300,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: state == 2
                ? const Icon(Icons.check, color: Colors.white, size: 16)
                : Text(
                    number,
                    style: TextStyle(
                      color: state > 0 ? Colors.white : Colors.grey.shade700,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: state == 1 ? FontWeight.w800 : FontWeight.w500,
            color: state > 0 ? AppColors.black : Colors.grey,
          ),
        ),
      ],
    );
  }
}