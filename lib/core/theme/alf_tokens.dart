/// Spacing, radii, and other design tokens ported from ALF.
class AlfTokens {
  AlfTokens._();

  // Spacing scale
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double space2xl = 24;
  static const double space3xl = 32;

  // Border radii
  static const double radiusXs = 4;
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusFull = 999;

  // Letter spacing (tracking)
  static const double tracking = 0.25;

  // Gradients
  static const List<GradientStop> primaryGradient = [
    GradientStop(0.0, 0xFF054CFF),
    GradientStop(0.4, 0xFF1085FE),
    GradientStop(0.6, 0xFF1085FE),
    GradientStop(1.0, 0xFF59B9FF),
  ];

  static const List<GradientStop> skyGradient = [
    GradientStop(0.0, 0xFF0A7AFF),
    GradientStop(1.0, 0xFF59B9FF),
  ];
}

class GradientStop {
  const GradientStop(this.stop, this.colorValue);
  final double stop;
  final int colorValue;
}
