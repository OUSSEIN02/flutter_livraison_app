import 'package:flutter/material.dart';

class _Palette {
  static const bg = Color(0xFFF7F7FA);
  static const card = Colors.white;
  static const stroke = Color(0xFFEDEDF2);
  static const orange = Color(0xFFFF7A00);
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

enum ChatFilter { all, sellers, clients, support }

class Conversation {
  final String id;
  final String name;
  final String avatar;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final bool isOnline;
  final ChatFilter type;
  final bool isPriority; // messages urgents (vendeur/client pendant course)

  const Conversation({
    required this.id,
    required this.name,
    required this.avatar,
    required this.lastMessage,
    required this.time,
    required this.unreadCount,
    required this.isOnline,
    required this.type,
    this.isPriority = false,
  });
}

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  ChatFilter _filter = ChatFilter.all;
  String _searchQuery = '';

  static const List<Conversation> _conversations = [
    Conversation(
      id: '1',
      name: 'Marie N. (Cliente)',
      avatar: '👩🏾',
      lastMessage: 'Je suis devant l\'immeuble, pouvez-vous m\'appeler ?',
      time: '10:42',
      unreadCount: 2,
      isOnline: true,
      type: ChatFilter.clients,
      isPriority: true,
    ),
    Conversation(
      id: '2',
      name: 'Restaurant Le Gourmet',
      avatar: '🍽️',
      lastMessage: 'Le colis est prêt au comptoir, demandez à Paul',
      time: '10:15',
      unreadCount: 1,
      isOnline: true,
      type: ChatFilter.sellers,
      isPriority: true,
    ),
    Conversation(
      id: '3',
      name: 'Paul K. (Client)',
      avatar: '👨🏾‍🦱',
      lastMessage: 'Est-ce que vous pouvez venir plus tôt ?',
      time: '09:30',
      unreadCount: 1,
      isOnline: false,
      type: ChatFilter.clients,
    ),
    Conversation(
      id: '4',
      name: 'Support Delivo',
      avatar: '🎧',
      lastMessage: 'Votre demande de retrait a été traitée ✓',
      time: '08:50',
      unreadCount: 0,
      isOnline: true,
      type: ChatFilter.support,
    ),
    Conversation(
      id: '5',
      name: 'Boutique Prestige',
      avatar: '🛍️',
      lastMessage: 'Merci pour votre rapidité hier !',
      time: 'Hier',
      unreadCount: 0,
      isOnline: false,
      type: ChatFilter.sellers,
    ),
    Conversation(
      id: '6',
      name: 'Sophie A. (Cliente)',
      avatar: '👩🏽',
      lastMessage: 'Photo reçue, tout est parfait 👍',
      time: 'Hier',
      unreadCount: 0,
      isOnline: false,
      type: ChatFilter.clients,
    ),
    Conversation(
      id: '7',
      name: 'Pharmacie Centrale',
      avatar: '💊',
      lastMessage: 'Les ordonnances sont prêtes',
      time: 'Lun.',
      unreadCount: 0,
      isOnline: true,
      type: ChatFilter.sellers,
    ),
  ];

  int get _totalUnread =>
      _conversations.fold(0, (sum, c) => sum + c.unreadCount);

  List<Conversation> get _filtered {
    var list = _conversations;
    if (_filter != ChatFilter.all) {
      list = list.where((c) => c.type == _filter).toList();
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
                          color: _Palette.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Vendeurs, clients et support',
                        style: TextStyle(
                            fontSize: 13, color: _Palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (_totalUnread > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _Palette.orange,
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

          // Recherche
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: _Palette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _Palette.stroke),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  const Icon(Icons.search_rounded,
                      color: _Palette.textSecondary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Rechercher…',
                        hintStyle: TextStyle(
                            fontSize: 13, color: _Palette.textSecondary),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Filtres
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _FilterButton(
                  label: 'Tous',
                  value: ChatFilter.all,
                  current: _filter,
                  onTap: (v) => setState(() => _filter = v),
                ),
                _FilterButton(
                  label: '🛍️ Vendeurs',
                  value: ChatFilter.sellers,
                  current: _filter,
                  onTap: (v) => setState(() => _filter = v),
                ),
                _FilterButton(
                  label: '👤 Clients',
                  value: ChatFilter.clients,
                  current: _filter,
                  onTap: (v) => setState(() => _filter = v),
                ),
                _FilterButton(
                  label: '🎧 Support',
                  value: ChatFilter.support,
                  current: _filter,
                  onTap: (v) => setState(() => _filter = v),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Liste
          Expanded(
            child: _filtered.isEmpty
                ? const _EmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: _filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) =>
                        _ConversationRow(conversation: _filtered[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final String label;
  final ChatFilter value;
  final ChatFilter current;
  final ValueChanged<ChatFilter> onTap;

  const _FilterButton({
    required this.label,
    required this.value,
    required this.current,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = current == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => onTap(value),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: active ? _Palette.black : _Palette.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? _Palette.black : _Palette.stroke,
            ),
            boxShadow: active ? null : _Palette.cardShadow,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : _Palette.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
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
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: conversation.isPriority
                ? _Palette.orange.withOpacity(0.05)
                : _Palette.card,
            borderRadius: BorderRadius.circular(18),
            border: conversation.isPriority
                ? Border.all(color: _Palette.orange.withOpacity(0.3))
                : null,
            boxShadow: _Palette.cardShadow,
          ),
          child: Row(
            children: [
              // Avatar + online dot
              Stack(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _Palette.orangeSoft,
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
                          color: _Palette.green,
                          shape: BoxShape.circle,
                          border: Border.all(color: _Palette.card, width: 2),
                        ),
                      ),
                    ),
                  if (conversation.isPriority)
                    Positioned(
                      left: -2,
                      top: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          shape: BoxShape.circle,
                          border: Border.all(color: _Palette.card, width: 2),
                        ),
                        child: const Icon(Icons.priority_high_rounded,
                            color: Colors.white, size: 10),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: hasUnread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: _Palette.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          conversation.time,
                          style: TextStyle(
                            fontSize: 11,
                            color: hasUnread
                                ? _Palette.orange
                                : _Palette.textSecondary,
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
                                  ? _Palette.textPrimary
                                  : _Palette.textSecondary,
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
                              color: _Palette.orange,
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
            decoration: BoxDecoration(
              color: _Palette.orangeSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.chat_bubble_outline_rounded,
                color: _Palette.orange, size: 36),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aucun message',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _Palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Vos conversations apparaîtront ici',
            style: TextStyle(fontSize: 12.5, color: _Palette.textSecondary),
          ),
        ],
      ),
    );
  }
}