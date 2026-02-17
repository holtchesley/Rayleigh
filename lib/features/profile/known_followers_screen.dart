import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session/session_provider.dart';
import '../../core/theme/alf_colors.dart';
import '../../core/theme/alf_theme.dart';
import '../../core/theme/alf_tokens.dart';
import '../../core/theme/alf_typography.dart';
import 'profile_screen.dart';

/// Full-screen list of known followers (mutual followers between
/// the logged-in user and the profile being viewed).
class KnownFollowersScreen extends ConsumerStatefulWidget {
  const KnownFollowersScreen({super.key, required this.actor});

  /// DID of the profile whose known followers we're showing.
  final String actor;

  @override
  ConsumerState<KnownFollowersScreen> createState() =>
      _KnownFollowersScreenState();
}

class _KnownFollowersScreenState extends ConsumerState<KnownFollowersScreen> {
  List<ProfileView> _followers = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;

  /// Track follow state per DID: true = following, false = not following.
  final Map<String, bool> _followOverrides = {};

  final _scrollController = ScrollController();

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
      final resp = await bsky.graph.getKnownFollowers(
        actor: widget.actor,
        limit: 50,
      );
      if (mounted) {
        setState(() {
          _followers = resp.data.followers;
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
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.graph.getKnownFollowers(
        actor: widget.actor,
        limit: 50,
        cursor: _cursor,
      );
      if (mounted) {
        setState(() {
          _followers = [..._followers, ...resp.data.followers];
          _cursor = resp.data.cursor;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _toggleFollow(ProfileView profile) async {
    HapticFeedback.lightImpact();
    final wasFollowing =
        _followOverrides[profile.did] ?? profile.viewer?.hasFollowing == true;
    final existingFollowUri = profile.viewer?.following;

    setState(() => _followOverrides[profile.did] = !wasFollowing);

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasFollowing && existingFollowUri != null) {
        await bsky.graph.follow.delete(rkey: existingFollowUri.rkey);
      } else if (!wasFollowing) {
        await bsky.graph.follow.create(subject: profile.did);
      }
    } catch (_) {
      // Revert on failure.
      setState(() => _followOverrides[profile.did] = wasFollowing);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Known Followers')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _followers.isEmpty
              ? Center(
                  child: Text(
                    'No known followers',
                    style: AlfTypography.textMd
                        .copyWith(color: palette.textLight),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount: _followers.length + (_loadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _followers.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final profile = _followers[index];
                      final isFollowing = _followOverrides[profile.did] ??
                          profile.viewer?.hasFollowing == true;
                      return _KnownFollowerTile(
                        profile: profile,
                        isFollowing: isFollowing,
                        palette: palette,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProfileScreen(actor: profile.did),
                          ),
                        ),
                        onToggleFollow: () => _toggleFollow(profile),
                      );
                    },
                  ),
                ),
    );
  }
}

class _KnownFollowerTile extends StatelessWidget {
  const _KnownFollowerTile({
    required this.profile,
    required this.isFollowing,
    required this.palette,
    this.onTap,
    this.onToggleFollow,
  });

  final ProfileView profile;
  final bool isFollowing;
  final AppPalette palette;
  final VoidCallback? onTap;
  final VoidCallback? onToggleFollow;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundImage: profile.avatar != null
                  ? CachedNetworkImageProvider(profile.avatar!)
                  : null,
              child: profile.avatar == null
                  ? const Icon(Icons.person, size: 22)
                  : null,
            ),
            const SizedBox(width: AlfTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.displayName ?? profile.handle,
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '@${profile.handle}',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AlfTokens.spaceSm),
            if (isFollowing)
              OutlinedButton(
                onPressed: onToggleFollow,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: palette.border),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusFull),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlfTokens.spaceMd,
                  ),
                ),
                child: Text(
                  'Following',
                  style: AlfTypography.textXsBold
                      .copyWith(color: palette.text),
                ),
              )
            else
              FilledButton(
                onPressed: onToggleFollow,
                style: FilledButton.styleFrom(
                  backgroundColor: AlfColors.brandBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusFull),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlfTokens.spaceMd,
                  ),
                ),
                child: Text(
                  'Follow',
                  style: AlfTypography.textXsBold
                      .copyWith(color: AlfColors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
