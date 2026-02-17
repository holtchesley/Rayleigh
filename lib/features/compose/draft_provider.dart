import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _storageKey = 'compose_drafts';
const _maxDrafts = 20;

/// A saved compose draft.
class ComposeDraft {
  const ComposeDraft({
    required this.id,
    required this.text,
    this.imagePaths = const [],
    this.adultLabel,
    this.graphicMedia = false,
    this.lang = 'en',
    this.disableQuoting = false,
    required this.savedAt,
  });

  final String id;
  final String text;
  final List<String> imagePaths;
  final String? adultLabel;
  final bool graphicMedia;
  final String lang;
  final bool disableQuoting;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'imagePaths': imagePaths,
        'adultLabel': adultLabel,
        'graphicMedia': graphicMedia,
        'lang': lang,
        'disableQuoting': disableQuoting,
        'savedAt': savedAt.toIso8601String(),
      };

  factory ComposeDraft.fromJson(Map<String, dynamic> json) {
    return ComposeDraft(
      id: json['id'] as String,
      text: json['text'] as String? ?? '',
      imagePaths: (json['imagePaths'] as List?)?.cast<String>() ?? [],
      adultLabel: json['adultLabel'] as String?,
      graphicMedia: json['graphicMedia'] as bool? ?? false,
      lang: json['lang'] as String? ?? 'en',
      disableQuoting: json['disableQuoting'] as bool? ?? false,
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class DraftsNotifier extends Notifier<List<ComposeDraft>> {
  static const _storage = FlutterSecureStorage();

  @override
  List<ComposeDraft> build() {
    _load();
    return [];
  }

  Future<void> _load() async {
    final json = await _storage.read(key: _storageKey);
    if (json != null) {
      final list = (jsonDecode(json) as List)
          .map((e) => ComposeDraft.fromJson(e as Map<String, dynamic>))
          .toList();
      state = list;
    }
  }

  Future<void> saveDraft(ComposeDraft draft) async {
    final updated = [draft, ...state];
    if (updated.length > _maxDrafts) {
      updated.removeRange(_maxDrafts, updated.length);
    }
    state = updated;
    await _persist();
  }

  Future<void> deleteDraft(String id) async {
    state = state.where((d) => d.id != id).toList();
    await _persist();
  }

  Future<void> clearAll() async {
    state = [];
    await _storage.delete(key: _storageKey);
  }

  Future<void> _persist() async {
    final json = jsonEncode(state.map((d) => d.toJson()).toList());
    await _storage.write(key: _storageKey, value: json);
  }
}

final draftsProvider = NotifierProvider<DraftsNotifier, List<ComposeDraft>>(
  DraftsNotifier.new,
);
