import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';
import 'package:rayleigh/shared/widgets/time_elapsed.dart';

class AppPasswordsScreen extends ConsumerStatefulWidget {
  const AppPasswordsScreen({super.key});

  @override
  ConsumerState<AppPasswordsScreen> createState() =>
      _AppPasswordsScreenState();
}

class _AppPasswordsScreenState extends ConsumerState<AppPasswordsScreen> {
  List<_AppPasswordInfo> _passwords = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.atproto.server.listAppPasswords();
      if (mounted) {
        setState(() {
          _passwords = resp.data.passwords
              .map((p) => _AppPasswordInfo(
                    name: p.name,
                    createdAt: p.createdAt,
                    privileged: p.privileged ?? false,
                  ))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createPassword() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New App Password'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Password name (e.g., "My Mac")',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      final bsky = ref.read(blueskyProvider);
      final resp = await bsky.atproto.server.createAppPassword(name: name);
      final password = resp.data.password;
      if (mounted) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('App Password Created'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Copy this password now. You won\'t be able to see it again.',
                ),
                const SizedBox(height: AlfTokens.spaceMd),
                SelectableText(
                  password,
                  style: AlfTypography.textMdBold
                      .copyWith(fontFamily: 'monospace'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: password));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied to clipboard')),
                  );
                },
                child: const Text('Copy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          ),
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create: $e')),
        );
      }
    }
  }

  Future<void> _revokePassword(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke App Password'),
        content: Text('Revoke "$name"? Apps using this password will be signed out.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Revoke', style: TextStyle(color: AlfColors.red3)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final bsky = ref.read(blueskyProvider);
      await bsky.atproto.server.revokeAppPassword(name: name);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to revoke: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('App Passwords')),
      floatingActionButton: FloatingActionButton(
        onPressed: _createPassword,
        backgroundColor: AlfColors.brandBlue,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _passwords.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.key, size: 48, color: palette.textLight),
                      const SizedBox(height: 16),
                      Text(
                        'No app passwords',
                        style: AlfTypography.textMd
                            .copyWith(color: palette.textLight),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Create passwords for third-party apps',
                        style: AlfTypography.textSm
                            .copyWith(color: palette.textVeryLight),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    itemCount: _passwords.length,
                    itemBuilder: (context, index) {
                      final pw = _passwords[index];
                      return ListTile(
                        leading: Icon(Icons.key, color: palette.icon),
                        title: Text(
                          pw.name,
                          style: AlfTypography.textSmBold
                              .copyWith(color: palette.text),
                        ),
                        subtitle: Text(
                          'Created ${timeElapsed(pw.createdAt)}',
                          style: AlfTypography.textXs
                              .copyWith(color: palette.textLight),
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline,
                              color: palette.textLight),
                          onPressed: () => _revokePassword(pw.name),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class _AppPasswordInfo {
  const _AppPasswordInfo({
    required this.name,
    required this.createdAt,
    required this.privileged,
  });

  final String name;
  final DateTime createdAt;
  final bool privileged;
}
