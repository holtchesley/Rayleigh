import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:atproto/com_atproto_label_defs.dart';
import 'package:atproto/com_atproto_repo_strongref.dart';
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:bluesky/app_bsky_embed_external.dart';
import 'package:bluesky/app_bsky_embed_images.dart';
import 'package:bluesky/app_bsky_embed_record.dart';
import 'package:bluesky/app_bsky_embed_recordwithmedia.dart';
import 'package:bluesky/app_bsky_embed_video.dart';
import 'package:bluesky/app_bsky_feed_postgate.dart';
import 'package:bluesky/app_bsky_video_defs.dart';
import 'package:atproto_core/atproto_core.dart' show AtUri, Blob;
import 'package:bluesky/app_bsky_feed_defs.dart' hide ReplyRef;
import 'package:bluesky/app_bsky_feed_post.dart';
import 'package:bluesky/app_bsky_feed_threadgate.dart';
import 'package:bluesky/app_bsky_richtext_facet.dart';
import 'package:bluesky/cardyb.dart' as cardyb;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:rayleigh/features/compose/draft_provider.dart';
import 'package:rayleigh/features/compose/gif_picker_dialog.dart';

/// Image attachment with optional alt text.
class _ImageAttachment {
  _ImageAttachment({required this.file});
  final XFile file;
  String alt = '';
}

/// A saved post in a multi-post thread.
class _ThreadEntry {
  _ThreadEntry({required this.text, required this.images});
  final String text;
  final List<_ImageAttachment> images;
}

/// Threadgate option for who can reply.
enum ThreadgateOption {
  everyone('Everyone', Icons.public),
  mentioned('Mentioned users', Icons.alternate_email),
  followers('Followers', Icons.people_outline),
  following('Users you follow', Icons.person_add_alt);

  const ThreadgateOption(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Common post languages.
const _commonLanguages = <(String, String)>[
  ('en', 'English'),
  ('ja', '日本語'),
  ('pt', 'Português'),
  ('ko', '한국어'),
  ('es', 'Español'),
  ('fr', 'Français'),
  ('de', 'Deutsch'),
  ('it', 'Italiano'),
  ('zh', '中文'),
  ('ar', 'العربية'),
  ('hi', 'हिन्दी'),
  ('tr', 'Türkçe'),
  ('nl', 'Nederlands'),
  ('ru', 'Русский'),
  ('uk', 'Українська'),
  ('pl', 'Polski'),
  ('th', 'ไทย'),
  ('id', 'Bahasa Indonesia'),
];

class ComposeScreen extends ConsumerStatefulWidget {
  const ComposeScreen({
    super.key,
    this.replyTo,
    this.quotePost,
    this.initialText,
    this.initialImagePaths,
    this.draft,
  });

  /// If set, this is a reply to the given post.
  final PostView? replyTo;

  /// If set, embed this post as a quote.
  final PostView? quotePost;

  /// Pre-filled text (e.g. from share intent or deep link).
  final String? initialText;

  /// Pre-attached image file paths (e.g. from share intent).
  final List<String>? initialImagePaths;

  /// If set, restore from this draft.
  final ComposeDraft? draft;

  @override
  ConsumerState<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends ConsumerState<ComposeScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _picker = ImagePicker();
  final List<_ImageAttachment> _images = [];
  TenorGif? _selectedGif;
  String _gifAlt = '';
  XFile? _selectedVideo;
  String _videoAlt = '';
  String? _videoCaptionPath; // Path to VTT/SRT caption file.
  String _videoCaptionLang = 'en'; // Language code for captions.
  bool _posting = false;
  bool _showEmojiPicker = false;

  // Quote post embed.
  PostView? _quotePost;

  // Mention autocomplete state.
  final _mentionDids = <String, String>{}; // handle → DID
  List<ProfileViewBasic> _typeaheadResults = [];
  bool _showTypeahead = false;
  Timer? _typeaheadDebounce;
  String _currentMentionQuery = '';
  int _mentionStartIndex = -1;

  // Threadgate.
  Set<ThreadgateOption> _threadgate = {ThreadgateOption.everyone};

  // Postgate (embedding/quote restrictions).
  bool _disableQuoting = false;

  // Self-labels (content warnings).
  String? _adultLabel; // null, 'sexual', 'nudity', or 'porn' (mutually exclusive)
  bool _graphicMedia = false; // independent of adult labels

  // Language.
  String _postLang = 'en';

  // Link card preview.
  cardyb.LinkPreview? _linkPreview;
  String? _detectedUrl;
  Timer? _linkDebounce;
  bool _fetchingLink = false;

  // Bluesky internal URL embed (feed/list/starter pack).
  _BskyInternalEmbed? _bskyInternalEmbed;

  // Multi-post thread composition.
  final List<_ThreadEntry> _threadPosts = [];

  /// Bluesky uses grapheme clusters for the 300-char limit.
  int get _graphemeCount => _controller.text.characters.length;
  static const _maxGraphemes = 300;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _quotePost = widget.quotePost;

    // Restore from draft if provided.
    if (widget.draft != null) {
      final draft = widget.draft!;
      _controller.text = draft.text;
      _controller.selection = TextSelection.collapsed(
        offset: draft.text.length,
      );
      _adultLabel = draft.adultLabel;
      _graphicMedia = draft.graphicMedia;
      _postLang = draft.lang;
      _disableQuoting = draft.disableQuoting;
      for (final path in draft.imagePaths) {
        if (_images.length < 4 && File(path).existsSync()) {
          _images.add(_ImageAttachment(file: XFile(path)));
        }
      }
      // Delete draft after restoring.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(draftsProvider.notifier).deleteDraft(draft.id);
      });
    } else {
      // Pre-fill text from share intent or deep link.
      if (widget.initialText != null && widget.initialText!.isNotEmpty) {
        _controller.text = widget.initialText!;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
      }

      // Pre-attach images from share intent.
      if (widget.initialImagePaths != null) {
        for (final path in widget.initialImagePaths!) {
          if (_images.length < 4) {
            _images.add(_ImageAttachment(file: XFile(path)));
          }
        }
      }
    }

    // Auto-focus the text field.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    _typeaheadDebounce?.cancel();
    _linkDebounce?.cancel();
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {});
    _checkForMentionTrigger();
    _checkForUrls();
  }

  /// Detect URLs in text and fetch link preview metadata.
  void _checkForUrls() {
    final text = _controller.text;
    final urlRegex = RegExp(r'https?://[^\s]+');
    final match = urlRegex.firstMatch(text);
    final url = match?.group(0);

    if (url == null || url == _detectedUrl) return;
    if (_selectedGif != null || _images.isNotEmpty) return; // media takes priority

    _linkDebounce?.cancel();
    _linkDebounce = Timer(const Duration(milliseconds: 600), () {
      // Check for Bluesky internal URLs first.
      final bskyType = _detectBskyUrl(url);
      if (bskyType != null) {
        _fetchBskyInternalPreview(url, bskyType);
      } else {
        _fetchLinkPreview(url);
      }
    });
  }

  /// Detects if a URL is a Bluesky internal URL (feed, list, or starter pack).
  /// Returns the type string or null.
  static _BskyUrlType? _detectBskyUrl(String url) {
    final feedPattern = RegExp(
      r'https?://bsky\.app/profile/([^/]+)/feed/([^/\s?]+)',
    );
    final listPattern = RegExp(
      r'https?://bsky\.app/profile/([^/]+)/lists/([^/\s?]+)',
    );
    final starterPackPattern = RegExp(
      r'https?://bsky\.app/starter-pack/([^/]+)/([^/\s?]+)',
    );

    final feedMatch = feedPattern.firstMatch(url);
    if (feedMatch != null) {
      return _BskyUrlType(
        type: _BskyEmbedType.feed,
        handle: feedMatch.group(1)!,
        rkey: feedMatch.group(2)!,
      );
    }

    final listMatch = listPattern.firstMatch(url);
    if (listMatch != null) {
      return _BskyUrlType(
        type: _BskyEmbedType.list,
        handle: listMatch.group(1)!,
        rkey: listMatch.group(2)!,
      );
    }

    final starterPackMatch = starterPackPattern.firstMatch(url);
    if (starterPackMatch != null) {
      return _BskyUrlType(
        type: _BskyEmbedType.starterPack,
        handle: starterPackMatch.group(1)!,
        rkey: starterPackMatch.group(2)!,
      );
    }

    return null;
  }

  /// Fetch preview data for a Bluesky internal URL.
  Future<void> _fetchBskyInternalPreview(
    String url,
    _BskyUrlType bskyUrl,
  ) async {
    if (!mounted) return;
    setState(() {
      _fetchingLink = true;
      _detectedUrl = url;
      _bskyInternalEmbed = null;
    });

    try {
      final bsky = ref.read(blueskyProvider);

      // Resolve handle to DID first.
      String did = bskyUrl.handle;
      if (!did.startsWith('did:')) {
        try {
          final resolveResp =
              await bsky.atproto.identity.resolveHandle(handle: did);
          did = resolveResp.data.did;
        } catch (_) {
          // If resolution fails, fall back to regular link preview.
          _fetchLinkPreview(url);
          return;
        }
      }

      String? title;
      String? description;
      String? avatar;

      switch (bskyUrl.type) {
        case _BskyEmbedType.feed:
          try {
            final atUri = AtUri(
                'at://$did/app.bsky.feed.generator/${bskyUrl.rkey}');
            final resp = await bsky.feed.getFeedGenerator(feed: atUri);
            title = resp.data.view.displayName;
            description = resp.data.view.description;
            avatar = resp.data.view.avatar;
          } catch (_) {}
        case _BskyEmbedType.list:
          try {
            final atUri = AtUri(
                'at://$did/app.bsky.graph.list/${bskyUrl.rkey}');
            final resp = await bsky.graph.getList(list: atUri);
            title = resp.data.list.name;
            description = resp.data.list.description;
            avatar = resp.data.list.avatar;
          } catch (_) {}
        case _BskyEmbedType.starterPack:
          try {
            final atUri = AtUri(
                'at://$did/app.bsky.graph.starterpack/${bskyUrl.rkey}');
            final resp = await bsky.graph.getStarterPack(starterPack: atUri);
            final record =
                resp.data.starterPack.record as Map<String, dynamic>? ?? {};
            title = record['name'] as String? ?? 'Starter Pack';
            description = record['description'] as String?;
          } catch (_) {}
      }

      if (mounted && _detectedUrl == url) {
        setState(() {
          _bskyInternalEmbed = _BskyInternalEmbed(
            type: bskyUrl.type,
            url: url,
            title: title ?? bskyUrl.type.label,
            description: description,
            avatar: avatar,
          );
          _linkPreview = null;
          _fetchingLink = false;
        });
      }
    } catch (_) {
      // Fall back to regular link preview on any error.
      if (mounted && _detectedUrl == url) {
        _fetchLinkPreview(url);
      }
    }
  }

  Future<void> _fetchLinkPreview(String url) async {
    if (!mounted) return;
    setState(() {
      _fetchingLink = true;
      _detectedUrl = url;
    });
    try {
      final resp = await cardyb.getLinkPreview(Uri.parse(url));
      if (mounted && _detectedUrl == url) {
        setState(() {
          _linkPreview = resp.data;
          _bskyInternalEmbed = null;
          _fetchingLink = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _linkPreview = null;
          _bskyInternalEmbed = null;
          _fetchingLink = false;
        });
      }
    }
  }

  void _removeLinkPreview() {
    setState(() {
      _linkPreview = null;
      _bskyInternalEmbed = null;
      _detectedUrl = null;
    });
  }

  /// Save current post to thread and clear fields for next post.
  void _addThreadPost() {
    final text = _controller.text.trim();
    if (text.isEmpty && _images.isEmpty) return;

    setState(() {
      _threadPosts.add(_ThreadEntry(
        text: text,
        images: List.from(_images),
      ));
      _controller.clear();
      _images.clear();
      _selectedGif = null;
      _gifAlt = '';
      _linkPreview = null;
      _bskyInternalEmbed = null;
      _detectedUrl = null;
    });
    _focusNode.requestFocus();
  }

  /// Remove a saved thread post and restore it for editing.
  void _removeThreadPost(int index) {
    setState(() => _threadPosts.removeAt(index));
  }

  /// Save current compose state as a draft.
  Future<void> _saveDraft() async {
    final text = _controller.text.trim();
    if (text.isEmpty && _images.isEmpty) return;

    final draft = ComposeDraft(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      text: text,
      imagePaths: _images.map((i) => i.file.path).toList(),
      adultLabel: _adultLabel,
      graphicMedia: _graphicMedia,
      lang: _postLang,
      disableQuoting: _disableQuoting,
      savedAt: DateTime.now(),
    );
    await ref.read(draftsProvider.notifier).saveDraft(draft);
  }

  /// Show drafts list.
  void _showDrafts() {
    final drafts = ref.read(draftsProvider);
    if (drafts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No drafts saved')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final palette = AppPaletteProvider.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AlfTokens.spaceLg),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Drafts',
                        style: AlfTypography.titleSm
                            .copyWith(color: palette.text),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        ref.read(draftsProvider.notifier).clearAll();
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        'Clear all',
                        style: AlfTypography.textXs
                            .copyWith(color: AlfColors.red3),
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.4,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: drafts.length,
                  itemBuilder: (_, i) {
                    final d = drafts[i];
                    return ListTile(
                      title: Text(
                        d.text.isEmpty ? '(images only)' : d.text,
                        style: AlfTypography.textSm
                            .copyWith(color: palette.text),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        _formatDraftDate(d.savedAt),
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight),
                      ),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline,
                            size: 18, color: palette.textLight),
                        onPressed: () {
                          ref
                              .read(draftsProvider.notifier)
                              .deleteDraft(d.id);
                          Navigator.pop(ctx);
                        },
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _restoreDraft(d);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _restoreDraft(ComposeDraft draft) {
    setState(() {
      _controller.text = draft.text;
      _controller.selection = TextSelection.collapsed(
        offset: draft.text.length,
      );
      _adultLabel = draft.adultLabel;
      _graphicMedia = draft.graphicMedia;
      _postLang = draft.lang;
      _disableQuoting = draft.disableQuoting;
      _images.clear();
      for (final path in draft.imagePaths) {
        if (_images.length < 4 && File(path).existsSync()) {
          _images.add(_ImageAttachment(file: XFile(path)));
        }
      }
      _selectedGif = null;
      _gifAlt = '';
      _linkPreview = null;
      _bskyInternalEmbed = null;
      _detectedUrl = null;
    });
    ref.read(draftsProvider.notifier).deleteDraft(draft.id);
  }

  String _formatDraftDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  /// Detect if the user is typing a @mention and trigger autocomplete.
  void _checkForMentionTrigger() {
    final text = _controller.text;
    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) {
      _hideTypeahead();
      return;
    }

    final cursorPos = selection.baseOffset;
    if (cursorPos <= 0) {
      _hideTypeahead();
      return;
    }

    // Walk backwards from cursor to find @.
    int atIndex = -1;
    for (int i = cursorPos - 1; i >= 0; i--) {
      final ch = text[i];
      if (ch == '@') {
        // Valid trigger: @ at start or preceded by whitespace.
        if (i == 0 || text[i - 1] == ' ' || text[i - 1] == '\n') {
          atIndex = i;
        }
        break;
      }
      if (ch == ' ' || ch == '\n') break;
    }

    if (atIndex == -1) {
      _hideTypeahead();
      return;
    }

    final query = text.substring(atIndex + 1, cursorPos);
    if (query.isEmpty) {
      _hideTypeahead();
      return;
    }

    _mentionStartIndex = atIndex;
    _currentMentionQuery = query;

    // Debounce the API call.
    _typeaheadDebounce?.cancel();
    _typeaheadDebounce = Timer(const Duration(milliseconds: 300), () {
      _fetchTypeahead(query);
    });
  }

  Future<void> _fetchTypeahead(String query) async {
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.actor.searchActorsTypeahead(q: query, limit: 6);
      if (mounted && _currentMentionQuery == query) {
        setState(() {
          _typeaheadResults = resp.data.actors;
          _showTypeahead = _typeaheadResults.isNotEmpty;
        });
      }
    } catch (_) {
      // Silently fail on autocomplete errors.
    }
  }

  void _selectMention(ProfileViewBasic profile) {
    // Store the handle→DID mapping.
    _mentionDids[profile.handle] = profile.did;

    // Replace the partial text with the full handle.
    final text = _controller.text;
    final before = text.substring(0, _mentionStartIndex);
    final cursorPos = _controller.selection.baseOffset;
    final after = text.substring(cursorPos);
    final mention = '@${profile.handle} ';
    final newText = '$before$mention$after';

    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: before.length + mention.length,
      ),
    );

    _hideTypeahead();
  }

  void _hideTypeahead() {
    if (_showTypeahead) {
      setState(() {
        _showTypeahead = false;
        _typeaheadResults = [];
      });
    }
    _typeaheadDebounce?.cancel();
  }

  Future<void> _pickImages() async {
    if (_images.length >= 4) return;
    final remaining = 4 - _images.length;
    final picked = await _picker.pickMultiImage(limit: remaining);
    if (picked.isNotEmpty) {
      setState(() {
        // Images, GIFs, and link cards are mutually exclusive.
        _selectedGif = null;
        _gifAlt = '';
        _linkPreview = null;
        _bskyInternalEmbed = null;
        _detectedUrl = null;
        for (final file in picked) {
          if (_images.length < 4) {
            _images.add(_ImageAttachment(file: file));
          }
        }
      });
    }
  }

  Future<void> _pickFromCamera() async {
    if (_images.length >= 4) return;
    final picked = await _picker.pickImage(source: ImageSource.camera);
    if (picked != null && mounted) {
      setState(() {
        // Images, GIFs, and link cards are mutually exclusive.
        _selectedGif = null;
        _gifAlt = '';
        _linkPreview = null;
        _bskyInternalEmbed = null;
        _detectedUrl = null;
        if (_images.length < 4) {
          _images.add(_ImageAttachment(file: picked));
        }
      });
    }
  }

  /// Paste image from clipboard. Checks for image URLs and downloads them.
  Future<void> _pasteFromClipboard() async {
    if (_images.length >= 4) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';

      // Check if clipboard contains an image URL.
      final imageUrlRegex = RegExp(
        r'^https?://\S+\.(jpg|jpeg|png|gif|webp|bmp)(\?[^\s]*)?$',
        caseSensitive: false,
      );

      if (imageUrlRegex.hasMatch(text)) {
        // Download the image.
        final httpClient = HttpClient();
        try {
          final request = await httpClient.getUrl(Uri.parse(text));
          final response = await request.close();
          if (response.statusCode == 200) {
            final bytes = await response.fold<List<int>>(
              <int>[],
              (prev, chunk) => prev..addAll(chunk),
            );
            // Write to a temp file.
            final tempDir = Directory.systemTemp;
            final ext = text.split('.').last.split('?').first;
            final tempFile = File(
              '${tempDir.path}/clipboard_${DateTime.now().millisecondsSinceEpoch}.$ext',
            );
            await tempFile.writeAsBytes(bytes);

            if (mounted) {
              setState(() {
                _selectedGif = null;
                _gifAlt = '';
                _linkPreview = null;
                _bskyInternalEmbed = null;
                _detectedUrl = null;
                if (_images.length < 4) {
                  _images.add(_ImageAttachment(file: XFile(tempFile.path)));
                }
              });
            }
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Failed to download image from URL')),
              );
            }
          }
        } finally {
          httpClient.close();
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No image URL found in clipboard')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Paste failed: $e')),
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  Future<void> _cropImage(int index) async {
    final attachment = _images[index];
    final cropped = await ImageCropper().cropImage(
      sourcePath: attachment.file.path,
      uiSettings: [
        IOSUiSettings(
          title: 'Crop Image',
          aspectRatioPresets: [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.square,
            CropAspectRatioPreset.ratio16x9,
            CropAspectRatioPreset.ratio4x3,
          ],
        ),
      ],
    );
    if (cropped != null && mounted) {
      setState(() {
        _images[index] = _ImageAttachment(file: XFile(cropped.path))
          ..alt = attachment.alt;
      });
    }
  }

  Future<void> _editAltText(int index) async {
    final attachment = _images[index];
    final controller = TextEditingController(text: attachment.alt);
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        final palette = AppPaletteProvider.of(context);
        return AlertDialog(
          title: const Text('Alt text'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Describe this image...',
              hintStyle: TextStyle(color: palette.textLight),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (result != null) {
      setState(() => _images[index].alt = result);
    }
  }

  Future<void> _pickGif() async {
    final gif = await showGifPicker(context);
    if (gif != null && mounted) {
      setState(() {
        _selectedGif = gif;
        _gifAlt = gif.contentDescription;
        // GIFs, images, and link cards are mutually exclusive.
        _images.clear();
        _linkPreview = null;
        _bskyInternalEmbed = null;
        _detectedUrl = null;
      });
    }
  }

  void _removeGif() {
    setState(() {
      _selectedGif = null;
      _gifAlt = '';
    });
  }

  Future<void> _pickVideo() async {
    final picked = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 3),
    );
    if (picked != null && mounted) {
      // Check file size (100MB limit).
      final size = await File(picked.path).length();
      if (size > 100 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Video too large (max 100MB)')),
          );
        }
        return;
      }
      setState(() {
        _selectedVideo = picked;
        _videoAlt = '';
        // Video is mutually exclusive with images, GIFs, link cards.
        _images.clear();
        _selectedGif = null;
        _gifAlt = '';
        _linkPreview = null;
        _bskyInternalEmbed = null;
        _detectedUrl = null;
      });
    }
  }

  void _removeVideo() {
    setState(() {
      _selectedVideo = null;
      _videoAlt = '';
      _videoCaptionPath = null;
      _videoCaptionLang = 'en';
    });
  }

  /// Show dialog to add captions (VTT/SRT file) to the selected video.
  Future<void> _addVideoCaptions() async {
    final result = await showDialog<(String, String)?>(
      context: context,
      builder: (ctx) {
        final palette = AppPaletteProvider.of(ctx);
        final pathCtrl = TextEditingController(text: _videoCaptionPath ?? '');
        var lang = _videoCaptionLang;
        return StatefulBuilder(builder: (ctx, setDlg) {
          return AlertDialog(
            title: const Text('Video Captions'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add a VTT or SRT caption file for accessibility.',
                    style: AlfTypography.textSm.copyWith(color: palette.textLight)),
                const SizedBox(height: AlfTokens.spaceMd),
                TextField(
                  controller: pathCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Caption file path',
                    border: OutlineInputBorder(),
                    hintText: '/path/to/captions.vtt',
                    helperText: 'Supports .vtt and .srt files',
                  ),
                ),
                const SizedBox(height: AlfTokens.spaceMd),
                DropdownButtonFormField<String>(
                  value: lang,
                  decoration: const InputDecoration(
                    labelText: 'Caption language',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'es', child: Text('Spanish')),
                    DropdownMenuItem(value: 'fr', child: Text('French')),
                    DropdownMenuItem(value: 'de', child: Text('German')),
                    DropdownMenuItem(value: 'ja', child: Text('Japanese')),
                    DropdownMenuItem(value: 'ko', child: Text('Korean')),
                    DropdownMenuItem(value: 'pt', child: Text('Portuguese')),
                    DropdownMenuItem(value: 'zh', child: Text('Chinese')),
                    DropdownMenuItem(value: 'ar', child: Text('Arabic')),
                    DropdownMenuItem(value: 'it', child: Text('Italian')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDlg(() => lang = val);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              if (_videoCaptionPath != null)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, ('', '')),
                  child: Text('Remove', style: TextStyle(color: AlfColors.red3)),
                ),
              TextButton(
                onPressed: () {
                  final path = pathCtrl.text.trim();
                  if (path.isEmpty) { Navigator.pop(ctx); return; }
                  if (!path.endsWith('.vtt') && !path.endsWith('.srt')) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Only .vtt and .srt files are supported')),
                    );
                    return;
                  }
                  Navigator.pop(ctx, (path, lang));
                },
                child: const Text('Save'),
              ),
            ],
          );
        });
      },
    );
    if (result != null) {
      final (path, lang) = result;
      setState(() {
        if (path.isEmpty) {
          _videoCaptionPath = null;
          _videoCaptionLang = 'en';
        } else {
          _videoCaptionPath = path;
          _videoCaptionLang = lang;
        }
      });
    }
  }

  Future<void> _editVideoAlt() async {
    final controller = TextEditingController(text: _videoAlt);
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        final palette = AppPaletteProvider.of(context);
        return AlertDialog(
          title: const Text('Video description'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Describe this video for accessibility...',
              hintStyle: TextStyle(color: palette.textLight),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (result != null) {
      setState(() => _videoAlt = result);
    }
  }

  void _onEmojiSelected(Category? category, Emoji emoji) {
    final text = _controller.text;
    final selection = _controller.selection;
    final cursorPos = selection.isValid && selection.isCollapsed
        ? selection.baseOffset
        : text.length;
    final newText =
        text.substring(0, cursorPos) + emoji.emoji + text.substring(cursorPos);
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: cursorPos + emoji.emoji.length,
      ),
    );
  }

  void _toggleEmojiPicker() {
    setState(() {
      _showEmojiPicker = !_showEmojiPicker;
      if (_showEmojiPicker) {
        _focusNode.unfocus();
      } else {
        _focusNode.requestFocus();
      }
    });
  }

  void _showThreadgatePicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final palette = AppPaletteProvider.of(ctx);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AlfTokens.spaceSm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceLg,
                        vertical: AlfTokens.spaceSm,
                      ),
                      child: Text(
                        'Who can reply?',
                        style: AlfTypography.titleSm.copyWith(
                          color: palette.text,
                        ),
                      ),
                    ),
                    for (final option in ThreadgateOption.values)
                      if (option == ThreadgateOption.everyone)
                        RadioListTile<bool>(
                          value: true,
                          groupValue:
                              _threadgate.contains(ThreadgateOption.everyone),
                          title: Row(
                            children: [
                              Icon(option.icon, size: 20, color: palette.icon),
                              const SizedBox(width: AlfTokens.spaceSm),
                              Text(option.label),
                            ],
                          ),
                          onChanged: (_) {
                            setSheetState(() {
                              _threadgate = {ThreadgateOption.everyone};
                            });
                            setState(() {});
                          },
                        )
                      else
                        CheckboxListTile(
                          value: _threadgate.contains(option),
                          title: Row(
                            children: [
                              Icon(option.icon, size: 20, color: palette.icon),
                              const SizedBox(width: AlfTokens.spaceSm),
                              Text(option.label),
                            ],
                          ),
                          onChanged: (checked) {
                            setSheetState(() {
                              if (checked == true) {
                                _threadgate.remove(ThreadgateOption.everyone);
                                _threadgate.add(option);
                              } else {
                                _threadgate.remove(option);
                                if (_threadgate.isEmpty) {
                                  _threadgate = {ThreadgateOption.everyone};
                                }
                              }
                            });
                            setState(() {});
                          },
                        ),
                    const SizedBox(height: AlfTokens.spaceSm),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        final palette = AppPaletteProvider.of(ctx);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AlfTokens.spaceLg),
                child: Text(
                  'Post language',
                  style: AlfTypography.titleSm.copyWith(color: palette.text),
                ),
              ),
              ...List.generate(_commonLanguages.length, (i) {
                final (code, label) = _commonLanguages[i];
                return RadioListTile<String>(
                  value: code,
                  groupValue: _postLang,
                  title: Text(label),
                  subtitle: Text(code,
                      style: AlfTypography.textXs
                          .copyWith(color: palette.textLight)),
                  onChanged: (val) {
                    setState(() => _postLang = val!);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
    );
  }

  void _showSelfLabelsPicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final palette = AppPaletteProvider.of(ctx);
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AlfTokens.spaceLg),
                    child: Text(
                      'Content warning',
                      style:
                          AlfTypography.titleSm.copyWith(color: palette.text),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceLg),
                    child: Text(
                      'Adult content',
                      style: AlfTypography.textSmBold
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                  RadioListTile<String?>(
                    value: null,
                    groupValue: _adultLabel,
                    title: const Text('None'),
                    onChanged: (val) {
                      setState(() => _adultLabel = val);
                      setSheetState(() {});
                    },
                  ),
                  RadioListTile<String?>(
                    value: 'sexual',
                    groupValue: _adultLabel,
                    title: const Text('Suggestive'),
                    subtitle: Text('Does not include nudity',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight)),
                    onChanged: (val) {
                      setState(() => _adultLabel = val);
                      setSheetState(() {});
                    },
                  ),
                  RadioListTile<String?>(
                    value: 'nudity',
                    groupValue: _adultLabel,
                    title: const Text('Nudity'),
                    subtitle: Text('Artistic or non-sexual nudity',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight)),
                    onChanged: (val) {
                      setState(() => _adultLabel = val);
                      setSheetState(() {});
                    },
                  ),
                  RadioListTile<String?>(
                    value: 'porn',
                    groupValue: _adultLabel,
                    title: const Text('Adult'),
                    subtitle: Text('Sexual activity or erotic nudity',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight)),
                    onChanged: (val) {
                      setState(() => _adultLabel = val);
                      setSheetState(() {});
                    },
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceLg),
                    child: Text(
                      'Other',
                      style: AlfTypography.textSmBold
                          .copyWith(color: palette.textLight),
                    ),
                  ),
                  CheckboxListTile(
                    value: _graphicMedia,
                    title: const Text('Graphic media'),
                    subtitle: Text(
                        'Explicit or potentially disturbing media',
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight)),
                    onChanged: (val) {
                      setState(() => _graphicMedia = val ?? false);
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: AlfTokens.spaceLg),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Build UFeedPostLabels from the selected self-labels.
  UFeedPostLabels? _buildSelfLabels() {
    final labels = <SelfLabel>[];
    if (_adultLabel != null) {
      labels.add(SelfLabel(val: _adultLabel!));
    }
    if (_graphicMedia) {
      labels.add(const SelfLabel(val: 'graphic-media'));
    }
    if (labels.isEmpty) return null;
    return UFeedPostLabels.selfLabels(
      data: SelfLabels(values: labels),
    );
  }

  Future<UFeedPostEmbed?> _buildVideoEmbed(dynamic bsky) async {
    if (_selectedVideo == null) return null;

    final videoBytes = await File(_selectedVideo!.path).readAsBytes();

    // Get service auth token then upload.
    final auth = await bsky.video.getUploadVideoAuth();
    final uploadResp = await bsky.video.uploadVideoWithAuthToken(
      auth.data.token,
      bytes: videoBytes,
    );

    // Poll for processing completion.
    var jobStatus = uploadResp.data as JobStatus;
    while (jobStatus.state.knownValue !=
            KnownJobStatusState.jOB_STATE_COMPLETED &&
        jobStatus.state.knownValue !=
            KnownJobStatusState.jOB_STATE_FAILED) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final statusResp =
          await bsky.video.getJobStatus(jobId: jobStatus.jobId);
      jobStatus = statusResp.data.jobStatus;
    }

    if (jobStatus.state.knownValue == KnownJobStatusState.jOB_STATE_FAILED) {
      throw Exception(jobStatus.error ?? 'Video processing failed');
    }

    if (jobStatus.blob == null) {
      throw Exception('Video processing succeeded but no blob returned');
    }

    // TODO: When the Bluesky video upload API supports captions/subtitles,
    // attach _videoCaptionPath and _videoCaptionLang here.
    // The caption file would need to be uploaded as a blob and referenced
    // in the EmbedVideo captions field with the language code.
    // For now, caption data is stored in state but not yet sent to the API.

    return UFeedPostEmbed.embedVideo(
      data: EmbedVideo(
        video: jobStatus.blob!,
        alt: _videoAlt.isNotEmpty ? _videoAlt : null,
      ),
    );
  }

  Future<UFeedPostEmbed?> _buildGifEmbed(dynamic bsky) async {
    final gif = _selectedGif!;
    final httpClient = HttpClient();
    try {
      final request = await httpClient.getUrl(Uri.parse(gif.previewUrl));
      final response = await request.close();
      final thumbByteList = await response.fold<List<int>>(
        <int>[],
        (prev, chunk) => prev..addAll(chunk),
      );
      final thumbBytes = Uint8List.fromList(thumbByteList);
      final thumbResp = await bsky.atproto.repo.uploadBlob(bytes: thumbBytes);
      return UFeedPostEmbed.embedExternal(
        data: EmbedExternal(
          external: EmbedExternalExternal(
            uri: gif.embedUri,
            title: gif.contentDescription,
            description: 'GIF: ${gif.contentDescription}',
            thumb: thumbResp.data.blob,
          ),
        ),
      );
    } finally {
      httpClient.close();
    }
  }

  Future<UFeedPostEmbed?> _buildLinkEmbed(dynamic bsky) async {
    final lp = _linkPreview!;
    Blob? thumbBlob;
    if (lp.image != null && lp.image!.isNotEmpty) {
      try {
        final httpClient = HttpClient();
        try {
          final request = await httpClient.getUrl(Uri.parse(lp.image!));
          final response = await request.close();
          final thumbByteList = await response.fold<List<int>>(
            <int>[],
            (prev, chunk) => prev..addAll(chunk),
          );
          final thumbBytes = Uint8List.fromList(thumbByteList);
          final thumbResp =
              await bsky.atproto.repo.uploadBlob(bytes: thumbBytes);
          thumbBlob = thumbResp.data.blob;
        } finally {
          httpClient.close();
        }
      } catch (_) {}
    }
    return UFeedPostEmbed.embedExternal(
      data: EmbedExternal(
        external: EmbedExternalExternal(
          uri: _detectedUrl!,
          title: lp.title ?? '',
          description: lp.description ?? '',
          thumb: thumbBlob,
        ),
      ),
    );
  }

  /// Build an external embed for a Bluesky internal URL (feed/list/starter pack).
  /// Uses the resolved metadata from _bskyInternalEmbed for the card content.
  Future<UFeedPostEmbed?> _buildBskyInternalLinkEmbed(dynamic bsky) async {
    final embed = _bskyInternalEmbed!;
    Blob? thumbBlob;

    // Try to upload the avatar as the thumbnail if available.
    if (embed.avatar != null && embed.avatar!.isNotEmpty) {
      try {
        final httpClient = HttpClient();
        try {
          final request = await httpClient.getUrl(Uri.parse(embed.avatar!));
          final response = await request.close();
          final thumbByteList = await response.fold<List<int>>(
            <int>[],
            (prev, chunk) => prev..addAll(chunk),
          );
          final thumbBytes = Uint8List.fromList(thumbByteList);
          final thumbResp =
              await bsky.atproto.repo.uploadBlob(bytes: thumbBytes);
          thumbBlob = thumbResp.data.blob;
        } finally {
          httpClient.close();
        }
      } catch (_) {}
    }

    return UFeedPostEmbed.embedExternal(
      data: EmbedExternal(
        external: EmbedExternalExternal(
          uri: _detectedUrl!,
          title: embed.title,
          description: embed.description ?? '',
          thumb: thumbBlob,
        ),
      ),
    );
  }

  Future<UFeedPostEmbed?> _buildImageEmbed(
      dynamic bsky, List<_ImageAttachment> images) async {
    final imageEntries = <EmbedImagesImage>[];
    for (final attachment in images) {
      final bytes = await File(attachment.file.path).readAsBytes();
      final resp = await bsky.atproto.repo.uploadBlob(bytes: bytes);
      imageEntries.add(EmbedImagesImage(
        image: resp.data.blob,
        alt: attachment.alt,
      ));
    }
    return UFeedPostEmbed.embedImages(
      data: EmbedImages(images: imageEntries),
    );
  }

  Future<void> _post() async {
    final text = _controller.text.trim();
    if (text.isEmpty && _images.isEmpty && _selectedGif == null &&
        _selectedVideo == null && _threadPosts.isEmpty) return;
    if (_graphemeCount > _maxGraphemes) return;

    setState(() => _posting = true);

    try {
      final bsky = ref.read(blueskyProvider);

      // Build all posts to publish (saved thread entries + current).
      final allPosts = <_ThreadEntry>[
        ..._threadPosts,
        if (text.isNotEmpty || _images.isNotEmpty || _selectedGif != null ||
            _selectedVideo != null)
          _ThreadEntry(text: text, images: List.from(_images)),
      ];
      if (allPosts.isEmpty) return;

      // Resolve any mentions across all posts.
      for (final entry in allPosts) {
        await _resolveUnknownMentions(entry.text, bsky);
      }

      // Build reply ref for the first post (if replying).
      ReplyRef? reply;
      RepoStrongRef? rootRef;
      if (widget.replyTo != null) {
        final parent = widget.replyTo!;
        final parentRef = RepoStrongRef(uri: parent.uri, cid: parent.cid);
        final replyRecord = parent.record;
        if (replyRecord['reply'] != null) {
          final rootData =
              replyRecord['reply'] as Map<String, dynamic>? ?? {};
          final rootUri = rootData['root']?['uri'] as String?;
          final rootCid = rootData['root']?['cid'] as String?;
          if (rootUri != null && rootCid != null) {
            rootRef = RepoStrongRef(
              uri: AtUri(rootUri),
              cid: rootCid,
            );
          } else {
            rootRef = parentRef;
          }
        } else {
          rootRef = parentRef;
        }
        reply = ReplyRef(root: rootRef, parent: parentRef);
      }

      // Publish each post in sequence.
      RepoStrongRef? firstPostRef; // root of the thread
      RepoStrongRef? prevPostRef; // parent for next post

      for (var i = 0; i < allPosts.length; i++) {
        final entry = allPosts[i];
        final isFirst = i == 0;
        final isLast = i == allPosts.length - 1;

        // Parse facets from this post's text.
        final facets = _extractFacets(entry.text);

        // Build embed (only last post gets link card/GIF/video embed).
        UFeedPostEmbed? embed;
        if (isLast && _selectedVideo != null) {
          embed = await _buildVideoEmbed(bsky);
        } else if (isLast && _selectedGif != null) {
          embed = await _buildGifEmbed(bsky);
        } else if (isLast && _bskyInternalEmbed != null && _detectedUrl != null) {
          embed = await _buildBskyInternalLinkEmbed(bsky);
        } else if (isLast && _linkPreview != null && _detectedUrl != null) {
          embed = await _buildLinkEmbed(bsky);
        } else if (entry.images.isNotEmpty) {
          embed = await _buildImageEmbed(bsky, entry.images);
        }

        // Wrap with quote post embed on the first post.
        if (isFirst && _quotePost != null) {
          final quoteRecord = EmbedRecord(
            record: RepoStrongRef(
              uri: _quotePost!.uri,
              cid: _quotePost!.cid,
            ),
          );
          if (embed != null &&
              (embed.isEmbedImages ||
                  embed.isEmbedVideo ||
                  embed.isEmbedExternal)) {
            // Combine media + quote into recordWithMedia.
            final UEmbedRecordWithMediaMedia media;
            if (embed.isEmbedImages) {
              media = UEmbedRecordWithMediaMedia.embedImages(
                data: embed.embedImages!,
              );
            } else if (embed.isEmbedVideo) {
              media = UEmbedRecordWithMediaMedia.embedVideo(
                data: embed.embedVideo!,
              );
            } else {
              media = UEmbedRecordWithMediaMedia.embedExternal(
                data: embed.embedExternal!,
              );
            }
            embed = UFeedPostEmbed.embedRecordWithMedia(
              data: EmbedRecordWithMedia(
                record: quoteRecord,
                media: media,
              ),
            );
          } else {
            embed = UFeedPostEmbed.embedRecord(data: quoteRecord);
          }
        }

        // Build reply ref for thread continuation.
        ReplyRef? postReply = isFirst ? reply : null;
        if (!isFirst && prevPostRef != null) {
          postReply = ReplyRef(
            root: firstPostRef ?? prevPostRef,
            parent: prevPostRef,
          );
        }

        final resp = await bsky.feed.post.create(
          text: entry.text,
          facets: facets.isNotEmpty ? facets : null,
          embed: embed,
          reply: postReply,
          langs: [_postLang],
          labels: isFirst ? _buildSelfLabels() : null,
        );

        final postRef = RepoStrongRef(
          uri: AtUri(resp.data.uri.toString()),
          cid: resp.data.cid,
        );
        firstPostRef ??= postRef;
        prevPostRef = postRef;

        // Threadgate and postgate only for the first post.
        if (isFirst) {
          if (!_threadgate.contains(ThreadgateOption.everyone)) {
            final postUri = AtUri(resp.data.uri.toString());
            final allow = <UFeedThreadgateAllow>[];
            for (final option in _threadgate) {
              switch (option) {
                case ThreadgateOption.mentioned:
                  allow.add(UFeedThreadgateAllow.mentionRule(
                    data: const MentionRule(),
                  ));
                case ThreadgateOption.followers:
                  allow.add(UFeedThreadgateAllow.followerRule(
                    data: const FollowerRule(),
                  ));
                case ThreadgateOption.following:
                  allow.add(UFeedThreadgateAllow.followingRule(
                    data: const FollowingRule(),
                  ));
                case ThreadgateOption.everyone:
                  break;
              }
            }
            await bsky.feed.threadgate.create(
              post: postUri,
              allow: allow,
              rkey: postUri.rkey,
            );
          }

          if (_disableQuoting) {
            final postUri = AtUri(resp.data.uri.toString());
            await bsky.feed.postgate.create(
              post: postUri,
              embeddingRules: [
                UFeedPostgateEmbeddingRules.disableRule(
                  data: const DisableRule(),
                ),
              ],
              rkey: postUri.rkey,
            );
          }
        }
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to post: $e')),
        );
        setState(() => _posting = false);
      }
    }
  }

  /// Resolve handles to DIDs for any mentions not already in _mentionDids.
  Future<void> _resolveUnknownMentions(String text, dynamic bsky) async {
    final mentionRegex = RegExp(
        r'@([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+)');
    for (final match in mentionRegex.allMatches(text)) {
      final handle = match.group(1)!;
      if (!_mentionDids.containsKey(handle)) {
        try {
          final resp =
              await bsky.atproto.identity.resolveHandle(handle: handle);
          _mentionDids[handle] = resp.data.did;
        } catch (_) {
          // If resolution fails, skip this mention facet (will be excluded).
        }
      }
    }
  }

  /// Extract facets (mentions, hashtags, links) from text.
  List<RichtextFacet> _extractFacets(String text) {
    final facets = <RichtextFacet>[];

    // Mentions: @handle.bsky.social
    final mentionRegex = RegExp(
        r'@([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+)');
    for (final match in mentionRegex.allMatches(text)) {
      final handle = match.group(1)!;
      final did = _mentionDids[handle];
      if (did == null) continue; // Skip unresolved mentions.
      final byteStart = utf8.encode(text.substring(0, match.start)).length;
      final byteEnd = utf8.encode(text.substring(0, match.end)).length;
      facets.add(RichtextFacet(
        index: RichtextFacetByteSlice(
          byteStart: byteStart,
          byteEnd: byteEnd,
        ),
        features: [
          URichtextFacetFeatures.richtextFacetMention(
            data: RichtextFacetMention(did: did),
          ),
        ],
      ));
    }

    // Hashtags: #tag
    final hashtagRegex = RegExp(r'(?<!\w)#(\w+)');
    for (final match in hashtagRegex.allMatches(text)) {
      final byteStart = utf8.encode(text.substring(0, match.start)).length;
      final byteEnd = utf8.encode(text.substring(0, match.end)).length;
      facets.add(RichtextFacet(
        index: RichtextFacetByteSlice(
          byteStart: byteStart,
          byteEnd: byteEnd,
        ),
        features: [
          URichtextFacetFeatures.richtextFacetTag(
            data: RichtextFacetTag(tag: match.group(1)!),
          ),
        ],
      ));
    }

    // URLs: https://... or http://...
    final urlRegex = RegExp(r'https?://[^\s]+');
    for (final match in urlRegex.allMatches(text)) {
      final byteStart = utf8.encode(text.substring(0, match.start)).length;
      final byteEnd = utf8.encode(text.substring(0, match.end)).length;
      facets.add(RichtextFacet(
        index: RichtextFacetByteSlice(
          byteStart: byteStart,
          byteEnd: byteEnd,
        ),
        features: [
          URichtextFacetFeatures.richtextFacetLink(
            data: RichtextFacetLink(uri: match.group(0)!),
          ),
        ],
      ));
    }

    return facets;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);
    final remaining = _maxGraphemes - _graphemeCount;
    final overLimit = remaining < 0;

    // Threadgate label for the bottom bar.
    final threadgateLabel = _threadgate.contains(ThreadgateOption.everyone)
        ? 'Everyone'
        : _threadgate.map((o) => o.label).join(', ');

    // Language label.
    final langLabel = _commonLanguages
        .where((l) => l.$1 == _postLang)
        .map((l) => l.$2)
        .firstOrNull ?? _postLang;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _posting
              ? null
              : () async {
                  // Auto-save draft if there's content.
                  if (_controller.text.trim().isNotEmpty ||
                      _images.isNotEmpty) {
                    await _saveDraft();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Draft saved'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    }
                  }
                  if (mounted) Navigator.pop(context);
                },
          icon: const Icon(Icons.close),
        ),
        actions: [
          // Drafts button
          IconButton(
            onPressed: _posting ? null : _showDrafts,
            icon: const Icon(Icons.drafts_outlined),
            tooltip: 'Drafts',
          ),
          Padding(
            padding: const EdgeInsets.only(right: AlfTokens.spaceSm),
            child: FilledButton(
              onPressed:
                  _posting || (_controller.text.trim().isEmpty && _images.isEmpty && _selectedGif == null && _selectedVideo == null && _threadPosts.isEmpty && _quotePost == null) || overLimit
                      ? null
                      : _post,
              style: FilledButton.styleFrom(
                backgroundColor: AlfColors.brandBlue,
                disabledBackgroundColor: AlfColors.brandBlue.withAlpha(100),
              ),
              child: _posting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.replyTo != null
                          ? 'Reply'
                          : _threadPosts.isEmpty
                              ? 'Post'
                              : 'Post (${_threadPosts.length + 1})',
                      style: AlfTypography.textSmBold
                          .copyWith(color: AlfColors.white),
                    ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Reply-to context
          if (widget.replyTo != null)
            _ReplyToContext(post: widget.replyTo!, palette: palette),
          // Previous thread posts
          if (_threadPosts.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 120),
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: AlfTokens.spaceLg,
                  vertical: AlfTokens.spaceXs,
                ),
                itemCount: _threadPosts.length,
                itemBuilder: (_, i) {
                  final entry = _threadPosts[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: AlfTokens.spaceXs),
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
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AlfColors.brandBlue,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: AlfTypography.textXs.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: AlfTokens.spaceSm),
                        Expanded(
                          child: Text(
                            entry.text,
                            style: AlfTypography.textXs
                                .copyWith(color: palette.text),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (entry.images.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                                left: AlfTokens.spaceXs),
                            child: Icon(
                              Icons.image,
                              size: 14,
                              color: palette.textLight,
                            ),
                          ),
                        GestureDetector(
                          onTap: () => _removeThreadPost(i),
                          child: Padding(
                            padding: const EdgeInsets.only(
                                left: AlfTokens.spaceXs),
                            child: Icon(
                              Icons.close,
                              size: 14,
                              color: palette.textLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          // Text input + autocomplete overlay
          Expanded(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AlfTokens.spaceLg,
                  ),
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style:
                        AlfTypography.postTextLg.copyWith(color: palette.text),
                    decoration: InputDecoration(
                      hintText: widget.replyTo != null
                          ? 'Write your reply...'
                          : "What's up?",
                      hintStyle: AlfTypography.postTextLg
                          .copyWith(color: palette.textLight),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                // Mention autocomplete dropdown.
                if (_showTypeahead)
                  Positioned(
                    left: AlfTokens.spaceLg,
                    right: AlfTokens.spaceLg,
                    top: 0,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(AlfTokens.radiusMd),
                      color: palette.background,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _typeaheadResults.map((profile) {
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundImage: profile.avatar != null
                                  ? CachedNetworkImageProvider(profile.avatar!)
                                  : null,
                              child: profile.avatar == null
                                  ? const Icon(Icons.person, size: 16)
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
                            dense: true,
                            onTap: () => _selectMention(profile),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Image preview strip
          if (_images.isNotEmpty)
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AlfTokens.spaceLg,
                ),
                itemCount: _images.length,
                itemBuilder: (context, index) {
                  final attachment = _images[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: AlfTokens.spaceSm),
                    child: Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _editAltText(index),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                                AlfTokens.radiusSm),
                            child: Image.file(
                              File(attachment.file.path),
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _removeImage(index),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: GestureDetector(
                            onTap: () => _cropImage(index),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.crop,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        if (attachment.alt.isNotEmpty)
                          Positioned(
                            bottom: 4,
                            left: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius:
                                    BorderRadius.circular(AlfTokens.radiusXs),
                              ),
                              child: const Text(
                                'ALT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          // GIF preview
          if (_selectedGif != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                    child: CachedNetworkImage(
                      imageUrl: _selectedGif!.tinygifUrl,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: _removeGif,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'GIF',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // Video preview
          if (_selectedVideo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
              child: Stack(
                children: [
                  Container(
                    height: 160,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius:
                          BorderRadius.circular(AlfTokens.radiusSm),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam,
                            size: 40,
                            color: Colors.white54,
                          ),
                          const SizedBox(height: AlfTokens.spaceXs),
                          Text(
                            _selectedVideo!.name,
                            style: AlfTypography.textXs
                                .copyWith(color: Colors.white70),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_videoAlt.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(
                                  top: AlfTokens.spaceXs),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'ALT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: _removeVideo,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: _editVideoAlt,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _videoAlt.isEmpty ? '+ ALT' : 'ALT',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: _addVideoCaptions,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _videoCaptionPath != null
                                  ? AlfColors.brandBlue.withAlpha(180)
                                  : Colors.black54,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.closed_caption,
                                    size: 12, color: Colors.white),
                                const SizedBox(width: 2),
                                Text(
                                  _videoCaptionPath != null
                                      ? 'CC (${_videoCaptionLang.toUpperCase()})'
                                      : '+ CC',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          // Bluesky internal embed preview (feed/list/starter pack).
          if (_bskyInternalEmbed != null && _images.isEmpty && _selectedGif == null)
            _BskyInternalEmbedPreview(
              embed: _bskyInternalEmbed!,
              palette: palette,
              onRemove: _removeLinkPreview,
            )
          // Link card preview
          else if (_linkPreview != null && _images.isEmpty && _selectedGif == null)
            _LinkCardPreview(
              preview: _linkPreview!,
              url: _detectedUrl!,
              palette: palette,
              onRemove: _removeLinkPreview,
            )
          else if (_fetchingLink && _images.isEmpty && _selectedGif == null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlfTokens.spaceLg,
                vertical: AlfTokens.spaceSm,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: palette.textLight,
                    ),
                  ),
                  const SizedBox(width: AlfTokens.spaceSm),
                  Text(
                    'Fetching link preview...',
                    style: AlfTypography.textXs
                        .copyWith(color: palette.textLight),
                  ),
                ],
              ),
            ),
          // Quote post preview
          if (_quotePost != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AlfTokens.spaceLg,
                vertical: AlfTokens.spaceXs,
              ),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: palette.border),
                  borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                ),
                padding: const EdgeInsets.all(AlfTokens.spaceSm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 8,
                                backgroundImage: _quotePost!.author.avatar !=
                                        null
                                    ? CachedNetworkImageProvider(
                                        _quotePost!.author.avatar!)
                                    : null,
                                child: _quotePost!.author.avatar == null
                                    ? const Icon(Icons.person, size: 8)
                                    : null,
                              ),
                              const SizedBox(width: AlfTokens.spaceXs),
                              Flexible(
                                child: Text(
                                  _quotePost!.author.displayName ??
                                      _quotePost!.author.handle,
                                  style: AlfTypography.textXsBold
                                      .copyWith(color: palette.text),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AlfTokens.spaceXs),
                              Flexible(
                                child: Text(
                                  '@${_quotePost!.author.handle}',
                                  style: AlfTypography.textXs
                                      .copyWith(color: palette.textLight),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (_quotePost!.record['text'] != null &&
                              (_quotePost!.record['text'] as String)
                                  .isNotEmpty)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: AlfTokens.spaceXs),
                              child: Text(
                                _quotePost!.record['text'] as String,
                                style: AlfTypography.textSm
                                    .copyWith(color: palette.text),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _quotePost = null),
                      child: Padding(
                        padding:
                            const EdgeInsets.only(left: AlfTokens.spaceSm),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: palette.textLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Bottom bar
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.border)),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AlfTokens.spaceSm,
              vertical: AlfTokens.spaceXs,
            ),
            child: Row(
              children: [
                // Image picker (gallery)
                IconButton(
                  onPressed: _images.length < 4 && _selectedGif == null &&
                          _selectedVideo == null
                      ? _pickImages
                      : null,
                  icon: Icon(
                    Icons.image_outlined,
                    color: _images.length < 4 && _selectedGif == null &&
                            _selectedVideo == null
                        ? AlfColors.brandBlue
                        : palette.textLight,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                ),
                // Camera capture
                IconButton(
                  onPressed: _images.length < 4 && _selectedGif == null &&
                          _selectedVideo == null
                      ? _pickFromCamera
                      : null,
                  icon: Icon(
                    Icons.camera_alt_outlined,
                    color: _images.length < 4 && _selectedGif == null &&
                            _selectedVideo == null
                        ? AlfColors.brandBlue
                        : palette.textLight,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                ),
                // Paste from clipboard
                IconButton(
                  onPressed: _images.length < 4 && _selectedGif == null &&
                          _selectedVideo == null
                      ? _pasteFromClipboard
                      : null,
                  icon: Icon(
                    Icons.content_paste,
                    color: _images.length < 4 && _selectedGif == null &&
                            _selectedVideo == null
                        ? AlfColors.brandBlue
                        : palette.textLight,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  tooltip: 'Paste image from clipboard',
                ),
                // GIF picker
                IconButton(
                  onPressed: _images.isEmpty && _selectedGif == null &&
                          _selectedVideo == null
                      ? _pickGif
                      : null,
                  icon: Icon(
                    Icons.gif_box_outlined,
                    color: _images.isEmpty && _selectedGif == null &&
                            _selectedVideo == null
                        ? AlfColors.brandBlue
                        : palette.textLight,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                ),
                // Video picker
                IconButton(
                  onPressed: _images.isEmpty && _selectedGif == null &&
                          _selectedVideo == null
                      ? _pickVideo
                      : null,
                  icon: Icon(
                    Icons.videocam_outlined,
                    color: _images.isEmpty && _selectedGif == null &&
                            _selectedVideo == null
                        ? AlfColors.brandBlue
                        : palette.textLight,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                ),
                // Emoji picker toggle
                IconButton(
                  onPressed: _toggleEmojiPicker,
                  icon: Icon(
                    _showEmojiPicker
                        ? Icons.keyboard
                        : Icons.emoji_emotions_outlined,
                    color: AlfColors.brandBlue,
                  ),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                ),
                // Add post to thread (only for new posts)
                if (widget.replyTo == null)
                  IconButton(
                    onPressed: _controller.text.trim().isNotEmpty ||
                            _images.isNotEmpty
                        ? _addThreadPost
                        : null,
                    icon: Icon(
                      Icons.add_circle_outline,
                      color: _controller.text.trim().isNotEmpty ||
                              _images.isNotEmpty
                          ? AlfColors.brandBlue
                          : palette.textLight,
                    ),
                    iconSize: 22,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    padding: EdgeInsets.zero,
                    tooltip: 'Add post to thread',
                  ),
                // Threadgate picker (only for new posts, not replies)
                if (widget.replyTo == null)
                  GestureDetector(
                    onTap: _showThreadgatePicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceSm,
                        vertical: AlfTokens.spaceXs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _threadgate.contains(ThreadgateOption.everyone)
                                ? Icons.public
                                : Icons.lock_outline,
                            size: 16,
                            color: _threadgate
                                    .contains(ThreadgateOption.everyone)
                                ? palette.textLight
                                : AlfColors.brandBlue,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            threadgateLabel,
                            style: AlfTypography.textXs.copyWith(
                              color: _threadgate
                                      .contains(ThreadgateOption.everyone)
                                  ? palette.textLight
                                  : AlfColors.brandBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Self-labels (content warning)
                GestureDetector(
                  onTap: _showSelfLabelsPicker,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AlfTokens.spaceXs,
                      vertical: AlfTokens.spaceXs,
                    ),
                    child: Icon(
                      _adultLabel != null || _graphicMedia
                          ? Icons.shield
                          : Icons.shield_outlined,
                      size: 20,
                      color: _adultLabel != null || _graphicMedia
                          ? AlfColors.brandBlue
                          : palette.textLight,
                    ),
                  ),
                ),
                // Postgate (quote restrictions) — only for new posts
                if (widget.replyTo == null)
                  GestureDetector(
                    onTap: () {
                      setState(() => _disableQuoting = !_disableQuoting);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceXs,
                        vertical: AlfTokens.spaceXs,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _disableQuoting
                                ? Icons.format_quote
                                : Icons.format_quote_outlined,
                            size: 20,
                            color: _disableQuoting
                                ? AlfColors.red3
                                : palette.textLight,
                          ),
                          if (_disableQuoting) ...[
                            const SizedBox(width: 2),
                            Icon(
                              Icons.block,
                              size: 12,
                              color: AlfColors.red3,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                // Language picker
                GestureDetector(
                  onTap: _showLanguagePicker,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AlfTokens.spaceSm,
                      vertical: AlfTokens.spaceXs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.language, size: 16, color: palette.textLight),
                        const SizedBox(width: 4),
                        Text(
                          langLabel,
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AlfTokens.spaceSm),
                // Character count
                Text(
                  '$remaining',
                  style: AlfTypography.textSm.copyWith(
                    color: overLimit
                        ? Colors.red
                        : remaining < 20
                            ? Colors.orange
                            : palette.textLight,
                  ),
                ),
              ],
            ),
          ),
          // Emoji picker panel
          if (_showEmojiPicker)
            SizedBox(
              height: 260,
              child: EmojiPicker(
                onEmojiSelected: _onEmojiSelected,
                onBackspacePressed: () {
                  final text = _controller.text;
                  if (text.isNotEmpty) {
                    _controller.text =
                        text.substring(0, text.length - 1);
                    _controller.selection = TextSelection.collapsed(
                      offset: _controller.text.length,
                    );
                  }
                },
                config: Config(
                  height: 260,
                  emojiViewConfig: EmojiViewConfig(
                    columns: 8,
                    emojiSizeMax: 28,
                    backgroundColor: palette.background,
                  ),
                  categoryViewConfig: CategoryViewConfig(
                    backgroundColor: palette.background,
                    indicatorColor: AlfColors.brandBlue,
                    iconColorSelected: AlfColors.brandBlue,
                    iconColor: palette.textLight,
                  ),
                  searchViewConfig: SearchViewConfig(
                    backgroundColor: palette.background,
                    buttonIconColor: palette.textLight,
                  ),
                  bottomActionBarConfig: const BottomActionBarConfig(
                    enabled: false,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LinkCardPreview extends StatelessWidget {
  const _LinkCardPreview({
    required this.preview,
    required this.url,
    required this.palette,
    required this.onRemove,
  });

  final cardyb.LinkPreview preview;
  final String url;
  final AppPalette palette;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final domain = Uri.tryParse(url)?.host ?? url;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceSm,
      ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (preview.image != null && preview.image!.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: preview.image!,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AlfTokens.spaceSm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        domain,
                        style: AlfTypography.textXs
                            .copyWith(color: palette.textLight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (preview.title != null &&
                          preview.title!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          preview.title!,
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (preview.description != null &&
                          preview.description!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          preview.description!,
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bluesky internal URL embed types
// ---------------------------------------------------------------------------

enum _BskyEmbedType {
  feed('Feed', Icons.rss_feed),
  list('List', Icons.list),
  starterPack('Starter Pack', Icons.group_add);

  const _BskyEmbedType(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _BskyUrlType {
  const _BskyUrlType({
    required this.type,
    required this.handle,
    required this.rkey,
  });
  final _BskyEmbedType type;
  final String handle;
  final String rkey;
}

class _BskyInternalEmbed {
  const _BskyInternalEmbed({
    required this.type,
    required this.url,
    required this.title,
    this.description,
    this.avatar,
  });
  final _BskyEmbedType type;
  final String url;
  final String title;
  final String? description;
  final String? avatar;
}

/// Preview card for a Bluesky internal URL (feed, list, starter pack).
class _BskyInternalEmbedPreview extends StatelessWidget {
  const _BskyInternalEmbedPreview({
    required this.embed,
    required this.palette,
    required this.onRemove,
  });

  final _BskyInternalEmbed embed;
  final AppPalette palette;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AlfTokens.spaceLg,
        vertical: AlfTokens.spaceSm,
      ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AlfColors.brandBlue.withAlpha(80)),
              borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
              color: palette.backgroundLight,
            ),
            padding: const EdgeInsets.all(AlfTokens.spaceMd),
            child: Row(
              children: [
                // Avatar or type icon.
                if (embed.avatar != null && embed.avatar!.isNotEmpty)
                  ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AlfTokens.radiusSm),
                    child: CachedNetworkImage(
                      imageUrl: embed.avatar!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AlfColors.brandBlue.withAlpha(30),
                          borderRadius:
                              BorderRadius.circular(AlfTokens.radiusSm),
                        ),
                        child: Icon(
                          embed.type.icon,
                          color: AlfColors.brandBlue,
                          size: 22,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AlfColors.brandBlue.withAlpha(30),
                      borderRadius:
                          BorderRadius.circular(AlfTokens.radiusSm),
                    ),
                    child: Icon(
                      embed.type.icon,
                      color: AlfColors.brandBlue,
                      size: 22,
                    ),
                  ),
                const SizedBox(width: AlfTokens.spaceSm),
                // Title + description.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.flutter_dash,
                            size: 12,
                            color: AlfColors.brandBlue,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            embed.type.label,
                            style: AlfTypography.textXs.copyWith(
                              color: AlfColors.brandBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        embed.title,
                        style: AlfTypography.textSmBold.copyWith(
                          color: palette.text,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (embed.description != null &&
                          embed.description!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          embed.description!,
                          style: AlfTypography.textXs.copyWith(
                            color: palette.textLight,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyToContext extends StatelessWidget {
  const _ReplyToContext({required this.post, required this.palette});
  final PostView post;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AlfTokens.spaceLg),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to @${post.author.handle}',
                  style:
                      AlfTypography.textXs.copyWith(color: palette.textLight),
                ),
                Text(
                  post.record['text'] as String? ?? '',
                  style: AlfTypography.textSm.copyWith(color: palette.text),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
