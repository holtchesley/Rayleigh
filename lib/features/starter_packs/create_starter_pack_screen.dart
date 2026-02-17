import 'dart:async';

import 'package:atproto_core/atproto_core.dart' show AtUri;
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_feed_defs.dart';
import 'package:bluesky/app_bsky_graph_defs.dart' hide ListView;
import 'package:bluesky/app_bsky_graph_starterpack.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Multi-step wizard for creating a new starter pack.
class CreateStarterPackScreen extends ConsumerStatefulWidget {
  const CreateStarterPackScreen({super.key});

  @override
  ConsumerState<CreateStarterPackScreen> createState() =>
      _CreateStarterPackScreenState();
}

class _CreateStarterPackScreenState
    extends ConsumerState<CreateStarterPackScreen> {
  final _pageController = PageController();
  int _currentStep = 0;
  static const _totalSteps = 4;

  // Step 1: Name and description.
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  // Step 2: Members.
  final _memberSearchController = TextEditingController();
  List<ProfileViewBasic> _memberSearchResults = [];
  final List<ProfileViewBasic> _selectedMembers = [];
  Timer? _memberSearchDebounce;
  bool _searchingMembers = false;
  static const _maxMembers = 150;

  // Step 3: Feeds.
  final _feedSearchController = TextEditingController();
  List<GeneratorView> _feedSearchResults = [];
  final List<GeneratorView> _selectedFeeds = [];
  Timer? _feedSearchDebounce;
  bool _searchingFeeds = false;
  static const _maxFeeds = 3;

  // Publishing.
  bool _publishing = false;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _memberSearchController.dispose();
    _feedSearchController.dispose();
    _memberSearchDebounce?.cancel();
    _feedSearchDebounce?.cancel();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0) {
      if (_nameController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Name is required')),
        );
        return;
      }
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    setState(() => _currentStep++);
  }

  void _prevStep() {
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep--);
    }
  }

  // --- Member search ---

  void _onMemberSearchChanged(String query) {
    _memberSearchDebounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _memberSearchResults = [];
        _searchingMembers = false;
      });
      return;
    }
    setState(() => _searchingMembers = true);
    _memberSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      _searchMembers(query.trim());
    });
  }

  Future<void> _searchMembers(String query) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.searchActorsTypeahead(
        q: query,
        limit: 10,
      );
      if (mounted) {
        // Filter out already-selected members.
        final selectedDids = _selectedMembers.map((m) => m.did).toSet();
        setState(() {
          _memberSearchResults = resp.data.actors
              .where((a) => !selectedDids.contains(a.did))
              .toList();
          _searchingMembers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searchingMembers = false);
    }
  }

  void _addMember(ProfileViewBasic profile) {
    if (_selectedMembers.length >= _maxMembers) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Maximum $_maxMembers members allowed')),
      );
      return;
    }
    setState(() {
      _selectedMembers.add(profile);
      _memberSearchResults
          .removeWhere((r) => r.did == profile.did);
    });
  }

  void _removeMember(int index) {
    setState(() => _selectedMembers.removeAt(index));
  }

  // --- Feed search ---

  void _onFeedSearchChanged(String query) {
    _feedSearchDebounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _feedSearchResults = [];
        _searchingFeeds = false;
      });
      return;
    }
    setState(() => _searchingFeeds = true);
    _feedSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      _searchFeeds(query.trim());
    });
  }

  Future<void> _searchFeeds(String query) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.unspecced.getPopularFeedGenerators(
        query: query,
        limit: 10,
      );
      if (mounted) {
        final selectedUris = _selectedFeeds.map((f) => f.uri.toString()).toSet();
        setState(() {
          _feedSearchResults = resp.data.feeds
              .where((f) => !selectedUris.contains(f.uri.toString()))
              .toList();
          _searchingFeeds = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searchingFeeds = false);
    }
  }

  void _addFeed(GeneratorView feed) {
    if (_selectedFeeds.length >= _maxFeeds) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Maximum $_maxFeeds feeds allowed')),
      );
      return;
    }
    setState(() {
      _selectedFeeds.add(feed);
      _feedSearchResults
          .removeWhere((f) => f.uri.toString() == feed.uri.toString());
    });
  }

  void _removeFeed(int index) {
    setState(() => _selectedFeeds.removeAt(index));
  }

  // --- Publish ---

  Future<void> _publish() async {
    if (_publishing) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name is required')),
      );
      return;
    }

    setState(() => _publishing = true);

    try {
      final bsky = ref.read(blueskyProvider);
      final description = _descriptionController.text.trim();

      // Step 1: Create a curate list for the starter pack members.
      final listResp = await bsky.graph.list.create(
        name: name,
        description: description.isNotEmpty ? description : null,
        purpose: ListPurpose.knownValue(
            data: KnownListPurpose.appBskyGraphDefsCuratelist),
      );

      final listUri = AtUri(listResp.data.uri.toString());

      // Step 2: Add members to the list.
      for (final member in _selectedMembers) {
        await bsky.graph.listitem.create(
          subject: member.did,
          list: listUri,
        );
      }

      // Step 3: Create the starter pack record.
      final feedItems = _selectedFeeds
          .map((f) => FeedItem(uri: f.uri))
          .toList();
      await bsky.graph.starterpack.create(
        name: name,
        description: description.isNotEmpty ? description : null,
        list: listUri,
        feeds: feedItems.isNotEmpty ? feedItems : null,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Starter pack created!')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create starter pack: $e')),
        );
        setState(() => _publishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Create Starter Pack (${_currentStep + 1}/$_totalSteps)'),
      ),
      body: Column(
        children: [
          // Step indicator bar.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AlfTokens.spaceLg,
              vertical: AlfTokens.spaceSm,
            ),
            child: Row(
              children: List.generate(_totalSteps, (i) {
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i <= _currentStep
                          ? AlfColors.brandBlue
                          : palette.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Pages.
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildNameDescriptionStep(palette),
                _buildMembersStep(palette),
                _buildFeedsStep(palette),
                _buildReviewStep(palette),
              ],
            ),
          ),

          // Navigation buttons.
          Padding(
            padding: EdgeInsets.only(
              left: AlfTokens.spaceLg,
              right: AlfTokens.spaceLg,
              bottom:
                  MediaQuery.of(context).padding.bottom + AlfTokens.spaceLg,
              top: AlfTokens.spaceSm,
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  TextButton(
                    onPressed: _publishing ? null : _prevStep,
                    child: const Text('Back'),
                  ),
                const Spacer(),
                if (_currentStep < _totalSteps - 1)
                  FilledButton(
                    onPressed: _nextStep,
                    child: const Text('Next'),
                  )
                else
                  FilledButton(
                    onPressed: _publishing ? null : _publish,
                    child: _publishing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Publish'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Step 1: Name & Description ---

  Widget _buildNameDescriptionStep(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Name your starter pack', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceSm),
          Text(
            'Give your starter pack a name and optional description.',
            style: AlfTypography.textSm.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.spaceLg),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
              hintText: 'e.g. Flutter Developers',
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          TextField(
            controller: _descriptionController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              border: OutlineInputBorder(),
              hintText: 'Describe what this starter pack is about...',
            ),
          ),
        ],
      ),
    );
  }

  // --- Step 2: Add Members ---

  Widget _buildMembersStep(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add members', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceXs),
          Text(
            '${_selectedMembers.length}/$_maxMembers members selected',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          TextField(
            controller: _memberSearchController,
            onChanged: _onMemberSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search for users...',
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchingMembers
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          // Selected members as chips.
          if (_selectedMembers.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 100),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: AlfTokens.spaceXs,
                  runSpacing: AlfTokens.spaceXs,
                  children: List.generate(_selectedMembers.length, (i) {
                    final member = _selectedMembers[i];
                    return Chip(
                      avatar: member.avatar != null
                          ? CircleAvatar(
                              backgroundImage:
                                  CachedNetworkImageProvider(member.avatar!),
                              radius: 12,
                            )
                          : const CircleAvatar(
                              radius: 12,
                              child: Icon(Icons.person, size: 12),
                            ),
                      label: Text(
                        member.displayName ?? member.handle,
                        style: AlfTypography.textXs,
                      ),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () => _removeMember(i),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }),
                ),
              ),
            ),
          const SizedBox(height: AlfTokens.spaceSm),
          // Search results.
          Expanded(
            child: _memberSearchResults.isEmpty
                ? Center(
                    child: Text(
                      _memberSearchController.text.isEmpty
                          ? 'Search for users to add to your starter pack'
                          : 'No results',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                    ),
                  )
                : ListView.builder(
                    itemCount: _memberSearchResults.length,
                    itemBuilder: (_, index) {
                      final profile = _memberSearchResults[index];
                      return ListTile(
                        leading: CircleAvatar(
                          radius: 20,
                          backgroundImage: profile.avatar != null
                              ? CachedNetworkImageProvider(profile.avatar!)
                              : null,
                          child: profile.avatar == null
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        title: Text(
                          profile.displayName ?? profile.handle,
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '@${profile.handle}',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          color: AlfColors.brandBlue,
                          onPressed: () => _addMember(profile),
                        ),
                        dense: true,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // --- Step 3: Add Feeds ---

  Widget _buildFeedsStep(AppPalette palette) {
    return Padding(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add feeds', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceXs),
          Text(
            '${_selectedFeeds.length}/$_maxFeeds feeds selected',
            style: AlfTypography.textXs.copyWith(color: palette.textLight),
          ),
          const SizedBox(height: AlfTokens.spaceMd),
          TextField(
            controller: _feedSearchController,
            onChanged: _onFeedSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search for feeds...',
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchingFeeds
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          // Selected feeds.
          if (_selectedFeeds.isNotEmpty) ...[
            ...List.generate(_selectedFeeds.length, (i) {
              final feed = _selectedFeeds[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: AlfTokens.spaceXs),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlfTokens.spaceSm,
                    vertical: AlfTokens.spaceXs,
                  ),
                  decoration: BoxDecoration(
                    color: palette.backgroundLight,
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AlfColors.brandBlue.withValues(alpha: 0.1),
                          borderRadius:
                              BorderRadius.circular(AlfTokens.radiusSm),
                        ),
                        child: feed.avatar != null
                            ? ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AlfTokens.radiusSm),
                                child: CachedNetworkImage(
                                  imageUrl: feed.avatar!,
                                  width: 32,
                                  height: 32,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(Icons.rss_feed,
                                size: 18, color: AlfColors.brandBlue),
                      ),
                      const SizedBox(width: AlfTokens.spaceSm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              feed.displayName,
                              style: AlfTypography.textSmBold
                                  .copyWith(color: palette.text),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'by ${feed.creator.displayName ?? feed.creator.handle}',
                              style: AlfTypography.textXs
                                  .copyWith(color: palette.textLight),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _removeFeed(i),
                        child: Icon(Icons.close,
                            size: 18, color: palette.textLight),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: AlfTokens.spaceSm),
          ],
          // Search results.
          Expanded(
            child: _feedSearchResults.isEmpty
                ? Center(
                    child: Text(
                      _feedSearchController.text.isEmpty
                          ? 'Search for feeds to include (optional)'
                          : 'No results',
                      style: AlfTypography.textSm
                          .copyWith(color: palette.textLight),
                    ),
                  )
                : ListView.builder(
                    itemCount: _feedSearchResults.length,
                    itemBuilder: (_, index) {
                      final feed = _feedSearchResults[index];
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AlfColors.brandBlue.withValues(alpha: 0.1),
                            borderRadius:
                                BorderRadius.circular(AlfTokens.radiusSm),
                          ),
                          child: feed.avatar != null
                              ? ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AlfTokens.radiusSm),
                                  child: CachedNetworkImage(
                                    imageUrl: feed.avatar!,
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : const Icon(Icons.rss_feed,
                                  color: AlfColors.brandBlue),
                        ),
                        title: Text(
                          feed.displayName,
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'by ${feed.creator.displayName ?? feed.creator.handle}',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          color: AlfColors.brandBlue,
                          onPressed: () => _addFeed(feed),
                        ),
                        dense: true,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // --- Step 4: Review ---

  Widget _buildReviewStep(AppPalette palette) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review your starter pack', style: AlfTypography.titleSm),
          const SizedBox(height: AlfTokens.spaceLg),
          // Name.
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0A7AFF), Color(0xFF59B9FF)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
                child: const Icon(Icons.backpack_outlined,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(width: AlfTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nameController.text.trim(),
                      style:
                          AlfTypography.titleLg.copyWith(color: palette.text),
                    ),
                    if (_descriptionController.text.trim().isNotEmpty)
                      Text(
                        _descriptionController.text.trim(),
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textLight),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AlfTokens.spaceLg),
          const Divider(),
          const SizedBox(height: AlfTokens.spaceMd),
          // Members summary.
          Text(
            'Members (${_selectedMembers.length})',
            style: AlfTypography.textSmBold.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          if (_selectedMembers.isEmpty)
            Text(
              'No members selected',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            )
          else
            Wrap(
              spacing: AlfTokens.spaceXs,
              runSpacing: AlfTokens.spaceXs,
              children: _selectedMembers.map((member) {
                return Chip(
                  avatar: member.avatar != null
                      ? CircleAvatar(
                          backgroundImage:
                              CachedNetworkImageProvider(member.avatar!),
                          radius: 12,
                        )
                      : const CircleAvatar(
                          radius: 12,
                          child: Icon(Icons.person, size: 12),
                        ),
                  label: Text(
                    member.displayName ?? member.handle,
                    style: AlfTypography.textXs,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                );
              }).toList(),
            ),
          const SizedBox(height: AlfTokens.spaceLg),
          // Feeds summary.
          Text(
            'Feeds (${_selectedFeeds.length})',
            style: AlfTypography.textSmBold.copyWith(color: palette.text),
          ),
          const SizedBox(height: AlfTokens.spaceSm),
          if (_selectedFeeds.isEmpty)
            Text(
              'No feeds selected',
              style: AlfTypography.textSm.copyWith(color: palette.textLight),
            )
          else
            ...List.generate(_selectedFeeds.length, (i) {
              final feed = _selectedFeeds[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: AlfTokens.spaceXs),
                child: Row(
                  children: [
                    Icon(Icons.rss_feed,
                        size: 18, color: AlfColors.brandBlue),
                    const SizedBox(width: AlfTokens.spaceSm),
                    Expanded(
                      child: Text(
                        feed.displayName,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.text),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
