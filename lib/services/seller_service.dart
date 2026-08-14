// lib/services/seller_service.dart
import 'package:image_picker/image_picker.dart';
import 'api_client.dart';

class SellerService {
  static Future<void> sendOtp(String email) async {
    await ApiClient.post('/sellers/send-otp', {'email': email});
  }

  static Future<void> verifyOtp(String email, String otp) async {
    await ApiClient.post('/sellers/verify-otp', {
      'email': email,
      'otp': otp,
    });
  }

  /// ⚠️ Les noms de champs DOIVENT correspondre aux règles Laravel
  static Future<Map<String, dynamic>> register({
    required String email,
    required String companyName,
    required String phone,
    required String country,
    required String city,
    required String address,
    required String password,
    required String passwordConfirmation, // ← Laravel attend "password_confirmation"
    required XFile idFront,
    required XFile idBack,
    required XFile selfie,
  }) async {
    final fields = {
      'email': email,
      'company_name': companyName,           // ← snake_case Laravel
      'phone': phone,
      'country': country,
      'city': city,
      'address': address,
      'password': password,
      'password_confirmation': passwordConfirmation, // ← nom exact attendu
    };

    final files = {
      'id_front': idFront,   // ← nom exact attendu
      'id_back': idBack,     // ← nom exact attendu
      'selfie': selfie,
    };

    final response = await ApiClient.postMultipart(
      '/sellers/register',
      fields,
      files,
    );

    if (response['access_token'] != null) {
      await ApiClient.saveToken(response['access_token']);
    }
    if (response['data']?['user'] != null) {
      // Optionnel : stocker l'utilisateur
    }

    return response;
  }
}