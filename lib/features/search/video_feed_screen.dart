import 'package:atproto/com_atproto_repo_strongref.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/features/post_thread/post_thread_screen.dart';
import 'package:rayleigh/features/profile/profile_screen.dart';
import 'package:video_player/video_player.dart';

import 'providers/trending_videos_provider.dart';

/// Full-screen vertical-swipe video feed (TikTok-style).
class VideoFeedScreen extends ConsumerStatefulWidget {
  const VideoFeedScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  ConsumerState<VideoFeedScreen> createState() => _VideoFeedScreenState();
}

class _VideoFeedScreenState extends ConsumerState<VideoFeedScreen> {
  late PageController _pageController;
  int _currentIndex = 0;
  final Map<int, VideoPlayerController> _controllers = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onPageChanged(int index, List<FeedViewPost> videos) {
    // Pause old video.
    _controllers[_currentIndex]?.pause();
    setState(() => _currentIndex = index);
    // Play new video.
    _ensureController(index, videos);
  }

  void _ensureController(int index, List<FeedViewPost> videos) {
    if (index >= videos.length) return;
    final post = videos[index];
    final embed = post.post.embed;
    if (embed == null || !embed.isEmbedVideoView) return;
    final videoView = embed.embedVideoView!;

    if (_controllers.containsKey(index)) {
      _controllers[index]!.play();
      return;
    }

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(videoView.playlist),
    );
    _controllers[index] = controller;
    controller.initialize().then((_) {
      if (mounted && _currentIndex == index) {
        controller
          ..setLooping(true)
          ..setVolume(1.0)
          ..play();
        setState(() {});
      }
    });

    // Pre-dispose controllers far from current.
    final toRemove = <int>[];
    for (final key in _controllers.keys) {
      if ((key - index).abs() > 2) {
        toRemove.add(key);
      }
    }
    for (final key in toRemove) {
      _controllers[key]?.dispose();
      _controllers.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final videosAsync = ref.watch(trendingVideosProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('Videos', style: TextStyle(color: Colors.white)),
      ),
      body: videosAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text('Error: $e', style: const TextStyle(color: Colors.white)),
        ),
        data: (videos) {
          if (videos.isEmpty) {
            return const Center(
              child: Text('No videos found',
                  style: TextStyle(color: Colors.white70)),
            );
          }

          // Ensure first video starts playing.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_controllers.isEmpty) {
              _ensureController(_currentIndex, videos);
            }
          });

          return PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: videos.length,
            onPageChanged: (i) => _onPageChanged(i, videos),
            itemBuilder: (context, index) {
              return _VideoPage(
                feedViewPost: videos[index],
                controller: _controllers[index],
                onTapProfile: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProfileScreen(
                        actor: videos[index].post.author.did),
                  ));
                },
                onTapComments: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        PostThreadScreen(uri: videos[index].post.uri),
                  ));
                },
                onTapLike: () => _toggleLike(videos[index]),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _toggleLike(FeedViewPost fvp) async {
    HapticFeedback.mediumImpact();
    try {
      final bsky = ref.read(blueskyProvider);
      final post = fvp.post;
      if (post.viewer?.like != null) {
        await bsky.feed.like.delete(rkey: post.viewer!.like!.rkey);
      } else {
        await bsky.feed.like.create(
          subject: RepoStrongRef(uri: post.uri, cid: post.cid),
        );
      }
      ref.invalidate(trendingVideosProvider);
    } catch (_) {}
  }
}

class _VideoPage extends StatelessWidget {
  const _VideoPage({
    required this.feedViewPost,
    required this.controller,
    required this.onTapProfile,
    required this.onTapComments,
    required this.onTapLike,
  });

  final FeedViewPost feedViewPost;
  final VideoPlayerController? controller;
  final VoidCallback onTapProfile;
  final VoidCallback onTapComments;
  final VoidCallback onTapLike;

  @override
  Widget build(BuildContext context) {
    final post = feedViewPost.post;
    final embed = post.embed;
    final videoView =
        embed != null && embed.isEmbedVideoView ? embed.embedVideoView! : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Video player or thumbnail.
        if (controller != null && controller!.value.isInitialized)
          Center(
            child: AspectRatio(
              aspectRatio: controller!.value.aspectRatio,
              child: VideoPlayer(controller!),
            ),
          )
        else if (videoView?.thumbnail != null)
          CachedNetworkImage(
            imageUrl: videoView!.thumbnail!,
            fit: BoxFit.cover,
          )
        else
          const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),

        // Gradient overlay at bottom.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 200,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
          ),
        ),

        // Right side action buttons.
        Positioned(
          right: AlfTokens.spaceMd,
          bottom: 120,
          child: Column(
            children: [
              _ActionButton(
                icon: post.viewer?.like != null
                    ? Icons.favorite
                    : Icons.favorite_border,
                label: '${post.likeCount ?? 0}',
                color: post.viewer?.like != null
                    ? AlfColors.like
                    : Colors.white,
                onTap: onTapLike,
              ),
              const SizedBox(height: AlfTokens.spaceLg),
              _ActionButton(
                icon: Icons.comment_outlined,
                label: '${post.replyCount ?? 0}',
                color: Colors.white,
                onTap: onTapComments,
              ),
              const SizedBox(height: AlfTokens.spaceLg),
              _ActionButton(
                icon: Icons.repeat,
                label: '${post.repostCount ?? 0}',
                color: Colors.white,
                onTap: () {},
              ),
            ],
          ),
        ),

        // Bottom info: author + text.
        Positioned(
          left: AlfTokens.spaceLg,
          right: 72,
          bottom: MediaQuery.of(context).padding.bottom + AlfTokens.spaceLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onTapProfile,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundImage: post.author.avatar != null
                          ? CachedNetworkImageProvider(post.author.avatar!)
                          : null,
                      child: post.author.avatar == null
                          ? const Icon(Icons.person, size: 16)
                          : null,
                    ),
                    const SizedBox(width: AlfTokens.spaceSm),
                    Expanded(
                      child: Text(
                        post.author.displayName ?? post.author.handle,
                        style: AlfTypography.textSmBold
                            .copyWith(color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if ((post.record['text'] as String?)?.isNotEmpty ?? false) ...[
                const SizedBox(height: AlfTokens.spaceSm),
                Text(
                  post.record['text'] as String,
                  style: AlfTypography.textSm.copyWith(color: Colors.white70),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 2),
          Text(
            label,
            style: AlfTypography.textXs.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}
