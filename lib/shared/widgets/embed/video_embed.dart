import 'package:bluesky/app_bsky_embed_video.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:video_player/video_player.dart';

/// Renders a video embed with thumbnail preview, play/pause, and mute toggle.
class VideoEmbed extends StatefulWidget {
  const VideoEmbed({super.key, required this.view});

  final EmbedVideoView view;

  @override
  State<VideoEmbed> createState() => _VideoEmbedState();
}

class _VideoEmbedState extends State<VideoEmbed> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _playing = false;
  bool _muted = true;
  bool _showControls = true;

  double get _aspectRatio {
    if (widget.view.hasAspectRatio) {
      final ar = widget.view.aspectRatio!;
      if (ar.height > 0) return ar.width / ar.height;
    }
    return 16 / 9;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initAndPlay() async {
    if (_controller != null) {
      // Already initialized — just toggle play.
      _togglePlayPause();
      return;
    }

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.view.playlist),
    );

    _controller = controller;

    try {
      await controller.initialize();
      controller.setVolume(0); // Start muted.
      controller.setLooping(true);
      controller.play();

      controller.addListener(_onPlayerUpdate);

      if (mounted) {
        setState(() {
          _initialized = true;
          _playing = true;
          _muted = true;
        });
      }
    } catch (_) {
      // If initialization fails, stay on thumbnail.
    }
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    final playing = _controller?.value.isPlaying ?? false;
    if (playing != _playing) {
      setState(() => _playing = playing);
    }
  }

  void _togglePlayPause() {
    final c = _controller;
    if (c == null) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      c.play();
    }
  }

  void _toggleMute() {
    final c = _controller;
    if (c == null) return;
    setState(() {
      _muted = !_muted;
      c.setVolume(_muted ? 0 : 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AlfTokens.radiusSm),
      child: AspectRatio(
        aspectRatio: _aspectRatio,
        child: _initialized && _controller != null
            ? _buildPlayer(palette)
            : _buildThumbnail(palette),
      ),
    );
  }

  Widget _buildThumbnail(AppPalette palette) {
    return GestureDetector(
      onTap: _initAndPlay,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.view.hasThumbnail)
            CachedNetworkImage(
              imageUrl: widget.view.thumbnail!,
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  Container(color: Colors.black),
              errorWidget: (_, _, _) =>
                  Container(color: Colors.black),
            )
          else
            Container(color: Colors.black),
          // Play button overlay
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
          // ALT badge
          if (widget.view.hasAlt && widget.view.alt!.isNotEmpty)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'ALT',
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
    );
  }

  Widget _buildPlayer(AppPalette palette) {
    return GestureDetector(
      onTap: () {
        setState(() => _showControls = !_showControls);
        _togglePlayPause();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          VideoPlayer(_controller!),
          // Pause overlay
          if (!_playing)
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          // Mute/unmute button
          Positioned(
            right: 8,
            bottom: 8,
            child: GestureDetector(
              onTap: _toggleMute,
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _muted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
          // ALT badge
          if (widget.view.hasAlt && widget.view.alt!.isNotEmpty)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'ALT',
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
    );
  }
}
