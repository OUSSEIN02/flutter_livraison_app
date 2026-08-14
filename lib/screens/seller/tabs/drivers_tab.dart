import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

class Driver {
  final String name;
  final String avatar;
  final double rating;
  final int deliveries;
  final bool online;
  final String vehicle;

  const Driver({
    required this.name,
    required this.avatar,
    required this.rating,
    required this.deliveries,
    required this.online,
    required this.vehicle,
  });
}

class DriversTab extends StatelessWidget {
  const DriversTab({super.key});

  static const List<Driver> _drivers = [
    Driver(name: 'Kévin Mbemba', avatar: '👨🏾', rating: 4.9, deliveries: 342, online: true, vehicle: 'Moto Yamaha'),
    Driver(name: 'Arnaud Nzamba', avatar: '👨🏾‍🦱', rating: 4.7, deliveries: 218, online: true, vehicle: 'Scooter Honda'),
    Driver(name: 'Patrick Ondo', avatar: '👨🏿', rating: 4.8, deliveries: 156, online: false, vehicle: 'Moto KTM'),
    Driver(name: 'Fabrice Ella', avatar: '👨🏾‍🦲', rating: 4.6, deliveries: 98, online: true, vehicle: 'Vélo cargo'),
    Driver(name: 'Steve Mba', avatar: '👨🏾', rating: 4.5, deliveries: 412, online: false, vehicle: 'Moto Yamaha'),
    Driver(name: 'Dieudonné K.', avatar: '👨🏿', rating: 4.9, deliveries: 287, online: true, vehicle: 'Scooter Peugeot'),
  ];

  @override
  Widget build(BuildContext context) {
    final online = _drivers.where((d) => d.online).length;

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
                    'Livreurs',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.black),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Gérez votre flotte de livreurs',
                    style: TextStyle(fontSize: 13, color: AppColors.grey),
                  ),
                ],
              ),
            ),
          ),

          // Carte résumé
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.orange, Color(0xFFFF9548)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: AppColors.orange.withOpacity(0.3), blurRadius: 16, offset: const Offset(0, 6)),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SummaryItem(label: 'Total', value: '${_drivers.length}'),
                    ),
                    Container(width: 1, height: 36, color: Colors.white.withOpacity(0.3)),
                    Expanded(child: _SummaryItem(label: 'En ligne', value: '$online')),
                    Container(width: 1, height: 36, color: Colors.white.withOpacity(0.3)),
                    Expanded(child: _SummaryItem(label: 'Hors ligne', value: '${_drivers.length - online}')),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // Titre section
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Liste des livreurs',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          // Liste
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _DriverCard(driver: _drivers[i]),
                childCount: _drivers.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.85)),
        ),
      ],
    );
  }
}

class _DriverCard extends StatelessWidget {
  final Driver driver;
  const _DriverCard({required this.driver});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.orangeLight,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(driver.avatar, style: const TextStyle(fontSize: 26)),
              ),
              if (driver.online)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.white, width: 2),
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
                  driver.name,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black),
                ),
                const SizedBox(height: 3),
                Text(driver.vehicle, style: const TextStyle(fontSize: 11.5, color: AppColors.grey)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Color(0xFFFFB800), size: 14),
                    const SizedBox(width: 2),
                    Text(
                      '${driver.rating}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
                    ),
                    const SizedBox(width: 10),
                    Icon(Icons.local_shipping_rounded, size: 13, color: AppColors.grey.withOpacity(0.7)),
                    const SizedBox(width: 3),
                    Text(
                      '${driver.deliveries} livraisons',
                      style: TextStyle(fontSize: 11, color: AppColors.grey.withOpacity(0.9)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: driver.online ? AppColors.green.withOpacity(0.12) : AppColors.grey.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              driver.online ? 'En ligne' : 'Hors ligne',
              style: TextStyle(
                color: driver.online ? AppColors.green : AppColors.grey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}