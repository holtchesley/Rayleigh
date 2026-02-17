import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Data for a selected Tenor GIF.
class TenorGif {
  const TenorGif({
    required this.id,
    required this.contentDescription,
    required this.gifUrl,
    required this.gifWidth,
    required this.gifHeight,
    required this.tinygifUrl,
    required this.previewUrl,
  });

  final String id;
  final String contentDescription;
  final String gifUrl;
  final int gifWidth;
  final int gifHeight;
  final String tinygifUrl;
  final String previewUrl;

  /// The URI to store in the external embed (with dimensions).
  String get embedUri =>
      '$gifUrl?hh=$gifHeight&ww=$gifWidth';
}

/// Opens a full-screen GIF picker dialog.
/// Returns the selected [TenorGif] or null if cancelled.
Future<TenorGif?> showGifPicker(BuildContext context) async {
  return Navigator.of(context).push<TenorGif>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const _GifPickerScreen(),
    ),
  );
}

class _GifPickerScreen extends StatefulWidget {
  const _GifPickerScreen();

  @override
  State<_GifPickerScreen> createState() => _GifPickerScreenState();
}

class _GifPickerScreenState extends State<_GifPickerScreen> {
  final _searchController = TextEditingController();
  final _httpClient = HttpClient();
  List<TenorGif> _gifs = [];
  String? _nextCursor;
  bool _loading = true;
  bool _loadingMore = false;
  String _currentQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFeatured();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _httpClient.close();
    super.dispose();
  }

  Future<List<TenorGif>> _fetchGifs(String endpoint, Map<String, String> params) async {
    final uri = Uri.https('gifs.bsky.app', '/tenor/v2/$endpoint', {
      'client_key': 'bluesky-ios',
      'limit': '30',
      'contentfilter': 'high',
      'media_filter': 'preview,gif,tinygif',
      ...params,
    });

    final request = await _httpClient.getUrl(uri);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    final json = jsonDecode(body) as Map<String, dynamic>;

    _nextCursor = json['next'] as String?;

    final results = json['results'] as List<dynamic>? ?? [];
    return results.map((r) {
      final item = r as Map<String, dynamic>;
      final mediaFormats = item['media_formats'] as Map<String, dynamic>? ?? {};

      final gif = mediaFormats['gif'] as Map<String, dynamic>? ?? {};
      final gifUrl = gif['url'] as String? ?? '';
      final gifDims = (gif['dims'] as List<dynamic>?) ?? [0, 0];

      final tinygif = mediaFormats['tinygif'] as Map<String, dynamic>? ?? {};
      final tinygifUrl = tinygif['url'] as String? ?? '';

      final preview = mediaFormats['preview'] as Map<String, dynamic>? ?? {};
      final previewUrl = preview['url'] as String? ?? '';

      return TenorGif(
        id: item['id'] as String? ?? '',
        contentDescription: item['content_description'] as String? ?? '',
        gifUrl: gifUrl,
        gifWidth: (gifDims[0] as num).toInt(),
        gifHeight: (gifDims[1] as num).toInt(),
        tinygifUrl: tinygifUrl,
        previewUrl: previewUrl,
      );
    }).where((g) => g.gifUrl.isNotEmpty && g.tinygifUrl.isNotEmpty).toList();
  }

  Future<void> _loadFeatured() async {
    setState(() {
      _loading = true;
      _currentQuery = '';
    });
    try {
      final gifs = await _fetchGifs('featured', {});
      if (mounted) {
        setState(() {
          _gifs = gifs;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _loadFeatured();
      return;
    }

    setState(() {
      _loading = true;
      _currentQuery = query;
    });
    try {
      final gifs = await _fetchGifs('search', {'q': query});
      if (mounted && _currentQuery == query) {
        setState(() {
          _gifs = gifs;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _nextCursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final params = <String, String>{'pos': _nextCursor!};
      if (_currentQuery.isNotEmpty) params['q'] = _currentQuery;
      final endpoint = _currentQuery.isEmpty ? 'featured' : 'search';
      final gifs = await _fetchGifs(endpoint, params);
      if (mounted) {
        setState(() {
          _gifs = [..._gifs, ...gifs];
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: false,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          style: AlfTypography.textMd.copyWith(color: palette.text),
          decoration: InputDecoration(
            hintText: 'Search GIFs...',
            hintStyle: AlfTypography.textMd.copyWith(color: palette.textLight),
            border: InputBorder.none,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _search,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _gifs.isEmpty
              ? Center(
                  child: Text(
                    'No GIFs found',
                    style: AlfTypography.textMd.copyWith(color: palette.textLight),
                  ),
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.metrics.pixels >=
                        notification.metrics.maxScrollExtent - 300) {
                      _loadMore();
                    }
                    return false;
                  },
                  child: GridView.builder(
                    padding: const EdgeInsets.all(AlfTokens.spaceXs),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AlfTokens.spaceXs,
                      crossAxisSpacing: AlfTokens.spaceXs,
                    ),
                    itemCount: _gifs.length + (_loadingMore ? 2 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _gifs.length) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final gif = _gifs[index];
                      return GestureDetector(
                        onTap: () => Navigator.pop(context, gif),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
                          child: CachedNetworkImage(
                            imageUrl: gif.tinygifUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, _) =>
                                Container(color: palette.backgroundLight),
                            errorWidget: (_, _, _) =>
                                Container(color: palette.backgroundLight),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
