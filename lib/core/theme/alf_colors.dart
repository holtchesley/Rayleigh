import 'dart:ui';

/// Color palette ported from the Bluesky social-app ALF design system.
///
/// DEFAULT_PALETTE values from @bsky.app/alf (light theme base).
/// Dark theme inverts the palette; dim uses DEFAULT_SUBDUED_PALETTE inverted.
class AlfColors {
  AlfColors._();

  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
  static const like = Color(0xFFEC4899);
  static const brandBlue = Color(0xFF0066FF);

  // --- DEFAULT_PALETTE (light) ---

  static const lightContrast0 = Color(0xFFFFFFFF);
  static const lightContrast25 = Color(0xFFF9FAFB);
  static const lightContrast50 = Color(0xFFEFF2F6);
  static const lightContrast100 = Color(0xFFDCE2EA);
  static const lightContrast200 = Color(0xFFC0CAD8);
  static const lightContrast300 = Color(0xFFA5B2C5);
  static const lightContrast400 = Color(0xFF8798B0);
  static const lightContrast500 = Color(0xFF667B99);
  static const lightContrast600 = Color(0xFF526580);
  static const lightContrast700 = Color(0xFF405168);
  static const lightContrast800 = Color(0xFF313F54);
  static const lightContrast900 = Color(0xFF232E3E);
  static const lightContrast950 = Color(0xFF19222E);
  static const lightContrast975 = Color(0xFF111822);

  static const lightPrimary25 = Color(0xFFF5F9FF);
  static const lightPrimary50 = Color(0xFFE5F0FF);
  static const lightPrimary100 = Color(0xFFCCE1FF);
  static const lightPrimary200 = Color(0xFFA8CCFF);
  static const lightPrimary300 = Color(0xFF75AFFF);
  static const lightPrimary400 = Color(0xFF4291FF);
  static const lightPrimary500 = Color(0xFF006AFF);
  static const lightPrimary600 = Color(0xFF0059D6);
  static const lightPrimary700 = Color(0xFF0048AD);
  static const lightPrimary800 = Color(0xFF00398A);
  static const lightPrimary900 = Color(0xFF002861);

  static const lightNegative25 = Color(0xFFFFF5F7);
  static const lightNegative50 = Color(0xFFFEE7EC);
  static const lightNegative100 = Color(0xFFFDD3DD);
  static const lightNegative200 = Color(0xFFFBBBCA);
  static const lightNegative300 = Color(0xFFF891A9);
  static const lightNegative400 = Color(0xFFF65A7F);
  static const lightNegative500 = Color(0xFFE91646);
  static const lightNegative600 = Color(0xFFCA123D);
  static const lightNegative700 = Color(0xFFA71134);
  static const lightNegative800 = Color(0xFF7F0B26);
  static const lightNegative900 = Color(0xFF5F071C);

  static const lightPositive25 = Color(0xFFECFEF5);
  static const lightPositive50 = Color(0xFFD3FDE8);
  static const lightPositive100 = Color(0xFFA3FACF);
  static const lightPositive200 = Color(0xFF6AF6B0);
  static const lightPositive300 = Color(0xFF2CF28F);
  static const lightPositive400 = Color(0xFF0DD370);
  static const lightPositive500 = Color(0xFF09B35E);
  static const lightPositive700 = Color(0xFF036D38);

  // --- DARK (DEFAULT_PALETTE inverted) ---

  static const darkContrast0 = Color(0xFF000000);
  static const darkContrast25 = Color(0xFF111822);
  static const darkContrast50 = Color(0xFF19222E);
  static const darkContrast100 = Color(0xFF232E3E);
  static const darkContrast200 = Color(0xFF313F54);
  static const darkContrast300 = Color(0xFF405168);
  static const darkContrast400 = Color(0xFF526580);
  static const darkContrast500 = Color(0xFF667B99);
  static const darkContrast600 = Color(0xFF8798B0);
  static const darkContrast700 = Color(0xFFA5B2C5);
  static const darkContrast800 = Color(0xFFC0CAD8);
  static const darkContrast900 = Color(0xFFDCE2EA);
  static const darkContrast950 = Color(0xFFEFF2F6);
  static const darkContrast975 = Color(0xFFF9FAFB);

  static const darkPrimary25 = Color(0xFF001533);
  static const darkPrimary50 = Color(0xFF001E47);
  static const darkPrimary100 = Color(0xFF002861);
  static const darkPrimary200 = Color(0xFF00398A);
  static const darkPrimary300 = Color(0xFF0048AD);
  static const darkPrimary400 = Color(0xFF0059D6);
  static const darkPrimary500 = Color(0xFF006AFF);
  static const darkPrimary600 = Color(0xFF4291FF);
  static const darkPrimary700 = Color(0xFF75AFFF);
  static const darkPrimary800 = Color(0xFFA8CCFF);
  static const darkPrimary900 = Color(0xFFCCE1FF);

  static const darkNegative25 = Color(0xFF30030D);
  static const darkNegative50 = Color(0xFF430413);
  static const darkNegative100 = Color(0xFF5F071C);
  static const darkNegative200 = Color(0xFF7F0B26);
  static const darkNegative300 = Color(0xFFA71134);
  static const darkNegative400 = Color(0xFFCA123D);
  static const darkNegative500 = Color(0xFFE91646);
  static const darkNegative600 = Color(0xFFF65A7F);
  static const darkNegative700 = Color(0xFFF891A9);
  static const darkNegative800 = Color(0xFFFBBBCA);
  static const darkNegative900 = Color(0xFFFDD3DD);

  // --- DIM (DEFAULT_SUBDUED_PALETTE inverted) ---

  static const dimContrast0 = Color(0xFF151D28);
  static const dimContrast25 = Color(0xFF1C2736);
  static const dimContrast50 = Color(0xFF222E3F);
  static const dimContrast100 = Color(0xFF2C3A4E);
  static const dimContrast200 = Color(0xFF394960);
  static const dimContrast300 = Color(0xFF485B75);
  static const dimContrast400 = Color(0xFF586C89);
  static const dimContrast500 = Color(0xFF6F839F);
  static const dimContrast600 = Color(0xFF8D9DB4);
  static const dimContrast700 = Color(0xFFABB8C9);
  static const dimContrast800 = Color(0xFFC3CDDA);
  static const dimContrast900 = Color(0xFFE2E7EE);
  static const dimContrast950 = Color(0xFFF2F4F8);
  static const dimContrast975 = Color(0xFFF9FAFB);

  static const dimPrimary25 = Color(0xFF122136);
  static const dimPrimary50 = Color(0xFF122949);
  static const dimPrimary100 = Color(0xFF123464);
  static const dimPrimary200 = Color(0xFF0E4490);
  static const dimPrimary300 = Color(0xFF0A52B8);
  static const dimPrimary400 = Color(0xFF0661E0);
  static const dimPrimary500 = Color(0xFF0F73FF);
  static const dimPrimary600 = Color(0xFF4D97FF);
  static const dimPrimary700 = Color(0xFF80B5FF);
  static const dimPrimary800 = Color(0xFFADCFFF);
  static const dimPrimary900 = Color(0xFFD6E7FF);

  static const dimNegative25 = Color(0xFF3E0915);
  static const dimNegative50 = Color(0xFF500B1C);
  static const dimNegative100 = Color(0xFF6F0B22);
  static const dimNegative200 = Color(0xFF910D2C);
  static const dimNegative300 = Color(0xFFBA1239);
  static const dimNegative400 = Color(0xFFD81341);
  static const dimNegative500 = Color(0xFFEB2452);
  static const dimNegative600 = Color(0xFFF76486);
  static const dimNegative700 = Color(0xFFF99AB0);
  static const dimNegative800 = Color(0xFFFCC0CE);
  static const dimNegative900 = Color(0xFFFDD8E1);

  // --- Legacy colors (from src/lib/styles.ts) ---

  static const blue0 = Color(0xFFBFE1FF);
  static const blue1 = Color(0xFF8BC7FD);
  static const blue2 = Color(0xFF52ACFE);
  static const blue3 = Color(0xFF0085FF);
  static const blue4 = Color(0xFF0062BD);
  static const blue5 = Color(0xFF034581);

  static const gray1 = Color(0xFFF3F3F8);
  static const gray2 = Color(0xFFE2E2E4);
  static const gray3 = Color(0xFFB9B9C1);
  static const gray4 = Color(0xFF8D8E96);
  static const gray5 = Color(0xFF545664);
  static const gray6 = Color(0xFF373942);
  static const gray7 = Color(0xFF26272D);
  static const gray8 = Color(0xFF141417);

  static const red3 = Color(0xFFEC4868);
  static const red4 = Color(0xFFD11043);

  static const green3 = Color(0xFF20BC07);
}
