import 'dart:convert';

import 'package:bluesky/app_bsky_richtext_facet.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:rayleigh/core/theme/alf_theme.dart';

/// Callback signature for facet taps.
typedef OnFacetMentionTap = void Function(String did);
typedef OnFacetLinkTap = void Function(String uri);
typedef OnFacetTagTap = void Function(String tag);

/// Renders post text with clickable facets (mentions, links, hashtags).
///
/// Facets use UTF-8 byte ranges, so this widget converts between byte offsets
/// and Dart string (UTF-16) indices before building [TextSpan] children.
///
/// Supports [onLinkLongPress] to detect long-press gestures on link facets
/// (e.g. to show a share sheet).
class RichTextRenderer extends StatefulWidget {
  const RichTextRenderer({
    super.key,
    required this.text,
    this.facets,
    required this.style,
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.onMentionTap,
    this.onLinkTap,
    this.onLinkLongPress,
    this.onTagTap,
  });

  final String text;
  final List<RichtextFacet>? facets;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow overflow;
  final OnFacetMentionTap? onMentionTap;
  final OnFacetLinkTap? onLinkTap;
  final OnFacetLinkTap? onLinkLongPress;
  final OnFacetTagTap? onTagTap;

  @override
  State<RichTextRenderer> createState() => _RichTextRendererState();
}

class _RichTextRendererState extends State<RichTextRenderer> {
  final _textKey = GlobalKey();
  List<_LinkRange> _linkRanges = [];

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();

    _linkRanges = [];
    final spans = _buildSpans(context);

    Widget child = Text.rich(
      TextSpan(children: spans),
      key: _textKey,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );

    if (widget.onLinkLongPress != null && _linkRanges.isNotEmpty) {
      child = GestureDetector(
        onLongPressStart: _handleLongPress,
        child: child,
      );
    }

    return child;
  }

  void _handleLongPress(LongPressStartDetails details) {
    final renderObj = _textKey.currentContext?.findRenderObject();
    if (renderObj is! RenderParagraph) return;

    final localPos = renderObj.globalToLocal(details.globalPosition);
    final textPos = renderObj.getPositionForOffset(localPos);
    final charOffset = textPos.offset;

    for (final range in _linkRanges) {
      if (charOffset >= range.start && charOffset < range.end) {
        widget.onLinkLongPress!(range.uri);
        return;
      }
    }
  }

  List<InlineSpan> _buildSpans(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    if (widget.facets == null || widget.facets!.isEmpty) {
      return [TextSpan(text: widget.text, style: widget.style)];
    }

    // Convert UTF-8 byte ranges to Dart string character ranges.
    final utf8Bytes = utf8.encode(widget.text);
    final byteToChar = _buildByteToCharMap(widget.text, utf8Bytes);

    // Sort facets by start position.
    final sorted = List<RichtextFacet>.from(widget.facets!)
      ..sort((a, b) => a.index.byteStart.compareTo(b.index.byteStart));

    final spans = <InlineSpan>[];
    var currentChar = 0;

    for (final facet in sorted) {
      final charStart = byteToChar[facet.index.byteStart];
      final charEnd = byteToChar[facet.index.byteEnd];

      if (charStart == null || charEnd == null) continue;
      if (charStart > widget.text.length || charEnd > widget.text.length) {
        continue;
      }
      if (charStart < currentChar) continue; // overlapping facet

      // Add plain text before this facet.
      if (charStart > currentChar) {
        spans.add(TextSpan(
          text: widget.text.substring(currentChar, charStart),
          style: widget.style,
        ));
      }

      // Determine the facet's action and style.
      final feature = facet.features.first;
      final facetText = widget.text.substring(charStart, charEnd);
      final linkStyle = widget.style.copyWith(color: palette.link);

      if (feature.isRichtextFacetMention) {
        final did = feature.richtextFacetMention!.did;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: widget.onMentionTap != null
              ? (TapGestureRecognizer()
                ..onTap = () => widget.onMentionTap!(did))
              : null,
        ));
      } else if (feature.isRichtextFacetLink) {
        final uri = feature.richtextFacetLink!.uri;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: widget.onLinkTap != null
              ? (TapGestureRecognizer()
                ..onTap = () => widget.onLinkTap!(uri))
              : null,
        ));
        // Track char range for long-press hit-testing.
        _linkRanges.add(_LinkRange(charStart, charEnd, uri));
      } else if (feature.isRichtextFacetTag) {
        final tag = feature.richtextFacetTag!.tag;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: widget.onTagTap != null
              ? (TapGestureRecognizer()
                ..onTap = () => widget.onTagTap!(tag))
              : null,
        ));
      } else {
        // Unknown facet type — render as plain text.
        spans.add(TextSpan(text: facetText, style: widget.style));
      }

      currentChar = charEnd;
    }

    // Add remaining text after last facet.
    if (currentChar < widget.text.length) {
      spans.add(TextSpan(
        text: widget.text.substring(currentChar),
        style: widget.style,
      ));
    }

    return spans;
  }

  /// Builds a map from UTF-8 byte offset → Dart string character offset.
  static Map<int, int> _buildByteToCharMap(String text, List<int> utf8Bytes) {
    final map = <int, int>{};
    var byteIndex = 0;
    var charIndex = 0;

    map[0] = 0;

    for (final rune in text.runes) {
      final runeByteLen = utf8.encode(String.fromCharCode(rune)).length;
      final runeCharLen = rune > 0xFFFF ? 2 : 1; // surrogate pair check

      byteIndex += runeByteLen;
      charIndex += runeCharLen;
      map[byteIndex] = charIndex;
    }

    return map;
  }
}

class _LinkRange {
  const _LinkRange(this.start, this.end, this.uri);
  final int start;
  final int end;
  final String uri;
}

/// Extracts facets from a raw post record map.
List<RichtextFacet>? parseFacetsFromRecord(Map<String, dynamic> record) {
  final rawFacets = record['facets'] as List<dynamic>?;
  if (rawFacets == null || rawFacets.isEmpty) return null;

  return rawFacets
      .whereType<Map<String, dynamic>>()
      .map((json) => RichtextFacet.fromJson(json))
      .toList();
}
