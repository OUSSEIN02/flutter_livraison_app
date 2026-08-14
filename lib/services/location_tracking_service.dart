import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:delivo/services/api_client.dart';

/// Service singleton pour le tracking de position du livreur
/// Envoie la position au backend toutes les 30 secondes (polling)
class LocationTrackingService {
  static LocationTrackingService? _instance;
  
  Timer? _pollingTimer;
  StreamSubscription<Position>? _positionStream;
  bool _isTracking = false;
  String _status = 'offline'; // available, busy, offline
  
  // Dernière position connue
  Position? _lastPosition;
  DateTime? _lastSentAt;
  
  // Callbacks pour l'UI
  Function(String status)? onStatusChanged;
  Function(Position position)? onLocationUpdate;
  Function(String error)? onError;
  Function(DateTime sentAt)? onSentToServer;

  LocationTrackingService._();

  static LocationTrackingService get instance {
    _instance ??= LocationTrackingService._();
    return _instance!;
  }

  bool get isTracking => _isTracking;
  String get status => _status;
  Position? get lastPosition => _lastPosition;
  DateTime? get lastSentAt => _lastSentAt;

  /// Démarre le tracking GPS + polling backend
  Future<bool> startTracking() async {
    if (_isTracking) return true;

    try {
      // 1. Vérifie le service GPS
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        onError?.call('Activez le GPS pour recevoir des courses');
        return false;
      }

      // 2. Vérifie/demande les permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        onError?.call('Permission GPS refusée. Activez-la dans les paramètres.');
        return false;
      }

      _isTracking = true;
      _status = 'available';
      onStatusChanged?.call(_status);

      // 3. Stream GPS : écoute les changements de position
      const locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 30, // Mise à jour tous les 30 mètres
      );

      _positionStream = Geolocator.getPositionStream(
        locationSettings: locationSettings,
      ).listen(
        _handlePositionUpdate,
        onError: (e) => onError?.call('Erreur GPS : $e'),
      );

      // 4. Polling : envoi forcé toutes les 30 secondes
      _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _sendCurrentPosition();
      });

      // 5. Envoi initial immédiat
      await _sendCurrentPosition();

      return true;
    } catch (e) {
      onError?.call('Erreur démarrage tracking : $e');
      _isTracking = false;
      return false;
    }
  }

  /// Arrête complètement le tracking
  void stopTracking() {
    _isTracking = false;
    _status = 'offline';
    
    _positionStream?.cancel();
    _positionStream = null;
    
    _pollingTimer?.cancel();
    _pollingTimer = null;
    
    onStatusChanged?.call(_status);
    
    // Envoi final pour signaler l'arrêt
    _sendCurrentPosition();
  }

  /// Change le statut du livreur (available/busy)
  Future<void> setStatus(String newStatus) async {
    if (!['available', 'busy', 'offline'].contains(newStatus)) return;
    
    _status = newStatus;
    onStatusChanged?.call(_status);
    
    // Envoi immédiat du nouveau statut
    await _sendCurrentPosition();
  }

  /// Gère une nouvelle position du stream GPS
  Future<void> _handlePositionUpdate(Position position) async {
    _lastPosition = position;
    onLocationUpdate?.call(position);
    
    // Envoi au backend (polling hybride : stream + timer)
    await _sendCurrentPosition(position);
  }

  /// Envoie la position actuelle au backend
  Future<void> _sendCurrentPosition([Position? position]) async {
    try {
      // Récupère la position actuelle si non fournie
      position ??= await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      _lastPosition = position;

      final payload = {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'speed': (position.speed * 3.6).toStringAsFixed(2), // m/s → km/h
        'heading': position.heading.toStringAsFixed(2),
        'accuracy': position.accuracy.toStringAsFixed(2),
        'status': _status,
      };

      await ApiClient.post(
        '/livreur/location',
        payload,
        withAuth: true,
      );

      _lastSentAt = DateTime.now();
      onSentToServer?.call(_lastSentAt!);
      
    } catch (e) {
      // Silencieux : on ne bloque pas l'app si le réseau est mauvais
      print('❌ Erreur envoi position : $e');
    }
  }

  /// Appelé quand l'app passe en arrière-plan (réduit fréquence)
  void onAppPaused() {
    if (!_isTracking) return;
    
    _pollingTimer?.cancel();
    // Toutes les 2 minutes en arrière-plan
    _pollingTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      _sendCurrentPosition();
    });
  }

  /// Appelé quand l'app revient au premier plan
  void onAppResumed() {
    if (!_isTracking) return;
    
    _pollingTimer?.cancel();
    // Retour à 30 secondes
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _sendCurrentPosition();
    });
    
    // Envoi immédiat au retour
    _sendCurrentPosition();
  }
}