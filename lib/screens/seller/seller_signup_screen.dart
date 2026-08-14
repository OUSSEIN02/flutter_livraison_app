import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dotted_border/dotted_border.dart';
import '../../theme/app_colors.dart';
import '../../models/country.dart';
import '../../services/seller_service.dart';
import '../../services/api_client.dart';

class SellerSignupScreen extends StatefulWidget {
  const SellerSignupScreen({super.key});

  @override
  State<SellerSignupScreen> createState() => _SellerSignupScreenState();
}

class _SellerSignupScreenState extends State<SellerSignupScreen> {
  // ====================== ÉTAT ======================
  int _currentStep = 1;
  bool _isLoading = false;
  bool _showPassword = false;

  // Form Data
  String _email = '';
  bool _acceptTerms = false;
  bool _acceptPrivacy = false;

  String _otpCode = '';

  String _companyName = '';
  String _phone = '';
  String _countryCode = 'GA';
  String _city = '';
  String _address = '';

  String _password = '';
  String _passwordConfirmation = ''; // ← nouveau nom
  XFile? _idFront;
  XFile? _idBack;
  XFile? _selfie;

  // ⚠️ Les clés DOIVENT correspondre aux noms Laravel pour mapper les erreurs
  Map<String, String> _errors = {};

  // Controllers & Focus
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
  final _emailController = TextEditingController();
  final _companyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  // ====================== CONSTANTES ======================
  static const int _maxStringLength = 255;
  static const int _maxPhoneLength = 20;
  static const int _minPasswordLength = 6;
  static const int _maxFileSizeKB = 5120; // 5 MB
  static const List<String> _allowedImageTypes = ['jpeg', 'jpg', 'png'];

  Country get _selectedCountry =>
      countries.firstWhere((c) => c.code == _countryCode, orElse: () => countries.first);

  @override
  void dispose() {
    for (final c in _otpControllers) c.dispose();
    for (final f in _otpFocusNodes) f.dispose();
    _emailController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ====================== VALIDATIONS (alignées Laravel) ======================
  bool _validateStep1() {
    final errors = <String, String>{};
    if (_email.trim().isEmpty) {
      errors['email'] = "L'email est requis";
    } else if (_email.length > _maxStringLength) {
      errors['email'] = "L'email ne doit pas dépasser $_maxStringLength caractères";
    } else if (!RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$').hasMatch(_email)) {
      errors['email'] = "Format d'email invalide";
    }
    if (!_acceptTerms) errors['terms'] = 'Vous devez accepter les conditions';
    if (!_acceptPrivacy) errors['privacy'] = 'Vous devez accepter la politique';
    setState(() => _errors = errors);
    return errors.isEmpty;
  }

  bool _validateStep2() {
    final errors = <String, String>{};
    if (_otpCode.length < 6) errors['otp'] = 'Code OTP requis (6 chiffres)';
    setState(() => _errors = errors);
    return errors.isEmpty;
  }

  bool _validateStep3() {
    final errors = <String, String>{};
    if (_companyName.trim().isEmpty) {
      errors['company_name'] = "Le nom de l'entreprise est requis";
    } else if (_companyName.length > _maxStringLength) {
      errors['company_name'] = "Le nom ne doit pas dépasser $_maxStringLength caractères";
    }
    if (_phone.trim().isEmpty) {
      errors['phone'] = 'Le téléphone est requis';
    } else if (_phone.length > _maxPhoneLength) {
      errors['phone'] = 'Le téléphone ne doit pas dépasser $_maxPhoneLength caractères';
    }
    if (_city.isEmpty) {
      errors['city'] = 'La ville est requise';
    } else if (_city.length > _maxStringLength) {
      errors['city'] = "La ville ne doit pas dépasser $_maxStringLength caractères";
    }
    if (_address.trim().isEmpty) {
      errors['address'] = "L'adresse est requise";
    } else if (_address.length > _maxStringLength) {
      errors['address'] = "L'adresse ne doit pas dépasser $_maxStringLength caractères";
    }
    // country est toujours valide (dropdown avec valeur par défaut 'GA')
    setState(() => _errors = errors);
    return errors.isEmpty;
  }

  bool _validateStep4() {
    final errors = <String, String>{};
    
    // Password
    if (_password.isEmpty) {
      errors['password'] = 'Le mot de passe est requis';
    } else if (_password.length < _minPasswordLength) {
      errors['password'] = '$_minPasswordLength caractères minimum';
    }
    
    // Password confirmation (nom Laravel exact)
    if (_passwordConfirmation != _password) {
      errors['password_confirmation'] = 'Les mots de passe ne correspondent pas';
    }
    
    // Images
    errors.addAll(_validateImage('id_front', _idFront, "Pièce recto"));
    errors.addAll(_validateImage('id_back', _idBack, "Pièce verso"));
    errors.addAll(_validateImage('selfie', _selfie, "Photo selfie"));
    
    setState(() => _errors = errors);
    return errors.isEmpty;
  }

  /// Valide une image selon les règles Laravel (image|mimes:jpeg,png,jpg|max:5120)
  Map<String, String> _validateImage(String fieldName, XFile? file, String label) {
    final errors = <String, String>{};
    if (file == null) {
      errors[fieldName] = '$label requis(e)';
      return errors;
    }
    
    // Vérifier l'extension
    final extension = file.name.split('.').last.toLowerCase();
    if (!_allowedImageTypes.contains(extension)) {
      errors[fieldName] = 'Format invalide (JPEG, JPG ou PNG requis)';
      return errors;
    }
    
    // Vérifier la taille (5 MB max)
    try {
      final sizeBytes = File(file.path).lengthSync();
      final sizeKB = sizeBytes / 1024;
      if (sizeKB > _maxFileSizeKB) {
        errors[fieldName] = 'Image trop volumineuse (max 5 MB)';
      }
    } catch (e) {
      // Si on ne peut pas lire la taille, on continue
    }
    
    return errors;
  }

  // ====================== ACTIONS API ======================
  Future<void> _sendOtp() async {
    if (!_validateStep1()) return;

    setState(() => _isLoading = true);
    try {
      await SellerService.sendOtp(_email);
      if (mounted) {
        _showToast('✓ Code OTP envoyé à $_email', isError: false);
        setState(() => _currentStep = 2);
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _otpFocusNodes[0].requestFocus();
        });
      }
    } on ApiException catch (e) {
      _handleApiError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (!_validateStep2()) return;

    setState(() => _isLoading = true);
    try {
      await SellerService.verifyOtp(_email, _otpCode);
      if (mounted) {
        _showToast('✓ Email vérifié avec succès !', isError: false);
        setState(() => _currentStep = 3);
      }
    } on ApiException catch (e) {
      _handleApiError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitForm() async {
    if (!_validateStep4()) {
      _showToast('Veuillez corriger les erreurs', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      await SellerService.register(
        email: _email,
        companyName: _companyName,
        phone: _phone,
        country: _countryCode,
        city: _city,
        address: _address,
        password: _password,
        passwordConfirmation: _passwordConfirmation,
        idFront: _idFront!,
        idBack: _idBack!,
        selfie: _selfie!,
      );

      if (mounted) {
        _showToast('✓ Inscription réussie !', isError: false);
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/seller/dashboard',
            (route) => false,
          );
        }
      }
    } on ApiException catch (e) {
      if (mounted) _handleApiError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// 🎯 Gestion centralisée des erreurs avec mapping Laravel → Flutter
  void _handleApiError(ApiException e) {
    // Toast message principal
    _showToast(e.displayMessage, isError: true);

    // Récupérer les erreurs de validation
    final fieldErrors = e.getAllFieldErrors();
    if (fieldErrors.isNotEmpty) {
      setState(() => _errors = fieldErrors);

      debugPrint('═══════════════════════════════════');
      debugPrint('❌ ERREURS BACKEND:');
      fieldErrors.forEach((field, error) {
        debugPrint('  $field: $error');
      });
      debugPrint('═══════════════════════════════════');
    }

    if (e.isUnauthorized) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
    } else if (e.isServerError) {
      _showToast('Le serveur est temporairement indisponible', isError: true);
    }
  }

  void _prevStep() {
    if (_currentStep > 1) {
      setState(() {
        _currentStep--;
        _errors = {};
      });
    }
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: isError ? const Color(0xFFE53935) : const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _pickImage(String fieldName) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (picked != null) {
      // Pré-validation du type
      final extension = picked.name.split('.').last.toLowerCase();
      if (!_allowedImageTypes.contains(extension)) {
        _showToast('Format invalide. Utilisez JPEG, JPG ou PNG', isError: true);
        return;
      }
      
      // Pré-validation de la taille
      try {
        final sizeBytes = File(picked.path).lengthSync();
        if (sizeBytes > _maxFileSizeKB * 1024) {
          _showToast('Image trop volumineuse (max 5 MB)', isError: true);
          return;
        }
      } catch (_) {}

      setState(() {
        switch (fieldName) {
          case 'id_front':
            _idFront = picked;
            break;
          case 'id_back':
            _idBack = picked;
            break;
          case 'selfie':
            _selfie = picked;
            break;
        }
        _errors.remove(fieldName);
      });
    }
  }

  void _onOtpChanged(String value, int index) {
    setState(() => _otpCode = _otpControllers.map((c) => c.text).join());
    if (value.length == 1 && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    }
  }

  void _resendOtp() {
    _sendOtp();
  }

  // ====================== BUILD ======================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: _buildStepper(),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.08, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: _buildCurrentStep(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===== HEADER =====
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                _currentStep == 1 ? Icons.close : Icons.arrow_back_ios_new,
                size: 18,
                color: Colors.black87,
              ),
            ),
            onPressed: _currentStep == 1
                ? () => Navigator.of(context).pop()
                : _prevStep,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Inscription Vendeur',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Étape $_currentStep sur 4',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===== STEPPER =====
  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: List.generate(4, (index) {
          final stepNum = index + 1;
          final bool isCompleted = _currentStep > stepNum;
          final bool isCurrent = _currentStep == stepNum;

          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: (isCompleted || isCurrent)
                              ? const LinearGradient(
                                  colors: [Color(0xFFFF7A00), Color(0xFFFF9A3E)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: (isCompleted || isCurrent) ? null : Colors.grey.shade100,
                          shape: BoxShape.circle,
                          boxShadow: (isCompleted || isCurrent)
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFFFF7A00).withOpacity(0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: isCompleted
                            ? const Icon(Icons.check, color: Colors.white, size: 20)
                            : Center(
                                child: Text(
                                  '$stepNum',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrent ? Colors.white : Colors.grey.shade500,
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _getStepLabel(stepNum),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                          color: isCurrent || isCompleted ? Colors.black87 : Colors.grey.shade500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                if (index < 3)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: _currentStep > stepNum
                            ? const Color(0xFFFF7A00)
                            : Colors.grey.shade200,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  String _getStepLabel(int step) {
    switch (step) {
      case 1: return 'Email';
      case 2: return 'OTP';
      case 3: return 'Profil';
      case 4: return 'Finalisation';
      default: return '';
    }
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 1: return _buildStep1();
      case 2: return _buildStep2();
      case 3: return _buildStep3();
      case 4: return _buildStep4();
      default: return const SizedBox();
    }
  }

  // ============================================================
  // ÉTAPE 1 — EMAIL
  // ============================================================
  Widget _buildStep1() {
    return _StepContainer(
      icon: Icons.mail_outline_rounded,
      iconColor: const Color(0xFFFF7A00),
      title: 'Vérification de votre email',
      subtitle: "Nous allons vous envoyer un code de validation à 6 chiffres.",
      children: [
        _ModernInput(
          icon: Icons.email_outlined,
          controller: _emailController,
          hintText: 'exemple@entreprise.com',
          keyboardType: TextInputType.emailAddress,
          maxLength: _maxStringLength,
          errorText: _errors['email'],
          onChanged: (v) {
            setState(() {
              _email = v;
              _errors.remove('email');
            });
          },
        ),
        const SizedBox(height: 24),
        _ModernCheckbox(
          value: _acceptTerms,
          hasError: _errors.containsKey('terms'),
          onChanged: (v) => setState(() {
            _acceptTerms = v ?? false;
            _errors.remove('terms');
          }),
          child: RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              children: const [
                TextSpan(text: "J'accepte les "),
                TextSpan(
                  text: "conditions de service",
                  style: TextStyle(
                    color: Color(0xFFFF7A00),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _ModernCheckbox(
          value: _acceptPrivacy,
          hasError: _errors.containsKey('privacy'),
          onChanged: (v) => setState(() {
            _acceptPrivacy = v ?? false;
            _errors.remove('privacy');
          }),
          child: RichText(
            text: TextSpan(
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              children: const [
                TextSpan(text: "J'accepte la "),
                TextSpan(
                  text: "politique de confidentialité",
                  style: TextStyle(
                    color: Color(0xFFFF7A00),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      actions: _ModernActions(
        cancelLabel: 'Annuler',
        onCancel: () => Navigator.of(context).pop(),
        continueLabel: 'Envoyer le code',
        continueIcon: Icons.send_rounded,
        onContinue: _sendOtp,
        isLoading: _isLoading,
      ),
    );
  }

  // ============================================================
  // ÉTAPE 2 — OTP
  // ============================================================
  Widget _buildStep2() {
    return _StepContainer(
      icon: Icons.sms_outlined,
      iconColor: const Color(0xFF2E7D32),
      title: 'Code de vérification',
      subtitle: 'Entrez le code reçu à',
      subtitleHighlight: _email,
      children: [
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(6, (index) {
            return Container(
              width: 46,
              height: 56,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: TextField(
                controller: _otpControllers[index],
                focusNode: _otpFocusNodes[index],
                textAlign: TextAlign.center,
                maxLength: 1,
                keyboardType: TextInputType.number,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFFF7A00), width: 2),
                  ),
                  contentPadding: const EdgeInsets.all(12),
                ),
                onChanged: (v) => _onOtpChanged(v, index),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            );
          }),
        ),
        if (_errors.containsKey('otp')) ...[
          const SizedBox(height: 12),
          _ErrorText(_errors['otp']!),
        ],
        const SizedBox(height: 20),
        Center(
          child: TextButton.icon(
            onPressed: _isLoading ? null : _resendOtp,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text(
              'Renvoyer le code',
              style: TextStyle(
                color: Color(0xFFFF7A00),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
      actions: _ModernActions(
        cancelLabel: "Modifier l'email",
        cancelIcon: Icons.edit_outlined,
        onCancel: _prevStep,
        continueLabel: 'Vérifier',
        continueIcon: Icons.check_circle_outline,
        onContinue: _verifyOtp,
        isLoading: _isLoading,
      ),
    );
  }

  // ============================================================
  // ÉTAPE 3 — PROFIL
  // ============================================================
  Widget _buildStep3() {
    return _StepContainer(
      icon: Icons.store_outlined,
      iconColor: const Color(0xFF1976D2),
      title: "Informations de l'entreprise",
      subtitle: "Parlez-nous de votre activité.",
      children: [
        _ModernInput(
          icon: Icons.business_outlined,
          controller: _companyController,
          hintText: 'Ma Boutique SARL',
          maxLength: _maxStringLength,
          errorText: _errors['company_name'], // ← nom Laravel
          onChanged: (v) => setState(() {
            _companyName = v;
            _errors.remove('company_name');
          }),
        ),
        const SizedBox(height: 16),
        _ModernPhoneInput(
          country: _selectedCountry,
          controller: _phoneController,
          maxLength: _maxPhoneLength,
          errorText: _errors['phone'],
          onChanged: (v) => setState(() {
            _phone = v;
            _errors.remove('phone');
          }),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _ModernDropdown<String>(
                value: _countryCode,
                icon: Icons.public,
                items: countries.map((c) {
                  return DropdownMenuItem(
                    value: c.code,
                    child: Row(
                      children: [
                        Text(c.flag, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _countryCode = v;
                      _city = '';
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ModernDropdown<String?>(
                value: _city.isEmpty ? null : _city,
                icon: Icons.location_city,
                hint: 'Ville',
                errorText: _errors['city'],
                items: _selectedCountry.cities.map((c) {
                  return DropdownMenuItem(value: c, child: Text(c));
                }).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _city = v;
                      _errors.remove('city');
                    });
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _ModernInput(
          icon: Icons.location_on_outlined,
          controller: _addressController,
          hintText: 'Rue, quartier, bâtiment...',
          maxLength: _maxStringLength,
          errorText: _errors['address'],
          onChanged: (v) => setState(() {
            _address = v;
            _errors.remove('address');
          }),
        ),
      ],
      actions: _ModernActions(
        cancelLabel: 'Retour',
        cancelIcon: Icons.arrow_back,
        onCancel: _prevStep,
        continueLabel: 'Continuer',
        continueIcon: Icons.arrow_forward,
        onContinue: () {
          if (_validateStep3()) setState(() => _currentStep = 4);
        },
        isLoading: _isLoading,
      ),
    );
  }

  // ============================================================
  // ÉTAPE 4 — VALIDATION + KYC
  // ============================================================
  Widget _buildStep4() {
    return _StepContainer(
      icon: Icons.verified_user_outlined,
      iconColor: const Color(0xFF6A1B9A),
      title: 'Finalisation et sécurité',
      subtitle: "Définissez votre mot de passe et téléchargez vos documents.",
      children: [
        _ModernInput(
          icon: Icons.lock_outline,
          controller: _passwordController,
          hintText: 'Mot de passe (min. $_minPasswordLength caractères)',
          isPassword: true,
          obscureText: !_showPassword,
          errorText: _errors['password'],
          suffixIcon: IconButton(
            icon: Icon(
              _showPassword ? Icons.visibility_off : Icons.visibility,
              color: Colors.grey.shade500,
              size: 20,
            ),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ),
          onChanged: (v) => setState(() {
            _password = v;
            _errors.remove('password');
          }),
        ),
        const SizedBox(height: 16),
        _ModernInput(
          icon: Icons.lock_outline,
          controller: _confirmPasswordController,
          hintText: 'Confirmez le mot de passe',
          isPassword: true,
          obscureText: true,
          errorText: _errors['password_confirmation'], // ← nom Laravel
          onChanged: (v) => setState(() {
            _passwordConfirmation = v;
            _errors.remove('password_confirmation');
          }),
        ),
        const SizedBox(height: 28),

        // Section KYC
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.orange.shade50, Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.orange.shade100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF7A00),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.verified_user, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Documents requis (KYC)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          'JPEG, JPG ou PNG — Max 5 MB',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _ModernFileUpload(
                label: "Pièce d'identité — Recto",
                icon: Icons.credit_card,
                file: _idFront,
                hasError: _errors.containsKey('id_front'),
                onTap: () => _pickImage('id_front'), // ← nom Laravel
              ),
              if (_errors.containsKey('id_front')) ...[
                const SizedBox(height: 6),
                _ErrorText(_errors['id_front']!),
              ],
              const SizedBox(height: 12),
              _ModernFileUpload(
                label: "Pièce d'identité — Verso",
                icon: Icons.credit_card,
                file: _idBack,
                hasError: _errors.containsKey('id_back'),
                onTap: () => _pickImage('id_back'), // ← nom Laravel
              ),
              if (_errors.containsKey('id_back')) ...[
                const SizedBox(height: 6),
                _ErrorText(_errors['id_back']!),
              ],
              const SizedBox(height: 12),
              _ModernFileUpload(
                label: 'Selfie de vérification',
                icon: Icons.face,
                file: _selfie,
                hasError: _errors.containsKey('selfie'),
                onTap: () => _pickImage('selfie'),
              ),
              if (_errors.containsKey('selfie')) ...[
                const SizedBox(height: 6),
                _ErrorText(_errors['selfie']!),
              ],
            ],
          ),
        ),
      ],
      actions: _ModernActions(
        cancelLabel: 'Retour',
        cancelIcon: Icons.arrow_back,
        onCancel: _prevStep,
        continueLabel: 'Créer mon compte',
        continueIcon: Icons.rocket_launch_rounded,
        onContinue: _submitForm,
        isLoading: _isLoading,
        isSubmit: true,
      ),
    );
  }
}

// ============================================================
// WIDGETS AIDE — DESIGN MODERNE
// ============================================================

class _StepContainer extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? subtitleHighlight;
  final List<Widget> children;
  final _ModernActions actions;

  const _StepContainer({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.subtitleHighlight,
    required this.children,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 13.5,
                color: Colors.grey.shade600,
                height: 1.4,
              ),
              children: [
                TextSpan(text: subtitle),
                if (subtitleHighlight != null)
                  TextSpan(
                    text: ' $subtitleHighlight',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF7A00),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ...children,
          const SizedBox(height: 28),
          actions,
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ModernActions extends StatelessWidget {
  final String cancelLabel;
  final IconData? cancelIcon;
  final VoidCallback onCancel;
  final String continueLabel;
  final IconData continueIcon;
  final VoidCallback onContinue;
  final bool isLoading;
  final bool isSubmit;

  const _ModernActions({
    required this.cancelLabel,
    this.cancelIcon,
    required this.onCancel,
    required this.continueLabel,
    required this.continueIcon,
    required this.onContinue,
    required this.isLoading,
    this.isSubmit = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isLoading ? null : onCancel,
            icon: cancelIcon != null
                ? Icon(cancelIcon, size: 16, color: Colors.grey.shade700)
                : const SizedBox(),
            label: Text(
              cancelLabel,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Container(
            decoration: BoxDecoration(
              gradient: isLoading
                  ? null
                  : const LinearGradient(
                      colors: [Color(0xFFFF7A00), Color(0xFFFF9A3E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: isLoading
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0xFFFF7A00).withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: ElevatedButton.icon(
              onPressed: isLoading ? null : onContinue,
              icon: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(continueIcon, size: 18),
              label: Text(
                isLoading
                    ? 'Traitement...'
                    : isSubmit
                        ? 'Créer mon compte'
                        : continueLabel,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModernInput extends StatelessWidget {
  final IconData icon;
  final TextEditingController controller;
  final String hintText;
  final TextInputType keyboardType;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool isPassword;
  final bool obscureText;
  final Widget? suffixIcon;
  final int? maxLength;

  const _ModernInput({
    required this.icon,
    required this.controller,
    required this.hintText,
    this.keyboardType = TextInputType.text,
    this.errorText,
    this.onChanged,
    this.isPassword = false,
    this.obscureText = false,
    this.suffixIcon,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: errorText != null ? const Color(0xFFE53935) : Colors.grey.shade200,
              width: errorText != null ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscureText,
            maxLength: maxLength,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 14, color: Colors.black87),
            decoration: InputDecoration(
              counterText: '', // Cache le compteur maxLength
              prefixIcon: Container(
                margin: const EdgeInsets.only(right: 4),
                child: Icon(icon, color: Colors.grey.shade500, size: 20),
              ),
              suffixIcon: suffixIcon,
              hintText: hintText,
              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFFF7A00), width: 1.5),
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 8),
          _ErrorText(errorText!),
        ],
      ],
    );
  }
}

class _ModernPhoneInput extends StatelessWidget {
  final Country country;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final int? maxLength;

  const _ModernPhoneInput({
    required this.country,
    required this.controller,
    this.errorText,
    this.onChanged,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: errorText != null ? const Color(0xFFE53935) : Colors.grey.shade200,
          width: errorText != null ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(country.flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 6),
                Text(
                  country.dialCode,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.phone,
              maxLength: maxLength,
              onChanged: onChanged,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
              decoration: InputDecoration(
                counterText: '',
                hintText: '07 12 34 56',
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernDropdown<T> extends StatelessWidget {
  final T? value;
  final IconData icon;
  final String? hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? errorText;

  const _ModernDropdown({
    required this.value,
    required this.icon,
    this.hint,
    required this.items,
    required this.onChanged,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: errorText != null ? const Color(0xFFE53935) : Colors.grey.shade200,
          width: errorText != null ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Row(
            children: [
              Icon(icon, color: Colors.grey.shade500, size: 20),
              const SizedBox(width: 8),
              Text(hint ?? 'Sélectionner',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 14)),
            ],
          ),
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.grey),
          onChanged: onChanged,
          items: items,
          style: const TextStyle(fontSize: 14, color: Colors.black87),
        ),
      ),
    );
  }
}

class _ModernCheckbox extends StatelessWidget {
  final bool value;
  final bool hasError;
  final ValueChanged<bool?> onChanged;
  final Widget child;

  const _ModernCheckbox({
    required this.value,
    required this.hasError,
    required this.onChanged,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: value ? const Color(0xFFFF7A00) : Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: hasError
                      ? const Color(0xFFE53935)
                      : (value ? const Color(0xFFFF7A00) : Colors.grey.shade300),
                  width: 1.5,
                ),
                boxShadow: value
                    ? [
                        BoxShadow(
                          color: const Color(0xFFFF7A00).withOpacity(0.3),
                          blurRadius: 6,
                        ),
                      ]
                    : null,
              ),
              child: value
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _ModernFileUpload extends StatelessWidget {
  final String label;
  final IconData icon;
  final XFile? file;
  final bool hasError;
  final VoidCallback onTap;

  const _ModernFileUpload({
    required this.label,
    required this.icon,
    this.file,
    this.hasError = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isUploaded = file != null;

    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isUploaded
                  ? const Color(0xFFFF7A00).withOpacity(0.1)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isUploaded ? Icons.check_circle : icon,
              color: isUploaded ? const Color(0xFFFF7A00) : Colors.grey.shade500,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isUploaded ? file!.name : 'Appuyer pour sélectionner',
                  style: TextStyle(
                    fontSize: 11,
                    color: isUploaded ? Colors.grey.shade600 : Colors.grey.shade400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            isUploaded ? Icons.done_all : Icons.cloud_upload_outlined,
            color: isUploaded ? const Color(0xFF2E7D32) : Colors.grey.shade400,
            size: 22,
          ),
        ],
      ),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: isUploaded
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFF7A00), width: 1.5),
              ),
              child: content,
            )
          : DottedBorder(
              dashPattern: const [5, 4],
              color: hasError ? const Color(0xFFE53935) : Colors.grey.shade300,
              borderType: BorderType.RRect,
              radius: const Radius.circular(12),
              strokeWidth: 1.5,
              child: content,
            ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  final String text;
  const _ErrorText(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline, size: 14, color: Color(0xFFE53935)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFFE53935),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}