import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:developer' as developer;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';

/// Exception enrichie avec toutes les infos de l'erreur backend
class ApiException implements Exception {
  final String message;
  final String? userFriendlyMessage; // Message pour l'utilisateur (français)
  final int? statusCode;
  final Map<String, List<String>>? validationErrors; // Erreurs Laravel style
  final String? endpoint;
  final dynamic rawResponse;

  ApiException(
    this.message, {
    this.userFriendlyMessage,
    this.statusCode,
    this.validationErrors,
    this.endpoint,
    this.rawResponse,
  });

  /// Récupère la première erreur de validation pour un champ spécifique
  String? getFieldError(String fieldName) {
    if (validationErrors == null) return null;
    final errors = validationErrors![fieldName];
    return errors?.isNotEmpty == true ? errors!.first : null;
  }

  /// Récupère toutes les erreurs de validation sous forme de Map<String, String>
  Map<String, String> getAllFieldErrors() {
    if (validationErrors == null) return {};
    return validationErrors!.map(
      (key, value) => MapEntry(key, value.isNotEmpty ? value.first : ''),
    );
  }

  /// Vérifie si c'est une erreur d'authentification
  bool get isUnauthorized => statusCode == 401;
  
  /// Vérifie si c'est une erreur de permission
  bool get isForbidden => statusCode == 403;
  
  /// Vérifie si c'est une erreur de ressource non trouvée
  bool get isNotFound => statusCode == 404;
  
  /// Vérifie si c'est une erreur serveur
  bool get isServerError => statusCode != null && statusCode! >= 500;
  
  /// Vérifie si c'est une erreur de validation
  bool get isValidationError => statusCode == 422 || validationErrors?.isNotEmpty == true;

  /// Message formaté pour affichage
  String get displayMessage {
    if (userFriendlyMessage != null) return userFriendlyMessage!;
    if (validationErrors?.isNotEmpty == true) {
      return validationErrors!.values.first.first;
    }
    return message;
  }

  @override
  String toString() {
    final buffer = StringBuffer('ApiException:\n');
    buffer.writeln('  Status: $statusCode');
    buffer.writeln('  Endpoint: $endpoint');
    buffer.writeln('  Message: $message');
    if (validationErrors?.isNotEmpty == true) {
      buffer.writeln('  Validation Errors:');
      validationErrors!.forEach((field, errors) {
        buffer.writeln('    - $field: ${errors.join(", ")}');
      });
    }
    return buffer.toString();
  }
}

class ApiClient {
  // 👉 CHANGE CETTE URL selon ton backend
  static const String baseUrl = 'https://unmanipulable-creedless-pedro.ngrok-free.dev/api';

 
  
  static const Duration _timeout = Duration(seconds: 30);
  
  /// Active les logs détaillés en mode debug
  static const bool _enableLogs = kDebugMode;

  static Future<Map<String, String>> _headers({bool withAuth = false}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'X-Requested-With': 'XMLHttpRequest',
    };
    if (withAuth) {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  /// Log une requête/réponse en console
  static void _log(String type, String endpoint, dynamic data, {bool isError = false}) {
    if (!_enableLogs) return;
    
    final prefix = isError ? '❌' : '✅';
    developer.log(
      '$prefix [$type] $endpoint\n${jsonEncode(data)}',
      name: 'ApiClient',
      level: isError ? 1000 : 800,
    );
  }


// ═══════════════════════════════════════════════════════════
// PUT JSON
// ═══════════════════════════════════════════════════════════
static Future<Map<String, dynamic>> put(
  String endpoint,
  Map<String, dynamic> body, {
  bool withAuth = false,
}) async {
  final url = Uri.parse('$baseUrl$endpoint');

  _log('PUT', endpoint, body);

  try {
    final response = await http
        .put(
          url,
          headers: {
            ...(await _headers(withAuth: withAuth)),
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(
          _timeout,
          onTimeout: () {
            throw ApiException(
              'La requête a pris trop de temps',
              userFriendlyMessage:
                  'Délai d\'attente dépassé. Vérifiez votre connexion.',
              endpoint: endpoint,
            );
          },
        );

    _logResponse(endpoint, response);

    return _handleResponse(
      response,
      endpoint: endpoint,
    );
  } on ApiException {
    rethrow;
  } on SocketException catch (e) {
    throw ApiException(
      'Pas de connexion internet',
      userFriendlyMessage:
          'Vérifiez votre connexion internet et réessayez.',
      endpoint: endpoint,
      rawResponse: e.toString(),
    );
  } on http.ClientException catch (e) {
    throw ApiException(
      'Erreur de connexion au serveur',
      userFriendlyMessage:
          'Impossible de contacter le serveur.',
      endpoint: endpoint,
      rawResponse: e.toString(),
    );
  } on FormatException catch (e) {
    throw ApiException(
      'Format de réponse invalide',
      userFriendlyMessage:
          'Le serveur a renvoyé une réponse invalide.',
      endpoint: endpoint,
      rawResponse: e.toString(),
    );
  } catch (e) {
    throw ApiException(
      'Erreur inattendue: ${e.toString()}',
      userFriendlyMessage:
          'Une erreur inattendue s\'est produite.',
      endpoint: endpoint,
      rawResponse: e.toString(),
    );
  }
}



static Future<({Uint8List bytes, String contentType})> downloadFile(
  String endpoint, {
  bool withAuth = true,
}) async {
  final url = Uri.parse('$baseUrl$endpoint');
  _log('DOWNLOAD', endpoint, {});

  try {
    final response = await http
        .get(url, headers: await _headers(withAuth: withAuth))
        .timeout(_timeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final contentType = response.headers['content-type'] ?? 'application/octet-stream';
      return (bytes: response.bodyBytes, contentType: contentType);
    }

    throw ApiException(
      'Téléchargement échoué (${response.statusCode})',
      statusCode: response.statusCode,
      endpoint: endpoint,
    );
  } on ApiException {
    rethrow;
  } on SocketException {
    throw ApiException(
      'Pas de connexion internet',
      userFriendlyMessage: 'Vérifiez votre connexion internet.',
      endpoint: endpoint,
    );
  } catch (e) {
    throw ApiException(
      'Erreur lors du téléchargement: ${e.toString()}',
      endpoint: endpoint,
    );
  }
}
  // ═══════════════════════════════════════════════════════════
  // POST JSON
  // ═══════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body, {
    bool withAuth = false,
  }) async {
    final url = Uri.parse('$baseUrl$endpoint');
    
    _log('POST', endpoint, body);

    try {
      final response = await http
          .post(
            url,
            headers: {
              ...(await _headers(withAuth: withAuth)),
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout, onTimeout: () {
            throw ApiException(
              'La requête a pris trop de temps',
              userFriendlyMessage: 'Délai d\'attente dépassé. Vérifiez votre connexion.',
              endpoint: endpoint,
            );
          });

      _logResponse(endpoint, response);
      return _handleResponse(response, endpoint: endpoint);

    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException(
        'Pas de connexion internet',
        userFriendlyMessage: 'Vérifiez votre connexion internet et réessayez.',
        endpoint: endpoint,
        rawResponse: e.toString(),
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        'Erreur de connexion au serveur',
        userFriendlyMessage: 'Impossible de contacter le serveur.',
        endpoint: endpoint,
        rawResponse: e.toString(),
      );
    } on FormatException catch (e) {
      throw ApiException(
        'Format de réponse invalide',
        userFriendlyMessage: 'Le serveur a renvoyé une réponse invalide.',
        endpoint: endpoint,
        rawResponse: e.toString(),
      );
    } catch (e) {
      throw ApiException(
        'Erreur inattendue: ${e.toString()}',
        userFriendlyMessage: 'Une erreur inattendue s\'est produite.',
        endpoint: endpoint,
        rawResponse: e.toString(),
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  // GET
  // ═══════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool withAuth = true,
  }) async {
    var url = Uri.parse('$baseUrl$endpoint');
    if (queryParams != null && queryParams.isNotEmpty) {
      url = url.replace(queryParameters: queryParams);
    }

    _log('GET', endpoint, queryParams ?? {});

    try {
      final response = await http
          .get(url, headers: await _headers(withAuth: withAuth))
          .timeout(_timeout);

      _logResponse(endpoint, response);
      return _handleResponse(response, endpoint: endpoint);

    } on ApiException {
      rethrow;
    } on SocketException {
      throw ApiException(
        'Pas de connexion internet',
        userFriendlyMessage: 'Vérifiez votre connexion internet.',
        endpoint: endpoint,
      );
    } catch (e) {
      throw ApiException(
        'Erreur: ${e.toString()}',
        endpoint: endpoint,
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  // POST MULTIPART (upload de fichiers)
  // ═══════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>> postMultipart(
    String endpoint,
    Map<String, String> fields,
    Map<String, XFile> files, {
    bool withAuth = true,
  }) async {
    final url = Uri.parse('$baseUrl$endpoint');
    final request = http.MultipartRequest('POST', url);

    // Headers
    final headers = await _headers(withAuth: withAuth);
    request.headers.addAll(headers);

    // Champs normaux
    request.fields.addAll(fields);

    // Fichiers
    for (final entry in files.entries) {
      final fileBytes = await entry.value.readAsBytes();
      request.files.add(http.MultipartFile.fromBytes(
        entry.key,
        fileBytes,
        filename: entry.value.name,
      ));
    }

    _log('POST_MULTIPART', endpoint, {
      'fields': fields,
      'files': files.keys.toList(),
    });

    try {
      final streamed = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamed);

      _logResponse(endpoint, response);
      return _handleResponse(response, endpoint: endpoint);

    } on ApiException {
      rethrow;
    } on SocketException {
      throw ApiException(
        'Pas de connexion internet',
        userFriendlyMessage: 'Vérifiez votre connexion internet.',
        endpoint: endpoint,
      );
    } catch (e) {
      throw ApiException(
        'Erreur upload: ${e.toString()}',
        userFriendlyMessage: 'Échec de l\'envoi des fichiers.',
        endpoint: endpoint,
      );
    }
  }

  // ═══════════════════════════════════════════════════════════
  // GESTION DES RÉPONSES
  // ═══════════════════════════════════════════════════════════
  static void _logResponse(String endpoint, http.Response response) {
    if (!_enableLogs) return;
    
    final isError = response.statusCode >= 400;
    final icon = isError ? '❌' : '✅';
    
    developer.log(
      '$icon [$endpoint] ${response.statusCode}\n${response.body}',
      name: 'ApiClient',
      level: isError ? 1000 : 800,
    );
  }

  static Map<String, dynamic> _handleResponse(
    http.Response response, {
    required String endpoint,
  }) {
    final body = response.body.isEmpty ? '{}' : response.body;

    Map<String, dynamic> json;
    try {
      json = jsonDecode(body);
    } catch (e) {
      throw ApiException(
        'Réponse invalide du serveur',
        userFriendlyMessage: 'Le serveur a renvoyé une réponse illisible.',
        statusCode: response.statusCode,
        endpoint: endpoint,
        rawResponse: body,
      );
    }

    // ✅ Succès
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json;
    }

    // ❌ Gestion détaillée des erreurs par status code
    final message = json['message'] ?? _getDefaultMessage(response.statusCode);
    final userFriendlyMessage = _getUserFriendlyMessage(
      response.statusCode,
      message,
    );

    // Extraction des erreurs de validation (format Laravel)
    Map<String, List<String>>? validationErrors;
    if (json['errors'] is Map) {
      validationErrors = (json['errors'] as Map<String, dynamic>).map(
        (key, value) {
          final errors = value is List ? value.cast<String>() : [value.toString()];
          return MapEntry(key, errors);
        },
      );
    }

    throw ApiException(
      message,
      userFriendlyMessage: userFriendlyMessage,
      statusCode: response.statusCode,
      validationErrors: validationErrors,
      endpoint: endpoint,
      rawResponse: json,
    );
  }

  /// Message par défaut selon le status code
  static String _getDefaultMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Requête invalide';
      case 401:
        return 'Non authentifié';
      case 403:
        return 'Accès refusé';
      case 404:
        return 'Ressource non trouvée';
      case 405:
        return 'Méthode non autorisée';
      case 408:
        return 'Délai d\'attente dépassé';
      case 413:
        return 'Fichier trop volumineux';
      case 422:
        return 'Données invalides';
      case 429:
        return 'Trop de requêtes. Réessayez plus tard.';
      case 500:
        return 'Erreur interne du serveur';
      case 502:
        return 'Passerelle invalide';
      case 503:
        return 'Service indisponible';
      case 504:
        return 'Passerelle timeout';
      default:
        return 'Erreur ${statusCode}';
    }
  }

  /// Traduit les messages Laravel courants en français
static String _translateLaravelMessage(String message) {
  // Messages Laravel en anglais → français
  final translations = <String, String>{
    // Messages généraux
    'The given data was invalid.': 'Certaines informations sont incorrectes.',
    
    // Champs requis
    'The email field is required.': 'L\'email est requis.',
    'The company name field is required.': 'Le nom de l\'entreprise est requis.',
    'The phone field is required.': 'Le téléphone est requis.',
    'The country field is required.': 'Le pays est requis.',
    'The city field is required.': 'La ville est requise.',
    'The address field is required.': 'L\'adresse est requise.',
    'The password field is required.': 'Le mot de passe est requis.',
    'The password confirmation field is required.': 'La confirmation du mot de passe est requise.',
    'The id front field is required.': 'La pièce d\'identité (recto) est requise.',
    'The id back field is required.': 'La pièce d\'identité (verso) est requise.',
    'The selfie field is required.': 'La photo selfie est requise.',
    
    // Email
    'The email must be a valid email address.': 'L\'email doit être une adresse email valide.',
    'The email has already been taken.': 'Cet email est déjà utilisé.',
    'The email may not be greater than 255 characters.': 'L\'email ne peut pas dépasser 255 caractères.',
    
    // Mot de passe
    'The password must be at least 6 characters.': 'Le mot de passe doit contenir au moins 6 caractères.',
    'The password confirmation does not match.': 'La confirmation du mot de passe ne correspond pas.',
    
    // Téléphone
    'The phone may not be greater than 20 characters.': 'Le téléphone ne peut pas dépasser 20 caractères.',
    
    // Textes
    'The company name may not be greater than 255 characters.': 'Le nom de l\'entreprise ne peut pas dépasser 255 caractères.',
    'The city may not be greater than 255 characters.': 'La ville ne peut pas dépasser 255 caractères.',
    'The address may not be greater than 255 characters.': 'L\'adresse ne peut pas dépasser 255 caractères.',
    
    // Pays
    'The country must be 2 characters.': 'Le code pays doit contenir 2 caractères.',
    'The selected country is invalid.': 'Le pays sélectionné est invalide.',
    
    // Images / Fichiers
    'The id front must be an image.': 'La pièce (recto) doit être une image.',
    'The id back must be an image.': 'La pièce (verso) doit être une image.',
    'The selfie must be an image.': 'Le selfie doit être une image.',
    'The id front must be a file of type: jpeg, png, jpg.': 'La pièce (recto) doit être au format JPEG, JPG ou PNG.',
    'The id back must be a file of type: jpeg, png, jpg.': 'La pièce (verso) doit être au format JPEG, JPG ou PNG.',
    'The selfie must be a file of type: jpeg, png, jpg.': 'Le selfie doit être au format JPEG, JPG ou PNG.',
    'The id front may not be greater than 5120 kilobytes.': 'La pièce (recto) ne peut pas dépasser 5 Mo.',
    'The id back may not be greater than 5120 kilobytes.': 'La pièce (verso) ne peut pas dépasser 5 Mo.',
    'The selfie may not be greater than 5120 kilobytes.': 'Le selfie ne peut pas dépasser 5 Mo.',
  };

  // Chercher une correspondance exacte
  if (translations.containsKey(message)) {
    return translations[message]!;
  }

  // Pattern matching pour les messages avec valeurs dynamiques
  if (message.contains('must be at least')) {
    final match = RegExp(r'The (.+) must be at least (\d+)').firstMatch(message);
    if (match != null) {
      final field = _translateFieldName(match.group(1)!);
      return 'Le $field doit contenir au moins ${match.group(2)} caractères.';
    }
  }

  if (message.contains('has already been taken')) {
    final match = RegExp(r'The (.+) has already been taken').firstMatch(message);
    if (match != null) {
      final field = _translateFieldName(match.group(1)!);
      return 'Ce $field est déjà utilisé.';
    }
  }

  if (message.contains('may not be greater than')) {
    final match = RegExp(r'The (.+) may not be greater than (\d+)').firstMatch(message);
    if (match != null) {
      final field = _translateFieldName(match.group(1)!);
      return 'Le $field ne peut pas dépasser ${match.group(2)} caractères.';
    }
  }

  // Si pas de traduction trouvée, retourner le message original
  return message;
}

/// Traduit les noms de champs Laravel en français
static String _translateFieldName(String field) {
  final fieldTranslations = <String, String>{
    'email': 'email',
    'company name': 'nom de l\'entreprise',
    'company_name': 'nom de l\'entreprise',
    'phone': 'téléphone',
    'country': 'pays',
    'city': 'ville',
    'address': 'adresse',
    'password': 'mot de passe',
    'password confirmation': 'confirmation du mot de passe',
    'password_confirmation': 'confirmation du mot de passe',
    'id front': 'pièce d\'identité (recto)',
    'id_front': 'pièce d\'identité (recto)',
    'id back': 'pièce d\'identité (verso)',
    'id_back': 'pièce d\'identité (verso)',
    'selfie': 'selfie',
  };

  return fieldTranslations[field.toLowerCase()] ?? field;
}
/// Message en français pour l'utilisateur
static String _getUserFriendlyMessage(int statusCode, String serverMessage, {Map<String, List<String>>? validationErrors}) {
  switch (statusCode) {
    case 400:
      return 'La requête est invalide. Vérifiez les données envoyées.';
    case 401:
      return 'Votre session a expiré. Veuillez vous reconnecter.';
    case 403:
      return 'Vous n\'avez pas la permission d\'effectuer cette action.';
    case 404:
      return 'La ressource demandée est introuvable.';
    case 408:
      return 'La requête a pris trop de temps. Réessayez.';
    case 413:
      return 'Le fichier est trop volumineux.';
    case 422:
      // 🎯 SI on a des erreurs de validation, on utilise la première
      if (validationErrors != null && validationErrors.isNotEmpty) {
        final firstError = validationErrors.values.first.first;
        return _translateLaravelMessage(firstError);
      }
      // Sinon, on traduit le message serveur
      return _translateLaravelMessage(serverMessage);
    case 429:
      return 'Trop de tentatives. Patientez quelques instants.';
    case 500:
    case 502:
    case 503:
    case 504:
      return 'Le serveur rencontre un problème. Réessayez dans quelques instants.';
    default:
      return serverMessage;
  }
}
  // ═══════════════════════════════════════════════════════════
  // GESTION DU TOKEN
  // ═══════════════════════════════════════════════════════════
  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
    _log('TOKEN', 'Saved', {'token': '${token.substring(0, 10)}...'});
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    _log('TOKEN', 'Cleared', {});
  }

  static Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }
}