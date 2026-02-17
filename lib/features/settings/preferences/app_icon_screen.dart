import 'package:flutter/material.dart';
import 'package:flutter_dynamic_icon/flutter_dynamic_icon.dart';
import 'package:rayleigh/core/theme/alf_colors.dart';
import 'package:rayleigh/core/theme/alf_theme.dart';
import 'package:rayleigh/core/theme/alf_tokens.dart';
import 'package:rayleigh/core/theme/alf_typography.dart';

/// Available app icon variants.
///
/// To add new icons:
/// 1. Add alternate icon assets in ios/Runner/Assets.xcassets
/// 2. Register them in Info.plist under CFBundleAlternateIcons
/// 3. Add entries here with matching icon names
const _appIcons = <({String? name, String label, IconData preview, List<Color> gradient})>[
  (
    name: null, // null = default icon
    label: 'Default',
    preview: Icons.air,
    gradient: [Color(0xFF0066FF), Color(0xFF00BFFF)],
  ),
  (
    name: 'AppIconDark',
    label: 'Dark',
    preview: Icons.air,
    gradient: [Color(0xFF1A1A2E), Color(0xFF16213E)],
  ),
  (
    name: 'AppIconSunset',
    label: 'Sunset',
    preview: Icons.air,
    gradient: [Color(0xFFFF6B6B), Color(0xFFFFA500)],
  ),
  (
    name: 'AppIconMint',
    label: 'Mint',
    preview: Icons.air,
    gradient: [Color(0xFF00D2FF), Color(0xFF3A7BD5)],
  ),
];

class AppIconScreen extends StatefulWidget {
  const AppIconScreen({super.key});

  @override
  State<AppIconScreen> createState() => _AppIconScreenState();
}

class _AppIconScreenState extends State<AppIconScreen> {
  String? _currentIcon;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentIcon();
  }

  Future<void> _loadCurrentIcon() async {
    try {
      final name = await FlutterDynamicIcon.getAlternateIconName();
      setState(() {
        _currentIcon = name;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _setIcon(String? iconName) async {
    try {
      if (iconName == null) {
        await FlutterDynamicIcon.setAlternateIconName(null);
      } else {
        await FlutterDynamicIcon.setAlternateIconName(iconName);
      }
      setState(() => _currentIcon = iconName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to change icon: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteProvider.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('App Icon')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : GridView.builder(
              padding: const EdgeInsets.all(AlfTokens.spaceLg),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: AlfTokens.spaceLg,
                mainAxisSpacing: AlfTokens.spaceLg,
                childAspectRatio: 0.8,
              ),
              itemCount: _appIcons.length,
              itemBuilder: (context, index) {
                final icon = _appIcons[index];
                final isSelected = icon.name == _currentIcon;
                return GestureDetector(
                  onTap: () => _setIcon(icon.name),
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: icon.gradient,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: isSelected
                              ? Border.all(
                                  color: AlfColors.brandBlue,
                                  width: 3,
                                )
                              : null,
                        ),
                        child: Icon(
                          icon.preview,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: AlfTokens.spaceXs),
                      Text(
                        icon.label,
                        style: AlfTypography.textXs.copyWith(
                          color: isSelected
                              ? AlfColors.brandBlue
                              : palette.text,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_circle,
                          size: 16,
                          color: AlfColors.brandBlue,
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
