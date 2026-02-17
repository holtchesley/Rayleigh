import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:bluesky/app_bsky_actor_defs.dart';
import 'package:rayleigh/core/session/session_provider.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final ProfileViewDetailed profile;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late TextEditingController _displayNameController;
  late TextEditingController _descriptionController;
  final _picker = ImagePicker();

  XFile? _newAvatar;
  XFile? _newBanner;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _displayNameController =
        TextEditingController(text: widget.profile.displayName ?? '');
    _descriptionController =
        TextEditingController(text: widget.profile.description ?? '');
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _newAvatar = picked);
    }
  }

  Future<void> _pickBanner() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _newBanner = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    try {
      final bsky = ref.read(blueskyProvider);
      final session = ref.read(sessionProvider).value!;

      // Get the current profile record to preserve all fields.
      final getResp = await bsky.atproto.repo.getRecord(
        repo: session.did,
        collection: 'app.bsky.actor.profile',
        rkey: 'self',
      );
      final record = Map<String, dynamic>.from(getResp.data.value);

      // Update text fields.
      record['displayName'] = _displayNameController.text.trim();
      record['description'] = _descriptionController.text.trim();

      // Upload new avatar if picked.
      if (_newAvatar != null) {
        final bytes = await File(_newAvatar!.path).readAsBytes();
        final resp = await bsky.atproto.repo.uploadBlob(bytes: bytes);
        record['avatar'] = resp.data.blob.toJson();
      }

      // Upload new banner if picked.
      if (_newBanner != null) {
        final bytes = await File(_newBanner!.path).readAsBytes();
        final resp = await bsky.atproto.repo.uploadBlob(bytes: bytes);
        record['banner'] = resp.data.blob.toJson();
      }

      // Put the updated profile record.
      await bsky.atproto.repo.putRecord(
        repo: session.did,
        collection: 'app.bsky.actor.profile',
        rkey: 'self',
        record: record,
      );

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AlfTokens.spaceSm),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AlfColors.brandBlue,
                disabledBackgroundColor: AlfColors.brandBlue.withAlpha(100),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'Save',
                      style: AlfTypography.textSmBold
                          .copyWith(color: AlfColors.white),
                    ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner
            GestureDetector(
              onTap: _pickBanner,
              child: Stack(
                children: [
                  SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: _newBanner != null
                        ? Image.file(
                            File(_newBanner!.path),
                            fit: BoxFit.cover,
                          )
                        : widget.profile.banner != null
                            ? CachedNetworkImage(
                                imageUrl: widget.profile.banner!,
                                fit: BoxFit.cover,
                              )
                            : Container(color: AlfColors.blue3),
                  ),
                  Positioned.fill(
                    child: Container(
                      color: Colors.black26,
                      child: const Center(
                        child: Icon(
                          Icons.camera_alt,
                          color: Colors.white70,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Avatar (overlapping banner)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
              child: Transform.translate(
                offset: const Offset(0, -40),
                child: GestureDetector(
                  onTap: _pickAvatar,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundImage: _newAvatar != null
                            ? FileImage(File(_newAvatar!.path))
                            : widget.profile.avatar != null
                                ? CachedNetworkImageProvider(
                                    widget.profile.avatar!)
                                : null,
                        child: _newAvatar == null &&
                                widget.profile.avatar == null
                            ? const Icon(Icons.person, size: 40)
                            : null,
                      ),
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black26,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.camera_alt,
                              color: Colors.white70,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Form fields
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AlfTokens.spaceLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Display Name',
                    style:
                        AlfTypography.textSmBold.copyWith(color: palette.text),
                  ),
                  const SizedBox(height: AlfTokens.spaceXs),
                  TextField(
                    controller: _displayNameController,
                    style: AlfTypography.textMd.copyWith(color: palette.text),
                    decoration: InputDecoration(
                      hintText: 'Your display name',
                      hintStyle: TextStyle(color: palette.textLight),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusSm),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusSm),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AlfTokens.spaceMd,
                        vertical: AlfTokens.spaceSm,
                      ),
                    ),
                    maxLength: 64,
                  ),
                  const SizedBox(height: AlfTokens.spaceMd),
                  Text(
                    'Description',
                    style:
                        AlfTypography.textSmBold.copyWith(color: palette.text),
                  ),
                  const SizedBox(height: AlfTokens.spaceXs),
                  TextField(
                    controller: _descriptionController,
                    style: AlfTypography.textMd.copyWith(color: palette.text),
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: 'Tell us about yourself...',
                      hintStyle: TextStyle(color: palette.textLight),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusSm),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AlfTokens.radiusSm),
                        borderSide: BorderSide(color: palette.border),
                      ),
                      contentPadding: const EdgeInsets.all(AlfTokens.spaceMd),
                    ),
                    maxLength: 256,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
