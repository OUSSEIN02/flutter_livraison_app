import 'package:flutter/material.dart';

/// Palette dédiée à l'app livreur — cohérente avec l'app vendeur
class _Palette {
  static const bg = Color(0xFFF7F7FA);
  static const card = Colors.white;
  static const stroke = Color(0xFFEDEDF2);

  static const orange = Color(0xFFFF7A00);
  static const orangeDark = Color(0xFFE86A00);
  static const orangeSoft = Color(0xFFFFF0DF);
  static const orangeLight = Color(0xFFFFB067);

  static const black = Color(0xFF161616);
  static const blackSoft = Color(0xFF3E3E3E);

  static const green = Color(0xFF16A34A);
  static const greenSoft = Color(0xFFDCFCE7);
  static const red = Color(0xFFDC2626);

  static const textPrimary = Color(0xFF161616);
  static const textSecondary = Color(0xFF8B8B93);

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];
}

class DeliveryHomeTab extends StatefulWidget {
  const DeliveryHomeTab({super.key});

  @override
  State<DeliveryHomeTab> createState() => _DeliveryHomeTabState();
}

class _DeliveryHomeTabState extends State<DeliveryHomeTab> {
  bool _isOnline = true;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── 1. Header livreur ──
          SliverToBoxAdapter(
            child: _DriverHeader(
              isOnline: _isOnline,
              onToggle: (v) => setState(() => _isOnline = v),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 18)),

          // ── 2. Grande carte "statut en ligne" ──
          SliverToBoxAdapter(
            child: _OnlineStatusCard(
              isOnline: _isOnline,
              onToggle: (v) => setState(() => _isOnline = v),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 16)),

          // ── 3. Gains du jour (style RevenueCard) ──
          const SliverToBoxAdapter(child: _EarningsCard()),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // ── 4. Course active (si en cours) ──
          if (_isOnline) ...[
            const SliverToBoxAdapter(child: _ActiveDeliveryCard()),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],

          // ── 5. Stats de performance ──
          const SliverToBoxAdapter(child: _DriverStatsRow()),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // ── 6. Courses récentes ──
          const SliverToBoxAdapter(child: _RecentDeliveriesSection()),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 1️⃣ HEADER LIVREUR (avec toggle online rapide)
// ═══════════════════════════════════════════════════════════════
class _DriverHeader extends StatelessWidget {
  final bool isOnline;
  final ValueChanged<bool> onToggle;

  const _DriverHeader({required this.isOnline, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: _Palette.black),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              // Avatar livreur avec badge en ligne
              Stack(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _Palette.orangeSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const CircleAvatar(
                      radius: 18,
                      backgroundImage: AssetImage('assets/default_avatar.jpg'),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: isOnline ? _Palette.green : _Palette.textSecondary,
                        shape: BoxShape.circle,
                        border: Border.all(color: _Palette.black, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bonjour Kévin 👋',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withOpacity(0.7),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Prêt pour les courses ?',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Notifications
              _HeaderIconButton(
                icon: Icons.notifications_none_rounded,
                showDot: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final bool showDot;
  const _HeaderIconButton({required this.icon, this.showDot = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _Palette.cardShadow,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, color: _Palette.black, size: 22),
          if (showDot)
            Positioned(
              top: 9,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _Palette.orange,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 2️⃣ CARTE STATUT (Online/Offline) — élément central du livreur
// ═══════════════════════════════════════════════════════════════
class _OnlineStatusCard extends StatelessWidget {
  final bool isOnline;
  final ValueChanged<bool> onToggle;

  const _OnlineStatusCard({required this.isOnline, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final primary = isOnline ? _Palette.green : _Palette.textSecondary;
    final soft = isOnline ? _Palette.greenSoft : const Color(0xFFEDEDF2);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: soft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: primary.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isOnline ? 'Vous êtes en ligne' : 'Vous êtes hors ligne',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isOnline
                        ? 'Vous recevrez des propositions de courses'
                        : 'Activez-vous pour recevoir des courses',
                    style: TextStyle(
                      fontSize: 12,
                      color: primary.withOpacity(0.75),
                    ),
                  ),
                ],
              ),
            ),
            // Toggle switch custom
            GestureDetector(
              onTap: () => onToggle(!isOnline),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 54,
                height: 32,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: isOnline ? primary : _Palette.stroke,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 250),
                  alignment: isOnline ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 3️⃣ CARTE GAINS DU JOUR (équivalent RevenueCard vendeur)
// ═══════════════════════════════════════════════════════════════
class _EarningsCard extends StatelessWidget {
  const _EarningsCard();

  @override
  Widget build(BuildContext context) {
    const accent = _Palette.orange;
    const darkBg = Color(0xFF161C10);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: darkBg,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: _Palette.orange.withOpacity(0.25),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Halo orange en haut à droite
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withOpacity(0.18),
                      accent.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),

            // Icône argent
            Positioned(
              right: 18,
              top: 16,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Gains d'aujourd'hui",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text(
                        '28 500',
                        style: TextStyle(
                          color: accent,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'FCFA',
                        style: TextStyle(
                          color: accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.arrow_upward_rounded,
                              color: accent,
                              size: 13,
                            ),
                            SizedBox(width: 3),
                            Text(
                              '24%',
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  FractionallySizedBox(
                    widthFactor: 0.6,
                    alignment: Alignment.centerLeft,
                    child: Divider(
                      color: Colors.white.withOpacity(0.12),
                      height: 1,
                      thickness: 1,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Stats : Courses, Distance, Temps
                  Row(
                    children: [
                      _buildStatItem('Courses', '12'),
                      _buildStatSeparator(),
                      _buildStatItem('Distance', '47 km'),
                      _buildStatSeparator(),
                      _buildStatItem('En ligne', '5h 20'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.55),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatSeparator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Container(
        width: 1,
        height: 26,
        color: Colors.white.withOpacity(0.12),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 4️⃣ COURSE ACTIVE (affichée uniquement si en ligne)
// ═══════════════════════════════════════════════════════════════
class _ActiveDeliveryCard extends StatelessWidget {
  const _ActiveDeliveryCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Course en cours',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _Palette.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _Palette.orange.withOpacity(0.25)),
              boxShadow: [
                BoxShadow(
                  color: _Palette.orange.withOpacity(0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header course
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _Palette.orange.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '#CMD-1258',
                        style: TextStyle(
                          color: _Palette.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.two_wheeler_rounded,
                        color: _Palette.orange, size: 16),
                    const SizedBox(width: 4),
                    const Text(
                      '2.4 km restants',
                      style: TextStyle(
                        color: _Palette.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '4 500 FCFA',
                      style: const TextStyle(
                        color: _Palette.black,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Parcours pickup -> dropoff
                const _RouteStep(
                  icon: Icons.store_rounded,
                  color: _Palette.orange,
                  title: 'Pickup - Restaurant Le Gourmet',
                  subtitle: 'Boulevard Triomphal, Libreville',
                  isLast: false,
                ),
                const _RouteStep(
                  icon: Icons.location_on_rounded,
                  color: _Palette.green,
                  title: 'Déposer chez Marie N.',
                  subtitle: 'Akanda, Résidence Les Palmiers',
                  isLast: true,
                ),

                const SizedBox(height: 14),

                // Bouton action principale
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _Palette.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_rounded, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Colis récupéré',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // Actions secondaires
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.phone_rounded, size: 16),
                        label: const Text('Appeler',
                            style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _Palette.black,
                          side: const BorderSide(color: _Palette.stroke),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.map_rounded, size: 16),
                        label: const Text('Naviguer',
                            style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _Palette.black,
                          side: const BorderSide(color: _Palette.stroke),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteStep extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool isLast;

  const _RouteStep({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Icône + ligne verticale
        Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 22,
                color: _Palette.stroke,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _Palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _Palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 5️⃣ STATS DE PERFORMANCE (note, taux acceptation…)
// ═══════════════════════════════════════════════════════════════
class _DriverStatsRow extends StatelessWidget {
  const _DriverStatsRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Vos performances',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.star_rounded,
                  color: const Color(0xFFFFB800),
                  value: '4.9',
                  label: 'Note moyenne',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: Icons.check_circle_rounded,
                  color: _Palette.green,
                  value: '96%',
                  label: 'Acceptation',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: Icons.local_shipping_rounded,
                  color: _Palette.orange,
                  value: '342',
                  label: 'Courses',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;

  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: _Palette.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: _Palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// 6️⃣ COURSES RÉCENTES (aperçu historique)
// ═══════════════════════════════════════════════════════════════
class _RecentDeliveriesSection extends StatelessWidget {
  const _RecentDeliveriesSection();

  static const _deliveries = [
    {'id': '#CMD-1257', 'route': 'Libreville → Owendo', 'amount': '3 800 FCFA', 'time': 'Il y a 2h', 'status': 'delivered'},
    {'id': '#CMD-1256', 'route': 'Owendo → Akanda', 'amount': '5 200 FCFA', 'time': 'Il y a 4h', 'status': 'delivered'},
    {'id': '#CMD-1254', 'route': 'Akanda → Libreville', 'amount': '2 900 FCFA', 'time': 'Hier', 'status': 'delivered'},
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Courses récentes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _Palette.textPrimary,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {},
                child: const Text(
                  'Voir tout',
                  style: TextStyle(
                    color: _Palette.orange,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._deliveries.map((d) => _RecentDeliveryRow(delivery: d)),
        ],
      ),
    );
  }
}

class _RecentDeliveryRow extends StatelessWidget {
  final Map<String, String> delivery;
  const _RecentDeliveryRow({required this.delivery});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: _Palette.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _Palette.green.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.check_circle_rounded,
                color: _Palette.green, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      delivery['id']!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: _Palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _Palette.green.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Livré',
                        style: TextStyle(
                          color: _Palette.green,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  delivery['route']!,
                  style: const TextStyle(
                      fontSize: 12, color: _Palette.textSecondary),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                delivery['time']!,
                style: const TextStyle(
                    fontSize: 11, color: _Palette.textSecondary),
              ),
              const SizedBox(height: 3),
              Text(
                delivery['amount']!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _Palette.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}