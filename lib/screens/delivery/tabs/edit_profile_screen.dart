import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final bool isSeller;
  

  const EditProfileScreen({
    super.key,
    required this.profile,
    required this.isSeller,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _countryCtrl;
  late final TextEditingController _companyCtrl;

  

  bool _isLoading = false;
  Map<String, String> _errors = {};

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl = TextEditingController(text: p['name']?.toString() ?? '');
    _emailCtrl = TextEditingController(text: p['email']?.toString() ?? '');
    _phoneCtrl = TextEditingController(text: p['phone']?.toString() ?? '');
    _addressCtrl = TextEditingController(text: p['address']?.toString() ?? '');
    _cityCtrl = TextEditingController(text: p['city']?.toString() ?? '');
    _countryCtrl = TextEditingController(text: p['country']?.toString() ?? '');
    _companyCtrl =
        TextEditingController(text: p['company_name']?.toString() ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _countryCtrl.dispose();
    _companyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.orange),
            SizedBox(width: 8),
            Text('Confirmation'),
          ],
        ),
        content: const Text(
            'Êtes-vous sûr de vouloir mettre à jour ces informations ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      final body = {
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        if (widget.isSeller) ...{
          'address': _addressCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
          'country': _countryCtrl.text.trim(),
          'company_name': _companyCtrl.text.trim(),
        },
      };

      await ApiClient.put('/livreur/profile', body, withAuth: true);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil mis à jour avec succès'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;

      if (e.isValidationError && e.validationErrors != null) {
        setState(() {
          _errors = e.getAllFieldErrors();
        });
        _showError(e.displayMessage);
      } else {
        _showError(e.displayMessage);
      }
    } catch (_) {
      if (!mounted) return;
      _showError('Une erreur est survenue.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: Colors.red.shade400,
      behavior: SnackBarBehavior.floating,
    ));
  }

  InputDecoration _deco({
    required String hint,
    IconData? prefixIcon,
    String fieldName = '',
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      prefixIcon:
          prefixIcon != null ? Icon(prefixIcon, color: AppColors.grey) : null,
      errorText: _errors[fieldName],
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
        title: Text(
          'Modifier le profil',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            _FieldLabel(
                label: widget.isSeller ? 'Nom de l\'entreprise' : 'Nom complet',
                required: true),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nameCtrl,
              decoration: _deco(
                hint: 'Ex: Boutique Prestige',
                prefixIcon: Icons.person_outline,
                fieldName: 'name',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Ce champ est requis' : null,
              onChanged: (_) => _errors.remove('name'),
            ),

            if (widget.isSeller) ...[
              const SizedBox(height: 16),
              _FieldLabel(label: 'Raison sociale / Nom commercial'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _companyCtrl,
                decoration: _deco(
                  hint: 'Nom commercial',
                  prefixIcon: Icons.business_outlined,
                  fieldName: 'company_name',
                ),
                onChanged: (_) => _errors.remove('company_name'),
              ),
            ],

            const SizedBox(height: 16),
            _FieldLabel(label: 'Adresse email', required: true),
            const SizedBox(height: 6),
            
           TextFormField(
            controller: _emailCtrl,
            enabled: false,
            decoration: _deco(
              hint: 'exemple@email.com',
              prefixIcon: Icons.email_outlined,
              fieldName: 'email',
            ).copyWith(
              suffixIcon: const Icon(
                Icons.lock_outline,
                size: 18,
                color: AppColors.grey,
              ),
            ),
          ),

            const SizedBox(height: 16),
            _FieldLabel(label: 'Numéro de téléphone'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: _deco(
                hint: '+241 XX XX XX XX',
                prefixIcon: Icons.phone_outlined,
                fieldName: 'phone',
              ),
              onChanged: (_) => _errors.remove('phone'),
            ),

            if (widget.isSeller) ...[
              const SizedBox(height: 16),
              _FieldLabel(label: 'Adresse physique'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _addressCtrl,
                decoration: _deco(
                  hint: 'Quartier, rue, bâtiment...',
                  prefixIcon: Icons.location_on_outlined,
                  fieldName: 'address',
                ),
                onChanged: (_) => _errors.remove('address'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FieldLabel(label: 'Ville'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _cityCtrl,
                          decoration: _deco(
                            hint: 'Libreville',
                            fieldName: 'city',
                          ),
                          onChanged: (_) => _errors.remove('city'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FieldLabel(label: 'Pays'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _countryCtrl,
                          decoration: _deco(
                            hint: 'Gabon',
                            fieldName: 'country',
                          ),
                          onChanged: (_) => _errors.remove('country'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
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
            onPressed: _isLoading ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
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
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(
              _isLoading ? 'Enregistrement...' : 'Mettre à jour',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final bool required;
  const _FieldLabel({required this.label, this.required = false});

  @override
  Widget build(BuildContext context) {
    return RichText(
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
    );
  }
}