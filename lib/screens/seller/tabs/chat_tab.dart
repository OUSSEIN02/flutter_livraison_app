import 'package:flutter/material.dart';
import 'package:delivo/theme/app_colors.dart';

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  String _searchQuery = '';
  bool _onlyUnread = false;

  static const List<Conversation> _conversations = [
    Conversation(
      id: '1',
      name: 'Marie Ndong',
      avatar: '👩🏾',
      lastMessage: 'Mon colis est bien arrivé, merci beaucoup ! 🙏',
      time: '10:42',
      unreadCount: 2,
      isOnline: true,
      isVerified: true,
    ),
    Conversation(
      id: '2',
      name: 'Paul Koumba',
      avatar: '👨🏾‍🦱',
      lastMessage: 'Est-ce que la livraison peut se faire demain ?',
      time: '09:15',
      unreadCount: 1,
      isOnline: true,
      isVerified: false,
    ),
    Conversation(
      id: '3',
      name: 'Kévin Mbemba',
      avatar: '👨🏾',
      lastMessage: 'Je suis en route, j\'arrive dans 10 minutes',
      time: '08:50',
      unreadCount: 0,
      isOnline: true,
      isVerified: true,
    ),
    Conversation(
      id: '4',
      name: 'Sophie Abessolo',
      avatar: '👩🏽',
      lastMessage: 'Pouvez-vous me confirmer l\'adresse de retrait ?',
      time: 'Hier',
      unreadCount: 3,
      isOnline: false,
      isVerified: false,
    ),
    Conversation(
      id: '5',
      name: 'Jean Mba Ondo',
      avatar: '👨🏿',
      lastMessage: 'Merci pour votre rapidité, très satisfait du service',
      time: 'Hier',
      unreadCount: 0,
      isOnline: false,
      isVerified: true,
    ),
    Conversation(
      id: '6',
      name: 'Support Livraison',
      avatar: '🛵',
      lastMessage: 'Votre livreur a été assigné à la commande #CMD-1258',
      time: 'Lun.',
      unreadCount: 0,
      isOnline: true,
      isVerified: true,
      isSystem: true,
    ),
    Conversation(
      id: '7',
      name: 'Alice Dzang',
      avatar: '👩🏾‍🦱',
      lastMessage: 'Bonjour, je voudrais modifier l\'heure de livraison',
      time: 'Lun.',
      unreadCount: 1,
      isOnline: false,
      isVerified: false,
    ),
    Conversation(
      id: '8',
      name: 'Bruno Tchikaya',
      avatar: '👨🏾‍🦲',
      lastMessage: 'Photo reçue, merci pour le suivi 👍',
      time: 'Dim.',
      unreadCount: 0,
      isOnline: false,
      isVerified: false,
    ),
  ];

  int get _totalUnread =>
      _conversations.fold(0, (sum, c) => sum + c.unreadCount);

  List<Conversation> get _filtered {
    var list = _conversations;
    if (_onlyUnread) {
      list = list.where((c) => c.unreadCount > 0).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where((c) =>
              c.name.toLowerCase().contains(q) ||
              c.lastMessage.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Messages',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.black,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Communiquez avec vos clients et livreurs',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_totalUnread > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_totalUnread non lus',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Barre de recherche
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.greyLight),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  const Icon(Icons.search_rounded,
                      color: AppColors.grey, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Rechercher une conversation…',
                        hintStyle: TextStyle(
                            fontSize: 13, color: AppColors.grey),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Filtres
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _FilterButton(
                  label: 'Tous',
                  active: !_onlyUnread,
                  onTap: () => setState(() => _onlyUnread = false),
                ),
                const SizedBox(width: 8),
                _FilterButton(
                  label: 'Non lus',
                  active: _onlyUnread,
                  badge: _totalUnread,
                  onTap: () => setState(() => _onlyUnread = true),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {},
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.orangeLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.filter_list_rounded,
                            color: AppColors.orange, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Filtrer',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Liste des conversations
          Expanded(
            child: _filtered.isEmpty
                ? const _EmptyState()
                : ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _filtered.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 4),
                    itemBuilder: (context, i) =>
                        _ConversationRow(conversation: _filtered[i]),
                  ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Modèles ───────────────────────────────────────────────────
class Conversation {
  final String id;
  final String name;
  final String avatar;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final bool isOnline;
  final bool isVerified;
  final bool isSystem;

  const Conversation({
    required this.id,
    required this.name,
    required this.avatar,
    required this.lastMessage,
    required this.time,
    required this.unreadCount,
    required this.isOnline,
    this.isVerified = false,
    this.isSystem = false,
  });
}

// ─── Widgets ───────────────────────────────────────────────────
class _FilterButton extends StatelessWidget {
  final String label;
  final bool active;
  final int? badge;
  final VoidCallback onTap;

  const _FilterButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.black : AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active ? AppColors.black : AppColors.greyLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : AppColors.black,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (badge != null && badge! > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.orange
                      : AppColors.orange.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badge',
                  style: TextStyle(
                    color: active ? Colors.white : AppColors.orange,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  final Conversation conversation;
  const _ConversationRow({required this.conversation});

  @override
  Widget build(BuildContext context) {
    final hasUnread = conversation.unreadCount > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // TODO: Navigator.push vers ConversationDetailScreen
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: hasUnread
                ? AppColors.orangeLight.withOpacity(0.5)
                : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              // Avatar avec indicateur online
              Stack(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: conversation.isSystem
                          ? AppColors.orange.withOpacity(0.15)
                          : AppColors.orangeLight,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      conversation.avatar,
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                  if (conversation.isOnline)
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

              // Contenu
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  conversation.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: hasUnread
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: AppColors.black,
                                  ),
                                ),
                              ),
                              if (conversation.isVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(Icons.verified_rounded,
                                    color: AppColors.orange, size: 14),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          conversation.time,
                          style: TextStyle(
                            fontSize: 11,
                            color: hasUnread
                                ? AppColors.orange
                                : AppColors.grey,
                            fontWeight: hasUnread
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: hasUnread
                                  ? AppColors.black
                                  : AppColors.grey,
                              fontWeight: hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (hasUnread)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${conversation.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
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
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: AppColors.orangeLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chat_bubble_outline_rounded,
                color: AppColors.orange, size: 36),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aucun message',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Vos conversations apparaîtront ici',
            style: TextStyle(fontSize: 12.5, color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}