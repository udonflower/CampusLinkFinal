import 'package:flutter/cupertino.dart';

/// Brand color system for CampusLink derived from the provided logo.
///
/// Palette (hex):
/// - Primary Blue: #1F4E79
/// - Accent Green: #8BC53F
///
/// Dynamic variants provide slightly lighter tones in dark mode to
/// retain contrast and the iOS look-and-feel.
class BrandColors {
  // Static base colors
  static const Color primaryBlue = Color(0xFF1F4E79);
  static const Color accentGreen = Color(0xFF8BC53F);

  // Dynamic colors (light/dark)
  static const CupertinoDynamicColor primary = CupertinoDynamicColor.withBrightness(
    color: primaryBlue, // light mode
    darkColor: Color(0xFF5B8DBA), // lighter blue for dark mode contrast
  );

  static const CupertinoDynamicColor accent = CupertinoDynamicColor.withBrightness(
    color: accentGreen,
    darkColor: Color(0xFFA6D85B),
  );

  // Surfaces
  static const CupertinoDynamicColor navBarBackground = CupertinoDynamicColor.withBrightness(
    color: CupertinoColors.systemGrey6,
    darkColor: CupertinoColors.black,
  );

  static const CupertinoDynamicColor scaffoldBackground = CupertinoDynamicColor.withBrightness(
    color: CupertinoColors.systemGroupedBackground,
    darkColor: CupertinoColors.black,
  );
}

/// Wordmark widget that renders "Campus" in blue and "Link" in green.
class CampusLinkHeading extends StatelessWidget {
  final double fontSize;
  final FontWeight fontWeight;
  final double letterSpacing;
  final Color? baseColor;

  const CampusLinkHeading({
    super.key,
    this.fontSize = 32,
    this.fontWeight = FontWeight.w700,
    this.letterSpacing = -0.5,
    this.baseColor,
  });

  @override
  Widget build(BuildContext context) {
    final Color resolvedBase = baseColor ?? CupertinoDynamicColor.resolve(CupertinoColors.label, context);

    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          color: resolvedBase,
        ),
        children: const [
          TextSpan(text: 'Campus', style: TextStyle(color: BrandColors.primary)),
          TextSpan(text: 'Link', style: TextStyle(color: BrandColors.accent)),
        ],
      ),
    );
  }
}
