import 'dart:async';

import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_unspecced_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

import '../hashtag/hashtag_feed_screen.dart';
import '../post_thread/post_thread_screen.dart';
import '../profile/profile_screen.dart';
import 'providers/search_history_provider.dart';
import 'providers/suggested_accounts_provider.dart';
import 'providers/trending_topics_provider.dart';
import 'providers/trending_videos_provider.dart';
import 'video_feed_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;

  // Typeahead state.
  List<ProfileViewBasic> _typeaheadResults = [];
  bool _showTypeahead = false;

  // Full search results.
  List<ProfileView> _actorResults = [];
  List<PostView> _postResults = [];
  bool _searching = false;
  String? _searchError;
  String _lastQuery = '';

  // Language filter.
  String? _searchLang;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() => _showTypeahead = _focusNode.hasFocus &&
          _controller.text.isNotEmpty &&
          _typeaheadResults.isNotEmpty);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _typeaheadResults = [];
        _showTypeahead = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _fetchTypeahead(query.trim());
    });
  }

  Future<void> _fetchTypeahead(String query) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.searchActorsTypeahead(q: query, limit: 8);
      if (mounted && _controller.text.trim() == query) {
        setState(() {
          _typeaheadResults = resp.data.actors;
          _showTypeahead = _focusNode.hasFocus && _typeaheadResults.isNotEmpty;
        });
      }
    } catch (_) {}
  }

  Future<void> _performSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;

    // Save to history.
    ref.read(searchHistoryProvider.notifier).add(q);

    _focusNode.unfocus();
    setState(() {
      _searching = true;
      _searchError = null;
      _showTypeahead = false;
      _lastQuery = q;
    });

    try {
      final bsky = ref.read(blueskyProvider);
      final actorsResp = await bsky.actor.searchActors(q: q, limit: 10);
      final postsResp = await bsky.feed.searchPosts(
        q: q,
        limit: 25,
        lang: _searchLang,
      );
      if (mounted) {
        setState(() {
          _actorResults = actorsResp.data.actors;
          _postResults = postsResp.data.posts;
          _searching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _searchError = e.toString();
          _searching = false;
        });
      }
    }
  }

  void _clearSearch() {
    _controller.clear();
    setState(() {
      _lastQuery = '';
      _actorResults = [];
      _postResults = [];
      _searchError = null;
      _typeaheadResults = [];
      _showTypeahead = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: _SearchBar(
          controller: _controller,
          focusNode: _focusNode,
          palette: palette,
          onChanged: _onSearchChanged,
          onSubmitted: _performSearch,
          onClear: _clearSearch,
        ),
      ),
      body: Stack(
        children: [
          // Main results area.
          _buildBody(palette),
          // Typeahead overlay.
          if (_showTypeahead)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _showTypeahead = false),
                behavior: HitTestBehavior.translucent,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    elevation: 4,
                    color: palette.background,
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _typeaheadResults.length,
                      itemBuilder: (context, index) {
                        final actor = _typeaheadResults[index];
                        return _TypeaheadTile(
                          actor: actor,
                          palette: palette,
                          onTap: () {
                            setState(() => _showTypeahead = false);
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  ProfileScreen(actor: actor.did),
                            ));
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_searching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_searchError != null) {
      return Center(child: Text('Error: $_searchError'));
    }
    if (_lastQuery.isEmpty) {
      return _ExploreView(
        onSearch: (q) {
          _controller.text = q;
          _performSearch(q);
        },
      );
    }
    if (_actorResults.isEmpty && _postResults.isEmpty) {
      return Center(
        child: Text(
          'No results for "$_lastQuery"',
          style: AlfTypography.textMd.copyWith(color: palette.textLight),
        ),
      );
    }

    return ListView(
      children: [
        // Language filter bar.
        _LanguageFilterBar(
          selectedLang: _searchLang,
          palette: palette,
          onChanged: (lang) {
            setState(() => _searchLang = lang);
            _performSearch(_lastQuery);
          },
        ),
        // Actor results section.
        if (_actorResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.all(AlfTokens.spaceLg),
            child: Text(
              'People',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
          ),
          SizedBox(
            height: 100,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
              itemCount: _actorResults.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AlfTokens.spaceSm),
              itemBuilder: (context, index) {
                final actor = _actorResults[index];
                return _ActorCard(
                  actor: actor,
                  palette: palette,
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfileScreen(actor: actor.did),
                    ));
                  },
                );
              },
            ),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          Divider(color: palette.border),
        ],
        // Post results section.
        if (_postResults.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AlfTokens.spaceLg,
              AlfTokens.spaceSm,
              AlfTokens.spaceLg,
              0,
            ),
            child: Text(
              'Posts',
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
            ),
          ),
        for (final post in _postResults)
          _SearchPostItem(
            post: post,
            onTapPost: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PostThreadScreen(uri: post.uri),
              ));
            },
            onTapAuthor: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ProfileScreen(actor: post.author.did),
              ));
            },
          ),
      ],
    );
  }
}

/// The explore view shown when the search field is empty.
/// Shows search history, trending topics, and suggested accounts.
class _ExploreView extends ConsumerWidget {
  const _ExploreView({required this.onSearch});

  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final history = ref.watch(searchHistoryProvider);
    final trendingAsync = ref.watch(trendingTopicsProvider);
    final videosAsync = ref.watch(trendingVideosProvider);
    final suggestedAsync = ref.watch(suggestedAccountsProvider);

    return ListView(
      children: [
        // Search history.
        if (history.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AlfTokens.spaceLg,
              AlfTokens.spaceLg,
              AlfTokens.spaceSm,
              AlfTokens.spaceSm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent searches',
                    style: AlfTypography.textSmBold
                        .copyWith(color: palette.text),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(searchHistoryProvider.notifier).clearAll(),
                  child: Text(
                    'Clear all',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
            child: Wrap(
              spacing: AlfTokens.spaceSm,
              runSpacing: AlfTokens.spaceSm,
              children: history.map((query) {
                return _HistoryChip(
                  query: query,
                  palette: palette,
                  onTap: () => onSearch(query),
                  onDelete: () => ref
                      .read(searchHistoryProvider.notifier)
                      .remove(query),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          Divider(color: palette.border),
        ],

        // Trending topics.
        trendingAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AlfTokens.space2xl),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => const SizedBox.shrink(),
          data: (topics) {
            if (topics.isEmpty) return const SizedBox.shrink();
            return _TrendingSection(
              topics: topics,
              palette: palette,
              onSearch: onSearch,
            );
          },
        ),

        // Trending videos.
        videosAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (videos) {
            if (videos.isEmpty) return const SizedBox.shrink();
            return _TrendingVideosSection(videos: videos, palette: palette);
          },
        ),

        // Suggested accounts.
        suggestedAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
          data: (actors) {
            if (actors.isEmpty) return const SizedBox.shrink();
            return _SuggestedAccountsSection(
              actors: actors,
              palette: palette,
            );
          },
        ),
      ],
    );
  }
}

class _TrendingSection extends StatelessWidget {
  const _TrendingSection({
    required this.topics,
    required this.palette,
    required this.onSearch,
  });

  final List<TrendingTopic> topics;
  final AppPalette palette;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(Icons.trending_up, size: 18, color: palette.textLight),
              const SizedBox(width: AlfTokens.spaceSm),
              Text(
                'Trending',
                style:
                    AlfTypography.textSmBold.copyWith(color: palette.text),
              ),
            ],
          ),
        ),
        for (final topic in topics)
          _TrendingTopicTile(
            topic: topic,
            palette: palette,
            onTap: () {
              // If the topic looks like a hashtag, navigate to hashtag feed.
              // Otherwise, trigger a search.
              final tag = topic.topic.replaceFirst('#', '');
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => HashtagFeedScreen(tag: tag),
              ));
            },
          ),
        Divider(color: palette.border),
      ],
    );
  }
}

class _TrendingTopicTile extends StatelessWidget {
  const _TrendingTopicTile({
    required this.topic,
    required this.palette,
    this.onTap,
  });

  final TrendingTopic topic;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final display = topic.displayName ?? topic.topic;
    return ListTile(
      dense: true,
      leading: Icon(Icons.tag, size: 20, color: AlfColors.brandBlue),
      title: Text(
        display,
        style: AlfTypography.textMd.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: topic.description != null
          ? Text(
              topic.description!,
              style: AlfTypography.textXs.copyWith(color: palette.textLight),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      onTap: onTap,
    );
  }
}

class _TrendingVideosSection extends StatelessWidget {
  const _TrendingVideosSection({
    required this.videos,
    required this.palette,
  });

  final List<FeedViewPost> videos;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(Icons.play_circle_outline, size: 18, color: palette.textLight),
              const SizedBox(width: AlfTokens.spaceSm),
              Expanded(
                child: Text(
                  'Trending Videos',
                  style: AlfTypography.textSmBold.copyWith(color: palette.text),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const VideoFeedScreen(),
                  ));
                },
                child: Text(
                  'See all',
                  style: AlfTypography.textXs.copyWith(color: AlfColors.brandBlue),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
            itemCount: videos.length > 6 ? 6 : videos.length,
            separatorBuilder: (_, _) => const SizedBox(width: AlfTokens.spaceSm),
            itemBuilder: (context, index) {
              final post = videos[index].post;
              final videoView = post.embed?.embedVideoView;
              final thumbnail = videoView?.thumbnail;

              return GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => VideoFeedScreen(initialIndex: index),
                  ));
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                  child: SizedBox(
                    width: 120,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumbnail != null)
                          CachedNetworkImage(
                            imageUrl: thumbnail,
                            fit: BoxFit.cover,
                          )
                        else
                          Container(color: palette.backgroundLight),
                        // Play icon overlay.
                        const Center(
                          child: Icon(Icons.play_arrow, color: Colors.white70, size: 36),
                        ),
                        // Author at bottom.
                        Positioned(
                          left: 4,
                          right: 4,
                          bottom: 4,
                          child: Text(
                            post.author.displayName ?? post.author.handle,
                            style: AlfTypography.textXs.copyWith(
                              color: Colors.white,
                              shadows: [
                                const Shadow(blurRadius: 4, color: Colors.black),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AlfTokens.spaceSm),
        Divider(color: palette.border),
      ],
    );
  }
}

class _SuggestedAccountsSection extends StatelessWidget {
  const _SuggestedAccountsSection({
    required this.actors,
    required this.palette,
  });

  final List<ProfileView> actors;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Text(
            'Suggested accounts',
            style: AlfTypography.textSmBold.copyWith(color: palette.text),
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding:
                const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
            itemCount: actors.length,
            separatorBuilder: (_, _) =>
                const SizedBox(width: AlfTokens.spaceSm),
            itemBuilder: (context, index) {
              final actor = actors[index];
              return _SuggestedActorCard(
                actor: actor,
                palette: palette,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProfileScreen(actor: actor.did),
                  ));
                },
              );
            },
          ),
        ),
        const SizedBox(height: AlfTokens.spaceLg),
      ],
    );
  }
}

class _SuggestedActorCard extends StatelessWidget {
  const _SuggestedActorCard({
    required this.actor,
    required this.palette,
    this.onTap,
  });

  final ProfileView actor;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        padding: const EdgeInsets.all(AlfTokens.spaceSm),
        decoration: BoxDecoration(
          color: palette.backgroundLight,
          borderRadius: BorderRadius.circular(AlfTokens.radiusMd),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: actor.avatar != null
                  ? CachedNetworkImageProvider(actor.avatar!)
                  : null,
              child: actor.avatar == null
                  ? const Icon(Icons.person, size: 28)
                  : null,
            ),
            const SizedBox(height: AlfTokens.spaceSm),
            Text(
              actor.displayName ?? actor.handle,
              style: AlfTypography.textSmBold.copyWith(color: palette.text),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            Text(
              '@${actor.handle}',
              style: AlfTypography.textXs.copyWith(color: palette.textLight),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  const _HistoryChip({
    required this.query,
    required this.palette,
    this.onTap,
    this.onDelete,
  });

  final String query;
  final AppPalette palette;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(
        query,
        style: AlfTypography.textXs.copyWith(color: palette.text),
      ),
      onPressed: onTap,
      onDeleted: onDelete,
      deleteIconColor: palette.textLight,
      backgroundColor: palette.backgroundLight,
      side: BorderSide(color: palette.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }
}

const _searchLanguages = <String, String>{
  'en': 'English',
  'es': 'Spanish',
  'fr': 'French',
  'de': 'German',
  'it': 'Italian',
  'pt': 'Portuguese',
  'ja': 'Japanese',
  'ko': 'Korean',
  'zh': 'Chinese',
  'ar': 'Arabic',
  'hi': 'Hindi',
  'ru': 'Russian',
  'tr': 'Turkish',
  'nl': 'Dutch',
  'pl': 'Polish',
};

class _LanguageFilterBar extends StatelessWidget {
  const _LanguageFilterBar({
    required this.selectedLang,
    required this.palette,
    required this.onChanged,
  });

  final String? selectedLang;
  final AppPalette palette;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceSm,
      ),
      child: Row(
        children: [
          Icon(Icons.translate, size: 16, color: palette.textLight),
          const SizedBox(width: AlfTokens.spaceSm),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _LangChip(
                    label: 'All languages',
                    selected: selectedLang == null,
                    palette: palette,
                    onTap: () => onChanged(null),
                  ),
                  for (final entry in _searchLanguages.entries) ...[
                    const SizedBox(width: 4),
                    _LangChip(
                      label: entry.value,
                      selected: selectedLang == entry.key,
                      palette: palette,
                      onTap: () => onChanged(entry.key),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LangChip extends StatelessWidget {
  const _LangChip({
    required this.label,
    required this.selected,
    required this.palette,
    this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceSm,
          vertical: 4,
        ),
        decoration: BoxDecoration(
          color: selected ? AlfColors.brandBlue : palette.backgroundLight,
          borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
          border: Border.all(
            color: selected ? AlfColors.brandBlue : palette.border,
          ),
        ),
        child: Text(
          label,
          style: AlfTypography.textXs.copyWith(
            color: selected ? Colors.white : palette.text,
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.palette,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final AppPalette palette;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      style: AlfTypography.textMd.copyWith(color: palette.text),
      decoration: InputDecoration(
        hintText: 'Search...',
        hintStyle: AlfTypography.textMd.copyWith(color: palette.textLight),
        prefixIcon: Icon(Icons.search, color: palette.textLight),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: Icon(Icons.clear, color: palette.textLight),
                onPressed: onClear,
              )
            : null,
        filled: true,
        fillColor: palette.backgroundLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AlfTokens.radiusFull),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
      ),
    );
  }
}

class _TypeaheadTile extends StatelessWidget {
  const _TypeaheadTile({
    required this.actor,
    required this.palette,
    this.onTap,
  });

  final ProfileViewBasic actor;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 18,
        backgroundImage: actor.avatar != null
            ? CachedNetworkImageProvider(actor.avatar!)
            : null,
        child: actor.avatar == null ? const Icon(Icons.person, size: 18) : null,
      ),
      title: Text(
        actor.displayName ?? actor.handle,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '@${actor.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ActorCard extends StatelessWidget {
  const _ActorCard({
    required this.actor,
    required this.palette,
    this.onTap,
  });

  final ProfileView actor;
  final AppPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: actor.avatar != null
                  ? CachedNetworkImageProvider(actor.avatar!)
                  : null,
              child: actor.avatar == null
                  ? const Icon(Icons.person, size: 28)
                  : null,
            ),
            const SizedBox(height: 4),
            Text(
              actor.displayName ?? actor.handle,
              style: AlfTypography.textXs.copyWith(color: palette.text),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Simplified post item for search results (no FeedViewPost wrapper).
class _SearchPostItem extends ConsumerWidget {
  const _SearchPostItem({
    required this.post,
    this.onTapPost,
    this.onTapAuthor,
  });

  final PostView post;
  final VoidCallback? onTapPost;
  final VoidCallback? onTapAuthor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPaletteProvider.of(context);
    final author = post.author;
    final text = post.record['text'] as String? ?? '';

    return InkWell(
      onTap: onTapPost,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AlfTokens.spaceLg,
          vertical: AlfTokens.spaceSm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: onTapAuthor,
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
                  GestureDetector(
                    onTap: onTapAuthor,
                    child: Text(
                      '${author.displayName ?? author.handle}  @${author.handle}',
                      style: AlfTypography.textSm.copyWith(
                        color: palette.textLight,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        text,
                        style: AlfTypography.postText.copyWith(
                          color: palette.text,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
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
}
