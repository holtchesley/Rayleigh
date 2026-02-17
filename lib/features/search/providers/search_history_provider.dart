import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _storageKey = 'search_history';
const _maxHistory = 20;

class SearchHistoryNotifier extends Notifier<List<String>> {
  static const _storage = FlutterSecureStorage();

  @override
  List<String> build() {
    _load();
    return [];
  }

  Future<void> _load() async {
    final json = await _storage.read(key: _storageKey);
    if (json != null) {
      final list = (jsonDecode(json) as List).cast<String>();
      state = list;
    }
  }

  Future<void> add(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final updated = [q, ...state.where((s) => s != q)];
    if (updated.length > _maxHistory) {
      state = updated.sublist(0, _maxHistory);
    } else {
      state = updated;
    }
    await _storage.write(key: _storageKey, value: jsonEncode(state));
  }

  Future<void> remove(String query) async {
    state = state.where((s) => s != query).toList();
    await _storage.write(key: _storageKey, value: jsonEncode(state));
  }

  Future<void> clearAll() async {
    state = [];
    await _storage.delete(key: _storageKey);
  }
}

final searchHistoryProvider =
    NotifierProvider<SearchHistoryNotifier, List<String>>(
  SearchHistoryNotifier.new,
);
