import 'dart:convert';

import 'package:bluesky/app_bsky_richtext_facet.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';

/// Callback signature for facet taps.
typedef OnFacetMentionTap = void Function(String did);
typedef OnFacetLinkTap = void Function(String uri);
typedef OnFacetTagTap = void Function(String tag);

/// Renders post text with clickable facets (mentions, links, hashtags).
///
/// Facets use UTF-8 byte ranges, so this widget converts between byte offsets
/// and Dart string (UTF-16) indices before building [TextSpan] children.
class RichTextRenderer extends StatelessWidget {
  const RichTextRenderer({
    super.key,
    required this.text,
    this.facets,
    required this.style,
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.onMentionTap,
    this.onLinkTap,
    this.onTagTap,
  });

  final String text;
  final List<RichtextFacet>? facets;
  final TextStyle style;
  final int? maxLines;
  final TextOverflow overflow;
  final OnFacetMentionTap? onMentionTap;
  final OnFacetLinkTap? onLinkTap;
  final OnFacetTagTap? onTagTap;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();

    final spans = _buildSpans(context);
    return Text.rich(
      TextSpan(children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  List<InlineSpan> _buildSpans(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    if (facets == null || facets!.isEmpty) {
      return [TextSpan(text: text, style: style)];
    }

    // Convert UTF-8 byte ranges to Dart string character ranges.
    final utf8Bytes = utf8.encode(text);
    final byteToChar = _buildByteToCharMap(text, utf8Bytes);

    // Sort facets by start position.
    final sorted = List<RichtextFacet>.from(facets!)
      ..sort((a, b) => a.index.byteStart.compareTo(b.index.byteStart));

    final spans = <InlineSpan>[];
    var currentChar = 0;

    for (final facet in sorted) {
      final charStart = byteToChar[facet.index.byteStart];
      final charEnd = byteToChar[facet.index.byteEnd];

      if (charStart == null || charEnd == null) continue;
      if (charStart > text.length || charEnd > text.length) continue;
      if (charStart < currentChar) continue; // overlapping facet

      // Add plain text before this facet.
      if (charStart > currentChar) {
        spans.add(TextSpan(
          text: text.substring(currentChar, charStart),
          style: style,
        ));
      }

      // Determine the facet's action and style.
      final feature = facet.features.first;
      final facetText = text.substring(charStart, charEnd);
      final linkStyle = style.copyWith(color: palette.link);

      if (feature.isRichtextFacetMention) {
        final did = feature.richtextFacetMention!.did;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: onMentionTap != null
              ? (TapGestureRecognizer()..onTap = () => onMentionTap!(did))
              : null,
        ));
      } else if (feature.isRichtextFacetLink) {
        final uri = feature.richtextFacetLink!.uri;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: onLinkTap != null
              ? (TapGestureRecognizer()..onTap = () => onLinkTap!(uri))
              : null,
        ));
      } else if (feature.isRichtextFacetTag) {
        final tag = feature.richtextFacetTag!.tag;
        spans.add(TextSpan(
          text: facetText,
          style: linkStyle,
          recognizer: onTagTap != null
              ? (TapGestureRecognizer()..onTap = () => onTagTap!(tag))
              : null,
        ));
      } else {
        // Unknown facet type — render as plain text.
        spans.add(TextSpan(text: facetText, style: style));
      }

      currentChar = charEnd;
    }

    // Add remaining text after last facet.
    if (currentChar < text.length) {
      spans.add(TextSpan(
        text: text.substring(currentChar),
        style: style,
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

/// Extracts facets from a raw post record map.
List<RichtextFacet>? parseFacetsFromRecord(Map<String, dynamic> record) {
  final rawFacets = record['facets'] as List<dynamic>?;
  if (rawFacets == null || rawFacets.isEmpty) return null;

  return rawFacets
      .whereType<Map<String, dynamic>>()
      .map((json) => RichtextFacet.fromJson(json))
      .toList();
}
