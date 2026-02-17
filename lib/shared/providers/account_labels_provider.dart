import 'package:atproto/com_atproto_label_defs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';

/// Checks if the current user's account has any moderation labels applied.
class AccountLabelsNotifier extends AsyncNotifier<List<Label>> {
  @override
  Future<List<Label>> build() async {
    final bsky = ref.read(blueskyProvider);
    final session = ref.read(sessionProvider).value;
    if (session == null) return [];

    final resp = await bsky.actor.getProfile(actor: session.did);
    return resp.data.labels ?? [];
  }
}

final accountLabelsProvider =
    AsyncNotifierProvider<AccountLabelsNotifier, List<Label>>(
  AccountLabelsNotifier.new,
);
