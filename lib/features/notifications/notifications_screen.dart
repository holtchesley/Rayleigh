import 'package:bluesky/app_bsky_notification_listnotifications.dart' as notif;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';

import '../post_thread/post_thread_screen.dart';
import '../profile/profile_screen.dart';
import 'providers/unread_count_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: palette.text,
          unselectedLabelColor: palette.textLight,
          indicatorColor: AlfColors.brandBlue,
          labelStyle: AlfTypography.textSmBold,
          unselectedLabelStyle: AlfTypography.textSm,
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Mentions'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _NotificationsTab(),
          _NotificationsTab(mentionsOnly: true),
        ],
      ),
    );
  }
}

class _NotificationsTab extends ConsumerStatefulWidget {
  const _NotificationsTab({this.mentionsOnly = false});
  final bool mentionsOnly;

  @override
  ConsumerState<_NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends ConsumerState<_NotificationsTab>
    with AutomaticKeepAliveClientMixin {
  List<notif.Notification> _notifications = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  DateTime? _seenAt;

  final _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final reasons = widget.mentionsOnly ? ['mention'] : null;
      final resp = await bsky.notification.listNotifications(
        limit: 50,
        reasons: reasons,
      );
      if (mounted) {
        setState(() {
          _notifications = resp.data.notifications;
          _cursor = resp.data.cursor;
          _seenAt = resp.data.seenAt;
          _loading = false;
        });
        _markSeen();
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final reasons = widget.mentionsOnly ? ['mention'] : null;
      final resp = await bsky.notification.listNotifications(
        limit: 50,
        cursor: _cursor,
        reasons: reasons,
      );
      if (mounted) {
        setState(() {
          _notifications = [..._notifications, ...resp.data.notifications];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _markSeen() async {
    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.notification.updateSeen(seenAt: DateTime.now());
      ref.invalidate(unreadNotificationCountProvider);
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = AppPaletteProvider.of(context);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_notifications.isEmpty) {
      return Center(
        child: Text(
          'No notifications yet',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _notifications.length + (_loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _notifications.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final n = _notifications[index];
          return _NotificationItem(
            notification: n,
            palette: palette,
            isUnread: _seenAt != null && n.indexedAt.isAfter(_seenAt!),
          );
        },
      ),
    );
  }
}

class _NotificationItem extends StatelessWidget {
  const _NotificationItem({
    required this.notification,
    required this.palette,
    required this.isUnread,
  });

  final notif.Notification notification;
  final AppPalette palette;
  final bool isUnread;

  @override
  Widget build(BuildContext context) {
    final reason = notification.reason;
    final author = notification.author;

    return InkWell(
      onTap: () => _onTap(context),
      child: Container(
        color: isUnread ? palette.backgroundLight : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: AlfTokens.spaceSm),
              child: _reasonIcon(reason),
            ),
            GestureDetector(
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ProfileScreen(actor: author.did),
                ));
              },
              child: CircleAvatar(
                radius: 18,
                backgroundImage: author.avatar != null
                    ? CachedNetworkImageProvider(author.avatar!)
                    : null,
                child: author.avatar == null
                    ? const Icon(Icons.person, size: 18)
                    : null,
              ),
            ),
            const SizedBox(width: AlfTokens.spaceSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: author.displayName ?? author.handle,
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                        ),
                        TextSpan(
                          text: ' ${_reasonText(reason)}',
                          style: AlfTypography.textSm
                              .copyWith(color: palette.textLight),
                        ),
                      ],
                    ),
                  ),
                  if (_hasSubjectText(reason))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        _getRecordText(),
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textLight),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      timeElapsed(notification.indexedAt),
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textVeryLight),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onTap(BuildContext context) {
    final reason = notification.reason;
    if (reason.isKnownValue) {
      final known = reason.knownValue;
      if (known == notif.KnownNotificationReason.reply ||
          known == notif.KnownNotificationReason.quote ||
          known == notif.KnownNotificationReason.mention) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PostThreadScreen(uri: notification.uri),
        ));
        return;
      }
      if ((known == notif.KnownNotificationReason.like ||
              known == notif.KnownNotificationReason.repost) &&
          notification.reasonSubject != null) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              PostThreadScreen(uri: notification.reasonSubject!),
        ));
        return;
      }
      if (known == notif.KnownNotificationReason.follow) {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              ProfileScreen(actor: notification.author.did),
        ));
        return;
      }
    }
  }

  Widget _reasonIcon(notif.NotificationReason reason) {
    if (!reason.isKnownValue) {
      return Icon(Icons.notifications, size: 18, color: palette.textLight);
    }
    return switch (reason.knownValue!) {
      notif.KnownNotificationReason.like =>
        const Icon(Icons.favorite, size: 18, color: AlfColors.like),
      notif.KnownNotificationReason.repost =>
        const Icon(Icons.repeat, size: 18, color: AlfColors.lightPositive500),
      notif.KnownNotificationReason.follow =>
        Icon(Icons.person_add, size: 18, color: AlfColors.brandBlue),
      notif.KnownNotificationReason.mention =>
        Icon(Icons.alternate_email, size: 18, color: AlfColors.brandBlue),
      notif.KnownNotificationReason.reply =>
        Icon(Icons.chat_bubble, size: 18, color: AlfColors.brandBlue),
      notif.KnownNotificationReason.quote =>
        Icon(Icons.format_quote, size: 18, color: AlfColors.brandBlue),
      _ => Icon(Icons.notifications, size: 18, color: palette.textLight),
    };
  }

  String _reasonText(notif.NotificationReason reason) {
    if (!reason.isKnownValue) return 'interacted with your post';
    return switch (reason.knownValue!) {
      notif.KnownNotificationReason.like => 'liked your post',
      notif.KnownNotificationReason.repost => 'reposted your post',
      notif.KnownNotificationReason.follow => 'followed you',
      notif.KnownNotificationReason.mention => 'mentioned you',
      notif.KnownNotificationReason.reply => 'replied to your post',
      notif.KnownNotificationReason.quote => 'quoted your post',
      _ => 'interacted with your post',
    };
  }

  bool _hasSubjectText(notif.NotificationReason reason) {
    if (!reason.isKnownValue) return false;
    return reason.knownValue != notif.KnownNotificationReason.follow;
  }

  String _getRecordText() {
    final reason = notification.reason;
    if (reason.isKnownValue) {
      final known = reason.knownValue!;
      if (known == notif.KnownNotificationReason.reply ||
          known == notif.KnownNotificationReason.mention ||
          known == notif.KnownNotificationReason.quote) {
        return notification.record['text'] as String? ?? '';
      }
    }
    return '';
  }
}
