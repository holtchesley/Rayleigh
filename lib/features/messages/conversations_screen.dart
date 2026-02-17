import 'package:bluesky/chat_bsky_convo_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';

import 'chat_screen.dart';
import 'dm_settings_screen.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen>
    with SingleTickerProviderStateMixin {
  List<ConvoView> _convos = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  late TabController _tabController;

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _scrollController.addListener(_onScroll);
    _load();
  }

  List<ConvoView> get _acceptedConvos => _convos
      .where((c) =>
          c.status == null ||
          c.status?.knownValue == KnownConvoViewStatus.accepted)
      .toList();

  List<ConvoView> get _requestConvos => _convos
      .where(
          (c) => c.status?.knownValue == KnownConvoViewStatus.request)
      .toList();

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final chat = ref.read(blueskyChatProvider);
      final resp = await chat.convo.listConvos(limit: 50);
      if (mounted) {
        setState(() {
          _convos = resp.data.convos;
          _cursor = resp.data.cursor;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final chat = ref.read(blueskyChatProvider);
      final resp = await chat.convo.listConvos(limit: 50, cursor: _cursor);
      if (mounted) {
        setState(() {
          _convos = [..._convos, ...resp.data.convos];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _acceptConvo(ConvoView convo) async {
    try {
      final chat = ref.read(blueskyChatProvider);
      await chat.convo.acceptConvo(convoId: convo.id);
      _load(); // Refresh.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to accept: $e')),
        );
      }
    }
  }

  Future<void> _declineConvo(ConvoView convo) async {
    try {
      final chat = ref.read(blueskyChatProvider);
      await chat.convo.leaveConvo(convoId: convo.id);
      setState(() => _convos.remove(convo));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to decline: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final requests = _requestConvos;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const DmSettingsScreen(),
            )),
          ),
        ],
        bottom: requests.isNotEmpty
            ? TabBar(
                controller: _tabController,
                tabs: [
                  const Tab(text: 'Chats'),
                  Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Requests'),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primary500,
                            borderRadius:
                                BorderRadius.circular(AlfTokens.radiusFull),
                          ),
                          child: Text(
                            '${requests.length}',
                            style: AlfTypography.textXs
                                .copyWith(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : null,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : requests.isNotEmpty
              ? TabBarView(
                  controller: _tabController,
                  children: [
                    _buildConvoList(_acceptedConvos, palette, isRequests: false),
                    _buildConvoList(requests, palette, isRequests: true),
                  ],
                )
              : _buildConvoList(_acceptedConvos, palette, isRequests: false),
    );
  }

  Widget _buildConvoList(List<ConvoView> convos, AppPalette palette,
      {required bool isRequests}) {
    if (convos.isEmpty) {
      return Center(
        child: Text(
          isRequests ? 'No message requests' : 'No conversations yet',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: isRequests ? null : _scrollController,
        itemCount: convos.length + (_loadingMore && !isRequests ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == convos.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final convo = convos[index];
          return _ConvoItem(
            convo: convo,
            myDid: ref.read(sessionProvider).value!.did,
            isRequest: isRequests,
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ChatScreen(convoId: convo.id),
              ));
              _load();
            },
            onAccept: isRequests ? () => _acceptConvo(convo) : null,
            onDecline: isRequests ? () => _declineConvo(convo) : null,
          );
        },
      ),
    );
  }
}

class _ConvoItem extends StatelessWidget {
  const _ConvoItem({
    required this.convo,
    required this.myDid,
    this.isRequest = false,
    this.onTap,
    this.onAccept,
    this.onDecline,
  });

  final ConvoView convo;
  final String myDid;
  final bool isRequest;
  final VoidCallback? onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    // Get the other member(s) — exclude self.
    final otherMembers =
        convo.members.where((m) => m.did != myDid).toList();
    final displayName = otherMembers.isNotEmpty
        ? (otherMembers.first.displayName ?? otherMembers.first.handle)
        : 'Unknown';
    final avatar = otherMembers.isNotEmpty ? otherMembers.first.avatar : null;

    // Last message preview.
    String lastMessageText = '';
    DateTime? lastMessageTime;
    if (convo.lastMessage != null && convo.lastMessage!.isMessageView) {
      final msg = convo.lastMessage!.messageView!;
      lastMessageText = msg.text;
      lastMessageTime = msg.sentAt;
    }

    final hasUnread = convo.unreadCount > 0;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: hasUnread ? palette.unreadNotifBg : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceMd,
        ),
        child: Row(
          children: [
            // Avatar
            CircleAvatar(
              radius: 24,
              backgroundImage: avatar != null
                  ? CachedNetworkImageProvider(avatar)
                  : null,
              child: avatar == null ? const Icon(Icons.person) : null,
            ),
            const SizedBox(width: AlfTokens.spaceMd),
            // Name + last message
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          displayName,
                          style: (hasUnread
                                  ? AlfTypography.textSmBold
                                  : AlfTypography.textSm)
                              .copyWith(color: palette.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (lastMessageTime != null)
                        Text(
                          timeElapsed(lastMessageTime),
                          style: AlfTypography.textXs.copyWith(
                            color: hasUnread
                                ? palette.primary500
                                : palette.textLight,
                          ),
                        ),
                    ],
                  ),
                  if (lastMessageText.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        lastMessageText,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textLight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            // Accept/Decline for requests, unread badge for normal convos
            if (isRequest)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.close, color: palette.textLight),
                    onPressed: onDecline,
                    tooltip: 'Decline',
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    icon: Icon(Icons.check, color: palette.primary500),
                    onPressed: onAccept,
                    tooltip: 'Accept',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              )
            else if (hasUnread)
              Padding(
                padding: const EdgeInsets.only(left: AlfTokens.spaceSm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primary500,
                    borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
                  ),
                  child: Text(
                    convo.unreadCount.toString(),
                    style: AlfTypography.textXs.copyWith(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
