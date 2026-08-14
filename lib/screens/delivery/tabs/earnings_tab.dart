import 'package:flutter/material.dart';

class _Palette {
  static const bg = Color(0xFFF7F7FA);
  static const card = Colors.white;
  static const stroke = Color(0xFFEDEDF2);
  static const orange = Color(0xFFFF7A00);
  static const orangeDark = Color(0xFFE86A00);
  static const orangeSoft = Color(0xFFFFF0DF);
  static const black = Color(0xFF161616);
  static const green = Color(0xFF16A34A);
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

enum EarningsPeriod { week, month, year }

class EarningsTab extends StatefulWidget {
  const EarningsTab({super.key});

  @override
  State<EarningsTab> createState() => _EarningsTabState();
}

class _EarningsTabState extends State<EarningsTab> {
  EarningsPeriod _period = EarningsPeriod.week;

  // Données mockées par période
  final Map<EarningsPeriod, Map<String, dynamic>> _data = {
    EarningsPeriod.week: {
      'total': 85400,
      'courses': 28,
      'distance': '142 km',
      'time': '22h 30',
      'daily': [12000, 14500, 11800, 16200, 18900, 12000, 0],
    },
    EarningsPeriod.month: {
      'total': 342800,
      'courses': 124,
      'distance': '612 km',
      'time': '96h',
      'daily': [45000, 52000, 48000, 61000, 55000, 49000, 32800],
    },
    EarningsPeriod.year: {
      'total': 3842000,
      'courses': 1485,
      'distance': '7 240 km',
      'time': '1 120h',
      'daily': [280000, 310000, 295000, 340000, 325000, 385000, 342800],
    },
  };

  static const List<Transaction> _transactions = [
    Transaction(
      id: 'VIR-2026-008',
      type: TransactionType.withdrawal,
      title: 'Virement bancaire',
      subtitle: 'Banque BGFI ••4521',
      amount: 50000,
      date: '05 août 2026',
      status: 'Effectué',
    ),
    Transaction(
      id: '#CMD-1258',
      type: TransactionType.earning,
      title: 'Course #CMD-1258',
      subtitle: 'Akanda → Libreville',
      amount: 4500,
      date: '08 août 2026',
      status: 'Crédité',
    ),
    Transaction(
      id: '#CMD-1257',
      type: TransactionType.earning,
      title: 'Course #CMD-1257',
      subtitle: 'Libreville → Owendo',
      amount: 3800,
      date: '08 août 2026',
      status: 'Crédité',
    ),
    Transaction(
      id: '#CMD-1256',
      type: TransactionType.earning,
      title: 'Course #CMD-1256',
      subtitle: 'Owendo → Akanda',
      amount: 5200,
      date: '08 août 2026',
      status: 'Crédité',
    ),
    Transaction(
      id: 'VIR-2026-007',
      type: TransactionType.withdrawal,
      title: 'Virement bancaire',
      subtitle: 'Banque BGFI ••4521',
      amount: 75000,
      date: '29 juil. 2026',
      status: 'Effectué',
    ),
    Transaction(
      id: 'BONUS-AUG',
      type: TransactionType.bonus,
      title: 'Bonus performance',
      subtitle: '98% d\'acceptation',
      amount: 5000,
      date: '01 août 2026',
      status: 'Crédité',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final data = _data[_period]!;
    final total = data['total'] as int;
    final daily = data['daily'] as List<int>;

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Header
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mes gains',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: _Palette.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Solde, historique et retraits',
                    style: TextStyle(fontSize: 13, color: _Palette.textSecondary),
                  ),
                ],
              ),
            ),
          ),

          // Carte solde disponible (style dark premium)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [_Palette.orange, _Palette.orangeDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _Palette.orange.withOpacity(0.3),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -40,
                      top: -40,
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 20,
                      top: 20,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Solde disponible',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${total.toString().replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]} ")}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'FCFA',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {},
                                  icon: const Icon(Icons.history_rounded,
                                      size: 16),
                                  label: const Text('Historique',
                                      style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(
                                        color: Colors.white.withOpacity(0.4)),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {},
                                  icon: const Icon(Icons.arrow_downward_rounded,
                                      size: 16),
                                  label: const Text('Retirer',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _Palette.orange,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    elevation: 0,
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
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // Sélecteur de période
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text(
                    'Récapitulatif',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _Palette.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  _PeriodSelector(
                    period: _period,
                    onChanged: (p) => setState(() => _period = p),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          // Graphique simple (barres)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _Palette.card,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: _Palette.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _period == EarningsPeriod.week
                          ? '7 derniers jours'
                          : _period == EarningsPeriod.month
                              ? '7 dernières semaines'
                              : '7 derniers mois',
                      style: const TextStyle(
                        fontSize: 12,
                        color: _Palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 120,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(daily.length, (i) {
                          final max = daily.reduce((a, b) => a > b ? a : b);
                          final value = daily[i];
                          final height = max > 0
                              ? (value / max) * 90
                              : 0.0;
                          return Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    height: height,
                                    decoration: BoxDecoration(
                                      color: _Palette.orange.withOpacity(0.85),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _period == EarningsPeriod.week
                                        ? ['L', 'M', 'M', 'J', 'V', 'S', 'D'][i]
                                        : '${i + 1}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: _Palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // Stats détaillées
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _Palette.card,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: _Palette.cardShadow,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _InfoStat(
                        icon: Icons.local_shipping_rounded,
                        color: _Palette.orange,
                        label: 'Courses',
                        value: '${data['courses']}',
                      ),
                    ),
                    Container(width: 1, height: 40, color: _Palette.stroke),
                    Expanded(
                      child: _InfoStat(
                        icon: Icons.route_rounded,
                        color: _Palette.green,
                        label: 'Distance',
                        value: data['distance'] as String,
                      ),
                    ),
                    Container(width: 1, height: 40, color: _Palette.stroke),
                    Expanded(
                      child: _InfoStat(
                        icon: Icons.access_time_rounded,
                        color: _Palette.black,
                        label: 'En ligne',
                        value: data['time'] as String,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // Titre transactions
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Text(
                    'Transactions récentes',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _Palette.textPrimary,
                    ),
                  ),
                  Spacer(),
                  Text(
                    'Voir tout',
                    style: TextStyle(
                      color: _Palette.orange,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Liste transactions
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _TransactionRow(tx: _transactions[i]),
                childCount: _transactions.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  final EarningsPeriod period;
  final ValueChanged<EarningsPeriod> onChanged;

  const _PeriodSelector({required this.period, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _Palette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Palette.stroke),
        boxShadow: _Palette.cardShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PeriodButton(
            label: '7j',
            active: period == EarningsPeriod.week,
            onTap: () => onChanged(EarningsPeriod.week),
          ),
          _PeriodButton(
            label: '30j',
            active: period == EarningsPeriod.month,
            onTap: () => onChanged(EarningsPeriod.month),
          ),
          _PeriodButton(
            label: '1 an',
            active: period == EarningsPeriod.year,
            onTap: () => onChanged(EarningsPeriod.year),
          ),
        ],
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PeriodButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _Palette.black : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _Palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _InfoStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _InfoStat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _Palette.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: _Palette.textSecondary,
          ),
        ),
      ],
    );
  }
}

enum TransactionType { earning, withdrawal, bonus }

class Transaction {
  final String id;
  final TransactionType type;
  final String title;
  final String subtitle;
  final int amount;
  final String date;
  final String status;

  const Transaction({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.date,
    required this.status,
  });
}

class _TransactionRow extends StatelessWidget {
  final Transaction tx;
  const _TransactionRow({required this.tx});

  IconData get _icon {
    switch (tx.type) {
      case TransactionType.earning:
        return Icons.arrow_upward_rounded;
      case TransactionType.withdrawal:
        return Icons.arrow_downward_rounded;
      case TransactionType.bonus:
        return Icons.card_giftcard_rounded;
    }
  }

  Color get _color {
    switch (tx.type) {
      case TransactionType.earning:
        return _Palette.green;
      case TransactionType.withdrawal:
        return _Palette.orange;
      case TransactionType.bonus:
        return const Color(0xFF7C3AED);
    }
  }

  String get _sign {
    switch (tx.type) {
      case TransactionType.earning:
      case TransactionType.bonus:
        return '+';
      case TransactionType.withdrawal:
        return '-';
    }
  }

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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, color: _color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _Palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tx.subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: _Palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$_sign${tx.amount.toString().replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]} ")} FCFA',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _color,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                tx.date,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: _Palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}