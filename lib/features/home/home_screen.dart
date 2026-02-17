import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/alf_colors.dart';
import '../../core/theme/alf_theme.dart';
import '../../core/theme/alf_tokens.dart';
import '../../core/theme/alf_typography.dart';
import '../../shared/providers/account_labels_provider.dart';
import '../../shared/widgets/post_feed_item.dart';
import '../compose/compose_screen.dart';
import '../post_thread/post_thread_screen.dart';
import '../profile/profile_screen.dart';
import 'providers/timeline_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(timelineProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timelineAsync = ref.watch(timelineProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AlfColors.brandBlue,
        foregroundColor: AlfColors.white,
        onPressed: () async {
          final posted = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const ComposeScreen()),
          );
          if (posted == true) {
            ref.read(timelineProvider.notifier).refresh();
          }
        },
        child: const Icon(Icons.edit),
      ),
      body: Column(
        children: [
          _AccountLabelsBanner(),
          Expanded(child: timelineAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Error: $e'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.read(timelineProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (timeline) {
          const centerKey = ValueKey('feed-center');
          final centerIndex = timeline.centerIndex;
          final centerCount = timeline.slices.length - centerIndex;

          return RefreshIndicator(
            onRefresh: () async {
              await ref.read(timelineProvider.notifier).refreshAndPrepend();
            },
            child: CustomScrollView(
              center: centerKey,
              controller: _scrollController,
              slivers: [
                // Prepended items (above center, visible by scrolling up).
                // Laid out from center upward: index 0 is closest to center
                // (oldest new item), index N-1 is farthest (newest item).
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final sliceIndex = centerIndex - 1 - index;
                      return _buildSliceWidget(
                          context, timeline.slices[sliceIndex]);
                    },
                    childCount: centerIndex,
                  ),
                ),
                // Main feed (at and below scroll offset 0).
                SliverList(
                  key: centerKey,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final sliceIndex = centerIndex + index;
                      if (sliceIndex >= timeline.slices.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return _buildSliceWidget(
                          context, timeline.slices[sliceIndex]);
                    },
                    childCount:
                        centerCount + (timeline.isLoadingMore ? 1 : 0),
                  ),
                ),
              ],
            ),
          );
        },
      )),
        ],
      ),
    );
  }

  Widget _buildSliceWidget(BuildContext context, FeedSlice slice) {
    final feedViewPost = slice.feedViewPost;
    final mainPost = feedViewPost.post;
    final hasParents = slice.posts.length > 1;

    return Column(
      key: ValueKey(mainPost.uri.toString()),
      children: [
        // Parent context posts (all except the last item).
        for (var i = 0; i < slice.posts.length - 1; i++) ...[
          // Incomplete thread gap indicator.
          if (i == 1 && slice.isIncompleteThread)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlfTokens.spaceLg,
              ),
              child: Row(
                children: [
                  // Center within the 42px avatar column.
                  const SizedBox(width: 20),
                  Container(
                    width: 2,
                    height: 16,
                    color: AppPaletteProvider.of(context).replyLine,
                  ),
                ],
              ),
            ),
          ParentContextPost(
            post: slice.posts[i],
            showTopLine: i > 0,
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PostThreadScreen(
                  uri: slice.posts[i].uri,
                ),
              ));
            },
          ),
        ],
        // Main post.
        PostFeedItem(
          feedViewPost: feedViewPost,
          hideReplyIndicator: hasParents,
          showParentReplyLine: hasParents,
          onTapPost: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  PostThreadScreen(uri: mainPost.uri),
            ));
          },
          onTapAuthor: () {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  ProfileScreen(actor: mainPost.author.did),
            ));
          },
        ),
      ],
    );
  }
}

class _AccountLabelsBanner extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labelsAsync = ref.watch(accountLabelsProvider);
    final palette = AppPaletteProvider.of(context);

    return labelsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (labels) {
        // Filter out negation labels and system labels.
        final activeLabels = labels.where((l) => l.neg != true).toList();
        if (activeLabels.isEmpty) return const SizedBox.shrink();

        final labelNames = activeLabels.map((l) => l.val).join(', ');
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AlfTokens.spaceLg,
            vertical: AlfTokens.spaceSm,
          ),
          color: AlfColors.red3.withAlpha(30),
          child: Row(
            children: [
              Icon(Icons.warning_amber, size: 18, color: AlfColors.red3),
              const SizedBox(width: AlfTokens.spaceSm),
              Expanded(
                child: Text(
                  'Your account has labels: $labelNames',
                  style: AlfTypography.textXs
                      .copyWith(color: palette.text),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
