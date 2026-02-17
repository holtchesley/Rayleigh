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

  /// URI of the post that should remain at the top after a refresh.
  String? _anchorUri;
  final _anchorKey = GlobalKey();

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

  Future<void> _onRefresh() async {
    final currentSlices = ref.read(timelineProvider).value?.slices;
    final firstUri =
        currentSlices?.firstOrNull?.feedViewPost.post.uri.toString();

    final prepended =
        await ref.read(timelineProvider.notifier).refreshAndPrepend();

    if (prepended > 0 && firstUri != null && mounted) {
      // Tag the old first post so the builder gives it _anchorKey.
      setState(() => _anchorUri = firstUri);

      // Frame 1: rebuild happens, _anchorKey is assigned to the widget.
      // But the item might be off-screen if many posts were prepended,
      // so first do a rough jump to get it into the viewport.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients || !mounted) return;

        // If the anchor item is already built, scroll directly to it.
        final ctx = _anchorKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx, alignment: 0.0);
          _clearAnchor();
          return;
        }

        // Otherwise, do an estimated jump to bring it into the viewport,
        // then fine-tune in the next frame.
        _scrollController.jumpTo(prepended * 200.0);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx2 = _anchorKey.currentContext;
          if (ctx2 != null) {
            Scrollable.ensureVisible(ctx2, alignment: 0.0);
          }
          _clearAnchor();
        });
      });
    }
  }

  void _clearAnchor() {
    if (mounted) setState(() => _anchorUri = null);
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
        data: (timeline) => RefreshIndicator(
          onRefresh: () => _onRefresh(),
          child: ListView.builder(
            controller: _scrollController,
            itemCount: timeline.slices.length + (timeline.isLoadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == timeline.slices.length) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final slice = timeline.slices[index];
              final feedViewPost = slice.feedViewPost;
              final mainPost = feedViewPost.post;
              final isAnchor = _anchorUri != null &&
                  mainPost.uri.toString() == _anchorUri;
              final hasParents = slice.posts.length > 1;

              return Column(
                key: isAnchor
                    ? _anchorKey
                    : ValueKey(mainPost.uri.toString()),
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
                            const SizedBox(width: 14), // align with reply line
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
            },
          ),
        ),
      )),
        ],
      ),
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
