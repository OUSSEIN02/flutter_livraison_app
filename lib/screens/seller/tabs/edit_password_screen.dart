import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../../services/api_client.dart';

class EditPasswordScreen extends StatefulWidget {
  const EditPasswordScreen({super.key});

  @override
  State<EditPasswordScreen> createState() => _EditPasswordScreenState();
}

class _EditPasswordScreenState extends State<EditPasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _isLoading = false;
  Map<String, String> _errors = {};

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  ({String level, String text, Color color, double percent}) _passwordStrength(
      String pwd) {
    if (pwd.isEmpty) {
      return (level: 'empty', text: '', color: Colors.grey.shade200, percent: 0);
    }
    int score = 0;
    if (pwd.length >= 6) score++;
    if (pwd.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(pwd) && RegExp(r'[0-9]').hasMatch(pwd)) {
      score++;
    }
    if (score <= 1) {
      return (
        level: 'weak',
        text: 'Faible',
        color: Colors.red,
        percent: 0.33
      );
    }
    if (score == 2) {
      return (
        level: 'medium',
        text: 'Moyen',
        color: Colors.amber.shade700,
        percent: 0.66
      );
    }
    return (
      level: 'strong',
      text: 'Fort',
      color: Colors.green,
      percent: 1.0
    );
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
            'Êtes-vous sûr de vouloir changer votre mot de passe ? Cette action est irréversible.'),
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
      await ApiClient.put(
        '/user/password',
        {
          'current_password': _currentCtrl.text,
          'new_password': _newCtrl.text,
          'new_password_confirmation': _confirmCtrl.text,
        },
        withAuth: true,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;

      if (e.isValidationError && e.validationErrors != null) {
        final mapped = <String, String>{};
        e.validationErrors!.forEach((key, msgs) {
          if (key == 'current_password') mapped['current'] = msgs.first;
          else if (key == 'new_password') mapped['new'] = msgs.first;
          else if (key == 'new_password_confirmation') {
            mapped['confirm'] = msgs.first;
          } else {
            mapped[key] = msgs.first;
          }
        });
        setState(() => _errors = mapped);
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
    required bool visible,
    required VoidCallback toggle,
    String fieldName = '',
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      prefixIcon: const Icon(Icons.lock_outline, color: AppColors.grey),
      suffixIcon: IconButton(
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: Colors.grey.shade500,
          size: 20,
        ),
        onPressed: toggle,
      ),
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
    final strength = _passwordStrength(_newCtrl.text);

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
          'Changer le mot de passe',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pour changer votre mot de passe, entrez d\'abord votre mot de passe actuel.',
                      style: TextStyle(fontSize: 12.5, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── Mot de passe actuel ──
            _FieldLabel(label: 'Mot de passe actuel', required: true),
            const SizedBox(height: 6),
            TextFormField(
              controller: _currentCtrl,
              obscureText: !_showCurrent,
              decoration: _deco(
                hint: '••••••••',
                visible: _showCurrent,
                toggle: () => setState(() => _showCurrent = !_showCurrent),
                fieldName: 'current',
              ),
              validator: (v) => v == null || v.isEmpty
                  ? 'Le mot de passe actuel est requis'
                  : null,
              onChanged: (_) => _errors.remove('current'),
            ),
            const SizedBox(height: 20),

            // ── Nouveau mot de passe ──
            _FieldLabel(label: 'Nouveau mot de passe', required: true),
            const SizedBox(height: 6),
            TextFormField(
              controller: _newCtrl,
              obscureText: !_showNew,
              decoration: _deco(
                hint: '••••••••',
                visible: _showNew,
                toggle: () => setState(() => _showNew = !_showNew),
                fieldName: 'new',
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Le nouveau mot de passe est requis';
                }
                if (v.length < 6) {
                  return 'Minimum 6 caractères';
                }
                return null;
              },
              onChanged: (_) {
                setState(() {});
                _errors.remove('new');
              },
            ),

            // Indicateur de force
            if (_newCtrl.text.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: strength.percent,
                        child: Container(
                          decoration: BoxDecoration(
                            color: strength.color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Force : ${strength.text}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: strength.color,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),

            // ── Confirmation ──
            _FieldLabel(label: 'Confirmer le mot de passe', required: true),
            const SizedBox(height: 6),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: !_showConfirm,
              decoration: _deco(
                hint: '••••••••',
                visible: _showConfirm,
                toggle: () => setState(() => _showConfirm = !_showConfirm),
                fieldName: 'confirm',
              ),
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'La confirmation est requise';
                }
                if (v != _newCtrl.text) {
                  return 'Les mots de passe ne correspondent pas';
                }
                return null;
              },
              onChanged: (_) => _errors.remove('confirm'),
            ),
            const SizedBox(height: 24),

            // ── Conseils de sécurité ──
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.orange.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_outlined,
                          color: AppColors.orange, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Conseils de sécurité',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _Tip(
                    icon: Icons.check_circle_outline,
                    color: Colors.green,
                    text: 'Minimum 8 caractères avec lettres et chiffres',
                  ),
                  const SizedBox(height: 6),
                  _Tip(
                    icon: Icons.check_circle_outline,
                    color: Colors.green,
                    text: 'Évitez les informations personnelles',
                  ),
                  const SizedBox(height: 6),
                  _Tip(
                    icon: Icons.warning_amber_outlined,
                    color: Colors.amber.shade700,
                    text: 'Ne partagez jamais votre mot de passe',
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
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isLoading
                    ? null
                    : () {
                        _currentCtrl.clear();
                        _newCtrl.clear();
                        _confirmCtrl.clear();
                        setState(() => _errors = {});
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.black,
                  side: const BorderSide(color: AppColors.greyLight),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: const Text('Annuler'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.orange.withOpacity(0.6),
                  padding: const EdgeInsets.symmetric(vertical: 14),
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
                    : const Icon(Icons.lock_reset_outlined, size: 18),
                label: Text(
                  _isLoading ? 'Traitement...' : 'Changer le mot de passe',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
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
            const TextSpan(text: ' *', style: TextStyle(color: Colors.red)),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Tip({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppColors.black),
          ),
        ),
      ],
    );
  }
}