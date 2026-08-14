import 'package:flutter/material.dart';

/// Modèle décrivant chaque rôle proposé à l'inscription.
class RoleOption {
  final String title;
  final String subtitle;
  final IconData icon;

  const RoleOption({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  // Index du rôle sélectionné (0 = vendeur, sélectionné par défaut).
  int _selectedIndex = 0;

  final List<RoleOption> _roles = const [
    RoleOption(
      title: 'Je suis vendeur',
      subtitle: 'Publiez vos commandes et trouvez des livreurs fiables.',
      icon: Icons.storefront_outlined,
    ),
    RoleOption(
      title: 'Je suis livreur',
      subtitle: 'Recevez des livraisons et gagnez de l\'argent.',
      icon: Icons.delivery_dining_outlined,
    ),
  ];

  static const Color orange = Color(0xFFFF7A00);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 30),
              // Titre principal
              const Text(
                "Je m'inscris en tant que",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              // Sous-titre
              Text(
                "Choisissez votre rôle pour profiter des meilleures fonctionnalités.",
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),

              // Liste des rôles
              Expanded(
                child: ListView.separated(
                  itemCount: _roles.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final role = _roles[index];
                    final bool isSelected = _selectedIndex == index;
                    return _RoleCard(
                      role: role,
                      isSelected: isSelected,
                      onTap: () => setState(() => _selectedIndex = index),
                    );
                  },
                ),
              ),

              // Bouton Continuer
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    // Navigation selon le rôle sélectionné
                    if (_selectedIndex == 0) {
                      // Vendeur
                      Navigator.pushNamed(context, '/seller/signup');
                    } else if (_selectedIndex == 1) {
                      // Livreur
                      Navigator.pushNamed(context, '/driver/signup');
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: const Text(
                    'Continuer',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Lien "J'ai déjà un compte ? Me connecter"
              Center(
                child: TextButton(
                  onPressed: () {
                    // Naviguer vers la page de connexion
                    Navigator.pushNamed(context, '/login');
                  },
                  child: Text.rich(
                    TextSpan(
                      text: "J'ai déjà un compte ? ",
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 14,
                      ),
                      children: const [
                        TextSpan(
                          text: "Me connecter",
                          style: TextStyle(
                            color: orange,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Carte représentant un rôle sélectionnable.
class _RoleCard extends StatelessWidget {
  final RoleOption role;
  final bool isSelected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.role,
    required this.isSelected,
    required this.onTap,
  });

  static const Color orange = Color(0xFFFF7A00);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? orange.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? orange : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Icône dans un cercle
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isSelected ? orange : Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                role.icon,
                color: isSelected ? Colors.white : Colors.grey.shade600,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            // Titre + sous-titre
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    role.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    role.subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            // Indicateur radio
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? orange : Colors.grey.shade400,
                  width: 2,
                ),
                color: Colors.transparent,
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: orange,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}