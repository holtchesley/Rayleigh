import 'package:bluesky/app_bsky_embed_record.dart';
import 'package:bluesky/chat_bsky_convo_defs.dart';
import 'package:bluesky/chat_bsky_convo_getmessages.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/post_thread/post_thread_screen.dart';
import 'package:rayleigh/features/settings/moderation/report_flow_screen.dart';

import '../profile/profile_screen.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.convoId});

  final String convoId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  ConvoView? _convo;
  List<_ChatMessage> _messages = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  bool _sending = false;
  bool _muted = false;
  late String _myDid;

  @override
  void initState() {
    super.initState();
    _myDid = ref.read(sessionProvider).value!.did;
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    // Load more when scrolling near the top (older messages).
    if (_scrollController.position.pixels <=
        _scrollController.position.minScrollExtent + 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final chat = ref.read(blueskyChatProvider);

      // Fetch convo details and messages in parallel.
      final convoFuture = chat.convo.getConvo(convoId: widget.convoId);
      final msgFuture =
          chat.convo.getMessages(convoId: widget.convoId, limit: 50);

      final convoResp = await convoFuture;
      final msgResp = await msgFuture;

      if (mounted) {
        setState(() {
          _convo = convoResp.data.convo;
          _muted = convoResp.data.convo.muted;
          _messages = _parseMessages(msgResp.data.messages);
          _cursor = msgResp.data.cursor;
          _loading = false;
        });

        // Mark as read.
        chat.convo.updateRead(convoId: widget.convoId);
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
      final resp = await chat.convo.getMessages(
        convoId: widget.convoId,
        limit: 50,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _messages = [..._messages, ..._parseMessages(resp.data.messages)];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  List<_ChatMessage> _parseMessages(List<UConvoGetMessagesMessages> raw) {
    final result = <_ChatMessage>[];
    for (final msg in raw) {
      if (msg.isMessageView) {
        final m = msg.messageView!;
        result.add(_ChatMessage(
          id: m.id,
          text: m.text,
          senderDid: m.sender.did,
          sentAt: m.sentAt,
          embed: m.embed,
        ));
      }
    }
    return result;
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    HapticFeedback.mediumImpact();
    setState(() => _sending = true);
    _controller.clear();

    try {
      final chat = ref.read(blueskyChatProvider);
      final resp = await chat.convo.sendMessage(
        convoId: widget.convoId,
        message: MessageInput(text: text),
      );
      if (mounted) {
        setState(() {
          _messages.insert(
            0,
            _ChatMessage(
              id: resp.data.id,
              text: resp.data.text,
              senderDid: resp.data.sender.did,
              sentAt: resp.data.sentAt,
            ),
          );
          _sending = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e')),
        );
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _leaveConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave conversation'),
        content: const Text(
          'Are you sure you want to leave this conversation? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final chat = ref.read(blueskyChatProvider);
      await chat.convo.leaveConvo(convoId: widget.convoId);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to leave: $e')),
        );
      }
    }
  }

  Future<void> _toggleMuteConversation() async {
    try {
      final chat = ref.read(blueskyChatProvider);
      if (_muted) {
        await chat.convo.unmuteConvo(convoId: widget.convoId);
      } else {
        await chat.convo.muteConvo(convoId: widget.convoId);
      }
      setState(() => _muted = !_muted);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_muted ? 'Conversation muted' : 'Conversation unmuted'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  void _reportConversation() {
    final otherMembers =
        _convo?.members.where((m) => m.did != _myDid).toList() ?? [];
    if (otherMembers.isEmpty) return;

    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReportFlowScreen(
        subjectUri: otherMembers.first.did,
        subjectDid: otherMembers.first.did,
      ),
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    // Determine the other member for the app bar title.
    final otherMembers =
        _convo?.members.where((m) => m.did != _myDid).toList() ?? [];
    final otherName = otherMembers.isNotEmpty
        ? (otherMembers.first.displayName ?? otherMembers.first.handle)
        : 'Chat';
    final otherAvatar =
        otherMembers.isNotEmpty ? otherMembers.first.avatar : null;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'mute') _toggleMuteConversation();
              if (value == 'report') _reportConversation();
              if (value == 'leave') _leaveConversation();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'mute',
                child: Row(
                  children: [
                    Icon(_muted ? Icons.volume_up : Icons.volume_off_outlined,
                        size: 18),
                    const SizedBox(width: 8),
                    Text(_muted ? 'Unmute' : 'Mute'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Report'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'leave',
                child: Row(
                  children: [
                    Icon(Icons.exit_to_app, size: 18, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Leave conversation',
                        style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
        title: GestureDetector(
          onTap: otherMembers.isNotEmpty
              ? () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        ProfileScreen(actor: otherMembers.first.did),
                  ));
                }
              : null,
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundImage: otherAvatar != null
                    ? CachedNetworkImageProvider(otherAvatar)
                    : null,
                child:
                    otherAvatar == null ? const Icon(Icons.person, size: 16) : null,
              ),
              const SizedBox(width: AlfTokens.spaceSm),
              Expanded(
                child: Text(
                  otherName,
                  style: AlfTypography.textSmBold.copyWith(color: palette.text),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // Blocked-by-list banner
          if (_convo != null &&
              _convo!.members.any(
                (m) => m.did != _myDid && m.viewer?.blockingByList != null,
              ))
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AlfTokens.spaceLg,
                vertical: AlfTokens.spaceSm,
              ),
              color: AlfColors.red3.withAlpha(25),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AlfColors.red3),
                  const SizedBox(width: AlfTokens.spaceSm),
                  Expanded(
                    child: Text(
                      'This user is blocked via a moderation list',
                      style: AlfTypography.textSm
                          .copyWith(color: AlfColors.red3),
                    ),
                  ),
                ],
              ),
            ),
          // Messages list
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Text(
                          'No messages yet',
                          style: AlfTypography.textMd
                              .copyWith(color: palette.textLight),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AlfTokens.spaceLg,
                          vertical: AlfTokens.spaceSm,
                        ),
                        itemCount: _messages.length + (_loadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _messages.length) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child:
                                  Center(child: CircularProgressIndicator()),
                            );
                          }
                          final msg = _messages[index];
                          final isMine = msg.senderDid == _myDid;
                          return _MessageBubble(
                            message: msg,
                            isMine: isMine,
                            palette: palette,
                          );
                        },
                      ),
          ),
          // Input bar
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.border)),
              color: palette.background,
            ),
            padding: EdgeInsets.only(
              left: AlfTokens.spaceLg,
              right: AlfTokens.spaceSm,
              top: AlfTokens.spaceSm,
              bottom: MediaQuery.of(context).padding.bottom + AlfTokens.spaceSm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLines: 4,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style:
                        AlfTypography.textSm.copyWith(color: palette.text),
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
                      hintStyle: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusLg),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusLg),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusLg),
                        borderSide: BorderSide(color: palette.primary500),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceMd,
                        vertical: AlfTokens.spaceSm,
                      ),
                      filled: true,
                      fillColor: palette.backgroundLight,
                    ),
                  ),
                ),
                const SizedBox(width: AlfTokens.spaceSm),
                IconButton(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.send, color: AlfColors.brandBlue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.id,
    required this.text,
    required this.senderDid,
    required this.sentAt,
    this.embed,
  });

  final String id;
  final String text;
  final String senderDid;
  final DateTime sentAt;
  final UMessageViewEmbed? embed;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.palette,
  });

  final _ChatMessage message;
  final bool isMine;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: AlfTokens.spaceXs),
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceMd,
          vertical: AlfTokens.spaceSm,
        ),
        decoration: BoxDecoration(
          color: isMine ? AlfColors.brandBlue : palette.backgroundLight,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AlfTokens.radiusLg),
            topRight: const Radius.circular(AlfTokens.radiusLg),
            bottomLeft: isMine
                ? const Radius.circular(AlfTokens.radiusLg)
                : const Radius.circular(AlfTokens.radiusXs),
            bottomRight: isMine
                ? const Radius.circular(AlfTokens.radiusXs)
                : const Radius.circular(AlfTokens.radiusLg),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.embed != null) ...[
              _buildEmbed(context),
              const SizedBox(height: AlfTokens.spaceXs),
            ],
            if (message.text.isNotEmpty)
              Text(
                message.text,
                style: AlfTypography.textSm.copyWith(
                  color: isMine ? Colors.white : palette.text,
                ),
              ),
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                _formatTime(message.sentAt),
                style: AlfTypography.textXs.copyWith(
                  color: isMine
                      ? Colors.white.withAlpha(178)
                      : palette.textVeryLight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmbed(BuildContext context) {
    final embed = message.embed!;
    if (embed.isEmbedRecordView) {
      final recordView = embed.embedRecordView!;
      final record = recordView.record;
      if (record.isEmbedRecordViewRecord) {
        return _buildQuotedPost(context, record.embedRecordViewRecord!);
      }
      if (record.isEmbedRecordViewNotFound) {
        return _embedCard(
          context,
          child: Text(
            'Post not found',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
        );
      }
      if (record.isEmbedRecordViewBlocked) {
        return _embedCard(
          context,
          child: Text(
            'Post from blocked user',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
        );
      }
    }
    return const SizedBox.shrink();
  }

  Widget _buildQuotedPost(BuildContext context, EmbedRecordViewRecord post) {
    final postText =
        (post.value['text'] as String?) ?? '';

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PostThreadScreen(uri: post.uri),
        ));
      },
      child: _embedCard(
        context,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (post.author.avatar != null) ...[
                  CircleAvatar(
                    radius: 10,
                    backgroundImage:
                        CachedNetworkImageProvider(post.author.avatar!),
                  ),
                  const SizedBox(width: AlfTokens.spaceXs),
                ],
                Expanded(
                  child: Text(
                    post.author.displayName ?? post.author.handle,
                    style: AlfTypography.textXsBold
                        .copyWith(color: palette.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (postText.isNotEmpty) ...[
              const SizedBox(height: AlfTokens.spaceXs),
              Text(
                postText,
                style: AlfTypography.textXs.copyWith(color: palette.text),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _embedCard(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AlfTokens.spaceSm),
      decoration: BoxDecoration(
        color: isMine
            ? Colors.white.withAlpha(30)
            : palette.background,
        borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
        border: isMine ? null : Border.all(color: palette.border),
      ),
      child: child,
    );
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour}:${local.minute.toString().padLeft(2, '0')}';
  }
}
