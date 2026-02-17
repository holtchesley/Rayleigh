import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'alf_tokens.dart';

/// Typography system ported from ALF.
///
/// Uses Inter font family matching the original app.
/// Sizes and weights taken from src/lib/themes.ts.
class AlfTypography {
  AlfTypography._();

  static TextStyle _inter({
    required double fontSize,
    required FontWeight fontWeight,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.inter(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing ?? AlfTokens.tracking,
      height: height,
    );
  }

  // Title styles
  static final title2xl = _inter(fontSize: 34, fontWeight: FontWeight.w600);
  static final titleXl = _inter(fontSize: 28, fontWeight: FontWeight.w600);
  static final titleLg = _inter(fontSize: 22, fontWeight: FontWeight.w600);
  static final title = _inter(fontSize: 20, fontWeight: FontWeight.w600);
  static final titleSm = _inter(fontSize: 17, fontWeight: FontWeight.w600);

  // 2xl (18px)
  static final text2xl = _inter(fontSize: 18, fontWeight: FontWeight.w400);
  static final text2xlMedium = _inter(fontSize: 18, fontWeight: FontWeight.w600);
  static final text2xlBold = _inter(fontSize: 18, fontWeight: FontWeight.w700);

  // xl (17px)
  static final textXl = _inter(fontSize: 17, fontWeight: FontWeight.w400);
  static final textXlMedium = _inter(fontSize: 17, fontWeight: FontWeight.w600);
  static final textXlBold = _inter(fontSize: 17, fontWeight: FontWeight.w700);

  // lg (16px)
  static final textLg = _inter(fontSize: 16, fontWeight: FontWeight.w400);
  static final textLgMedium = _inter(fontSize: 16, fontWeight: FontWeight.w600);
  static final textLgBold = _inter(fontSize: 16, fontWeight: FontWeight.w700);

  // md (15px)
  static final textMd = _inter(fontSize: 15, fontWeight: FontWeight.w400);
  static final textMdMedium = _inter(fontSize: 15, fontWeight: FontWeight.w600);
  static final textMdBold = _inter(fontSize: 15, fontWeight: FontWeight.w700);

  // sm (14px)
  static final textSm = _inter(fontSize: 14, fontWeight: FontWeight.w400);
  static final textSmMedium = _inter(fontSize: 14, fontWeight: FontWeight.w600);
  static final textSmBold = _inter(fontSize: 14, fontWeight: FontWeight.w700);

  // xs (13px)
  static final textXs = _inter(fontSize: 13, fontWeight: FontWeight.w400);
  static final textXsMedium = _inter(fontSize: 13, fontWeight: FontWeight.w600);
  static final textXsBold = _inter(fontSize: 13, fontWeight: FontWeight.w700);

  // Special
  static final postText = _inter(fontSize: 16, fontWeight: FontWeight.w400);
  static final postTextLg = _inter(fontSize: 20, fontWeight: FontWeight.w400);
  static final buttonLg = _inter(fontSize: 18, fontWeight: FontWeight.w600);
  static final button = _inter(fontSize: 14, fontWeight: FontWeight.w600);
}
