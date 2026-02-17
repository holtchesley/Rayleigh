import 'dart:io';

import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// The predefined interest categories (matching the official app).
const _interests = [
  'animals',
  'art',
  'books',
  'comedy',
  'comics',
  'culture',
  'dev',
  'education',
  'finance',
  'food',
  'gaming',
  'journalism',
  'movies',
  'music',
  'nature',
  'news',
  'pets',
  'photography',
  'politics',
  'science',
  'sports',
  'tech',
  'tv',
  'writers',
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // 0 = welcome carousel, 1 = profile setup, 2 = interests, 3 = suggested accounts
  int _step = 0;

  // Profile setup
  final _displayNameController = TextEditingController();
  File? _avatarFile;
  bool _savingProfile = false;

  // Interests
  final Set<String> _selectedInterests = {};

  // Suggested accounts
  List<ProfileView> _suggestedUsers = [];
  final Set<String> _followedDids = {};
  bool _loadingSuggestions = false;
  bool _followingAll = false;

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_step == 0) {
      setState(() => _step = 1);
    } else if (_step == 1) {
      _saveProfile();
    } else if (_step == 2) {
      setState(() => _step = 3);
      _loadSuggestedUsers();
    } else {
      _finish();
    }
  }

  Future<void> _saveProfile() async {
    final name = _displayNameController.text.trim();
    if (name.isEmpty && _avatarFile == null) {
      // Nothing to save, skip ahead.
      setState(() => _step = 2);
      return;
    }

    setState(() => _savingProfile = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final session = ref.read(sessionProvider).value!;

      // Get existing profile record.
      final existing = await bsky.atproto.repo.getRecord(
        collection: 'app.bsky.actor.profile',
        repo: session.did,
        rkey: 'self',
      );
      final record = Map<String, dynamic>.from(existing.data.value);

      if (name.isNotEmpty) {
        record['displayName'] = name;
      }

      if (_avatarFile != null) {
        final bytes = await _avatarFile!.readAsBytes();
        final resp = await bsky.atproto.repo.uploadBlob(bytes: bytes);
        record['avatar'] = resp.data.blob.toJson();
      }

      await bsky.atproto.repo.putRecord(
        collection: 'app.bsky.actor.profile',
        repo: session.did,
        rkey: 'self',
        record: record,
      );
    } catch (_) {
      // Non-critical — continue onboarding.
    }

    if (mounted) {
      setState(() {
        _savingProfile = false;
        _step = 2;
      });
    }
  }

  Future<void> _loadSuggestedUsers() async {
    setState(() => _loadingSuggestions = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final category =
          _selectedInterests.isNotEmpty ? _selectedInterests.first : null;
      final resp =
          await bsky.unspecced.getSuggestedUsers(category: category, limit: 25);
      if (mounted) {
        setState(() {
          _suggestedUsers = resp.data.actors;
          _loadingSuggestions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  Future<void> _toggleFollow(ProfileView user) async {
    final did = user.did;
    final wasFollowed = _followedDids.contains(did);

    setState(() {
      if (wasFollowed) {
        _followedDids.remove(did);
      } else {
        _followedDids.add(did);
      }
    });

    try {
      final bsky = ref.read(blueskyProvider);
      if (wasFollowed) {
        final followUri = user.viewer?.following;
        if (followUri != null) {
          await bsky.graph.follow.delete(rkey: followUri.rkey);
        }
      } else {
        await bsky.graph.follow.create(subject: did);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (wasFollowed) {
            _followedDids.add(did);
          } else {
            _followedDids.remove(did);
          }
        });
      }
    }
  }

  Future<void> _followAll() async {
    final toFollow =
        _suggestedUsers.where((u) => !_followedDids.contains(u.did)).toList();
    if (toFollow.isEmpty) return;

    setState(() {
      _followingAll = true;
      for (final u in toFollow) {
        _followedDids.add(u.did);
      }
    });

    final bsky = ref.read(blueskyProvider);
    for (final user in toFollow) {
      try {
        await bsky.graph.follow.create(subject: user.did);
      } catch (_) {
        // Continue with others.
      }
    }

    if (mounted) setState(() => _followingAll = false);
  }

  Future<void> _saveInterests() async {
    if (_selectedInterests.isEmpty) return;
    try {
      final bsky = ref.read(blueskyProvider);
      final prefs = await bsky.actor.getPreferences();
      final allPrefs = List<UPreferences>.from(prefs.data.preferences);

      final idx = allPrefs.indexWhere((p) => p.isInterestsPref);
      final newPref = UPreferences.interestsPref(
        data: InterestsPref(tags: _selectedInterests.toList()),
      );

      if (idx >= 0) {
        allPrefs[idx] = newPref;
      } else {
        allPrefs.add(newPref);
      }

      await bsky.actor.putPreferences(preferences: allPrefs);
    } catch (_) {
      // Non-critical.
    }
  }

  void _finish() {
    _saveInterests();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      body: SafeArea(
        child: switch (_step) {
          0 => _WelcomeStep(
              palette: palette,
              onNext: _nextStep,
              onSkip: _finish,
            ),
          1 => _ProfileSetupStep(
              palette: palette,
              displayNameController: _displayNameController,
              avatarFile: _avatarFile,
              saving: _savingProfile,
              onPickAvatar: _pickAvatar,
              onNext: _nextStep,
              onSkip: () => setState(() => _step = 2),
            ),
          2 => _InterestsStep(
              palette: palette,
              selectedInterests: _selectedInterests,
              onToggle: (interest) {
                setState(() {
                  if (_selectedInterests.contains(interest)) {
                    _selectedInterests.remove(interest);
                  } else {
                    _selectedInterests.add(interest);
                  }
                });
              },
              onNext: _nextStep,
              onSkip: _finish,
            ),
          _ => _SuggestedAccountsStep(
              palette: palette,
              users: _suggestedUsers,
              followedDids: _followedDids,
              loading: _loadingSuggestions,
              followingAll: _followingAll,
              onToggleFollow: _toggleFollow,
              onFollowAll: _followAll,
              onNext: _finish,
              onSkip: _finish,
            ),
        },
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null && mounted) {
      setState(() => _avatarFile = File(picked.path));
    }
  }
}

// -- Welcome carousel --

class _WelcomeStep extends StatefulWidget {
  const _WelcomeStep({
    required this.palette,
    required this.onNext,
    required this.onSkip,
  });

  final AppPalette palette;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  State<_WelcomeStep> createState() => _WelcomeStepState();
}

class _WelcomeStepState extends State<_WelcomeStep> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _pages = [
    (
      icon: Icons.public,
      title: 'Welcome to Bluesky',
      body: 'A social network built on open technology, where you own your data and your identity.',
    ),
    (
      icon: Icons.rss_feed,
      title: 'Custom Feeds',
      body: 'Choose from algorithmic feeds created by the community, or build your own.',
    ),
    (
      icon: Icons.shield_outlined,
      title: 'Moderation You Control',
      body: 'Subscribe to moderation services or create your own lists. You decide what you see.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _pages.length,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemBuilder: (context, index) {
              final page = _pages[index];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AlfTokens.space2xl,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      page.icon,
                      size: 80,
                      color: AlfColors.brandBlue,
                    ),
                    const SizedBox(height: AlfTokens.space2xl),
                    Text(
                      page.title,
                      style: AlfTypography.titleLg
                          .copyWith(color: widget.palette.text),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AlfTokens.spaceMd),
                    Text(
                      page.body,
                      style: AlfTypography.textMd
                          .copyWith(color: widget.palette.textLight),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        // Page indicators.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_pages.length, (i) {
            return Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == _currentPage
                    ? AlfColors.brandBlue
                    : widget.palette.border,
              ),
            );
          }),
        ),
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Row(
            children: [
              TextButton(
                onPressed: widget.onSkip,
                child: Text(
                  'Skip',
                  style: AlfTypography.textSm
                      .copyWith(color: widget.palette.textLight),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _currentPage < _pages.length - 1
                    ? () => _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        )
                    : widget.onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AlfColors.brandBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                  ),
                ),
                child: Text(
                  _currentPage < _pages.length - 1 ? 'Next' : 'Get Started',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -- Profile setup --

class _ProfileSetupStep extends StatelessWidget {
  const _ProfileSetupStep({
    required this.palette,
    required this.displayNameController,
    required this.avatarFile,
    required this.saving,
    required this.onPickAvatar,
    required this.onNext,
    required this.onSkip,
  });

  final AppPalette palette;
  final TextEditingController displayNameController;
  final File? avatarFile;
  final bool saving;
  final VoidCallback onPickAvatar;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.space2xl,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Set up your profile',
                style: AlfTypography.titleLg.copyWith(color: palette.text),
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              Text(
                'Add a photo and display name so people can find you.',
                style: AlfTypography.textMd.copyWith(color: palette.textLight),
              ),
            ],
          ),
        ),
        const SizedBox(height: AlfTokens.space2xl),
        // Avatar picker.
        Center(
          child: GestureDetector(
            onTap: onPickAvatar,
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: palette.backgroundLight,
                  backgroundImage: avatarFile != null
                      ? FileImage(avatarFile!)
                      : null,
                  child: avatarFile == null
                      ? Icon(Icons.person, size: 50, color: palette.textLight)
                      : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: AlfColors.brandBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AlfTokens.space2xl),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
          child: TextField(
            controller: displayNameController,
            decoration: const InputDecoration(
              labelText: 'Display name',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Row(
            children: [
              TextButton(
                onPressed: onSkip,
                child: Text(
                  'Skip',
                  style:
                      AlfTypography.textSm.copyWith(color: palette.textLight),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: saving ? null : onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AlfColors.brandBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Continue'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -- Interests step --

class _InterestsStep extends StatelessWidget {
  const _InterestsStep({
    required this.palette,
    required this.selectedInterests,
    required this.onToggle,
    required this.onNext,
    required this.onSkip,
  });

  final AppPalette palette;
  final Set<String> selectedInterests;
  final ValueChanged<String> onToggle;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.space2xl,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What are your interests?',
                style: AlfTypography.titleLg.copyWith(color: palette.text),
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              Text(
                "We'll use this to help customize your experience.",
                style:
                    AlfTypography.textMd.copyWith(color: palette.textLight),
              ),
            ],
          ),
        ),
        const SizedBox(height: AlfTokens.spaceLg),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AlfTokens.spaceLg,
            ),
            child: Wrap(
              spacing: AlfTokens.spaceSm,
              runSpacing: AlfTokens.spaceSm,
              children: _interests.map((interest) {
                final selected = selectedInterests.contains(interest);
                return FilterChip(
                  label: Text(
                    interest[0].toUpperCase() + interest.substring(1),
                    style: AlfTypography.textSm.copyWith(
                      color: selected ? Colors.white : palette.text,
                    ),
                  ),
                  selected: selected,
                  onSelected: (_) => onToggle(interest),
                  selectedColor: AlfColors.brandBlue,
                  checkmarkColor: Colors.white,
                  backgroundColor: palette.backgroundLight,
                  side: BorderSide(
                    color: selected ? AlfColors.brandBlue : palette.border,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusFull),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Row(
            children: [
              TextButton(
                onPressed: onSkip,
                child: Text(
                  'Skip',
                  style: AlfTypography.textSm
                      .copyWith(color: palette.textLight),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AlfColors.brandBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                  ),
                ),
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -- Suggested accounts step --

class _SuggestedAccountsStep extends StatelessWidget {
  const _SuggestedAccountsStep({
    required this.palette,
    required this.users,
    required this.followedDids,
    required this.loading,
    required this.followingAll,
    required this.onToggleFollow,
    required this.onFollowAll,
    required this.onNext,
    required this.onSkip,
  });

  final AppPalette palette;
  final List<ProfileView> users;
  final Set<String> followedDids;
  final bool loading;
  final bool followingAll;
  final ValueChanged<ProfileView> onToggleFollow;
  final VoidCallback onFollowAll;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AlfTokens.spaceLg,
            AlfTokens.space2xl,
            AlfTokens.spaceLg,
            AlfTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'People to follow',
                style: AlfTypography.titleLg.copyWith(color: palette.text),
              ),
              const SizedBox(height: AlfTokens.spaceSm),
              Text(
                'Follow some accounts to get started. You can always find more later.',
                style:
                    AlfTypography.textMd.copyWith(color: palette.textLight),
              ),
              if (users.isNotEmpty) ...[
                const SizedBox(height: AlfTokens.spaceMd),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: followingAll ? null : onFollowAll,
                    child: Text(
                      followingAll ? 'Following...' : 'Follow all',
                      style: AlfTypography.textSmBold
                          .copyWith(color: AlfColors.brandBlue),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : users.isEmpty
                  ? Center(
                      child: Text(
                        'No suggestions available',
                        style: AlfTypography.textMd
                            .copyWith(color: palette.textLight),
                      ),
                    )
                  : ListView.builder(
                      itemCount: users.length,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceSm,
                      ),
                      itemBuilder: (context, index) {
                        final user = users[index];
                        final isFollowed = followedDids.contains(user.did);
                        return _SuggestedUserTile(
                          user: user,
                          isFollowed: isFollowed,
                          palette: palette,
                          onTap: () => onToggleFollow(user),
                        );
                      },
                    ),
        ),
        Padding(
          padding: const EdgeInsets.all(AlfTokens.spaceLg),
          child: Row(
            children: [
              TextButton(
                onPressed: onSkip,
                child: Text(
                  'Skip',
                  style: AlfTypography.textSm
                      .copyWith(color: palette.textLight),
                ),
              ),
              const Spacer(),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AlfColors.brandBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                  ),
                ),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SuggestedUserTile extends StatelessWidget {
  const _SuggestedUserTile({
    required this.user,
    required this.isFollowed,
    required this.palette,
    required this.onTap,
  });

  final ProfileView user;
  final bool isFollowed;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        radius: 22,
        backgroundImage: user.avatar != null
            ? CachedNetworkImageProvider(user.avatar!)
            : null,
        child: user.avatar == null ? const Icon(Icons.person) : null,
      ),
      title: Text(
        user.displayName ?? user.handle,
        style: AlfTypography.textSmBold.copyWith(color: palette.text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '@${user.handle}',
        style: AlfTypography.textXs.copyWith(color: palette.textLight),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: isFollowed
          ? OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AlfColors.brandBlue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'Following',
                style: AlfTypography.textXs
                    .copyWith(color: AlfColors.brandBlue),
              ),
            )
          : FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: AlfColors.brandBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'Follow',
                style:
                    AlfTypography.textXs.copyWith(color: Colors.white),
              ),
            ),
      dense: true,
    );
  }
}
