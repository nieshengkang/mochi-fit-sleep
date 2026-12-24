import 'package:material_ui/material_ui.dart';

import '../theme/mochi_theme.dart';
import 'mochi_asset_image.dart';

/// Shared page backdrop painting the midnight sky radial glow and subtle stars
/// when dark mode is active, matching the visual concept sheet.
class MochiPageBackdrop extends StatelessWidget {
  const MochiPageBackdrop({
    super.key,
    required this.child,
    this.forceMidnight = false,
  });

  final Widget child;
  final bool forceMidnight;

  @override
  Widget build(BuildContext context) {
    final isDark = forceMidnight || Theme.of(context).brightness == Brightness.dark;
    if (!isDark) {
      return child;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-0.08, -1.0),
                end: Alignment(0.08, 1.0),
                colors: <Color>[
                  Color(0xFF121C36),
                  Color(0xFF0D1324),
                ],
                stops: <double>[0.0, 0.67],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.68, -1.16),
                radius: 1.1,
                colors: <Color>[
                  Color(0xFF263660),
                  Color(0x00263660),
                ],
                stops: <double>[0.0, 0.75],
              ),
            ),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 424,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _MidnightSkyStarsPainter(),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _MidnightSkyStarsPainter extends CustomPainter {
  const _MidnightSkyStarsPainter();

  static const List<List<double>> _dots = <List<double>>[
    <double>[24, 144, 1.0],
    <double>[90, 107, 0.75],
    <double>[75, 83, 1.0],
    <double>[223, 98, 0.72],
    <double>[327, 58, 1.0],
    <double>[118, 68, 0.8],
    <double>[154, 126, 0.7],
    <double>[56, 194, 0.55],
    <double>[325, 191, 0.85],
    <double>[362, 229, 0.5],
    <double>[300, 126, 0.65],
    <double>[366, 122, 0.55],
    <double>[339, 269, 1.0],
    <double>[98, 335, 0.55],
    <double>[72, 276, 0.6],
    <double>[57, 317, 1.0],
    <double>[351, 330, 0.7],
    <double>[43, 374, 0.62],
    <double>[300, 378, 0.75],
    <double>[228, 365, 0.5],
    <double>[150, 50, 0.54],
    <double>[273, 48, 0.62],
    <double>[316, 225, 1.0],
    <double>[115, 154, 0.8],
    <double>[98, 373, 0.9],
    <double>[23, 266, 0.75],
  ];

  static const List<List<double>> _sparkles = <List<double>>[
    <double>[113, 106, 3.0],
    <double>[345, 146, 4.0],
    <double>[32, 206, 3.5],
    <double>[346, 308, 2.5],
    <double>[270, 82, 2.5],
    <double>[91, 305, 3.0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 390.0;
    final sy = size.height / 424.0;

    for (int i = 0; i < _dots.length; i++) {
      final dot = _dots[i];
      final y = dot[1] * sy;
      final fade = (1.0 - (y / (size.height * 0.82))).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final baseAlpha = (0.44 + (i % 4) * 0.14) * 0.42 * fade;
      final color = i % 3 != 0
          ? const Color(0xFFFFE5BA)
          : const Color(0xFFD0DBFF);
      canvas.drawCircle(
        Offset(dot[0] * sx, y),
        dot[2],
        Paint()..color = color.withValues(alpha: baseAlpha),
      );
    }

    for (final s in _sparkles) {
      final cx = s[0] * sx;
      final cy = s[1] * sy;
      final r = s[2];
      final fade = (1.0 - (cy / (size.height * 0.82))).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      final path = Path()
        ..moveTo(cx, cy - r)
        ..quadraticBezierTo(cx + r * 0.06, cy - r * 0.06, cx + r * 0.78, cy)
        ..quadraticBezierTo(cx + r * 0.06, cy + r * 0.06, cx, cy + r)
        ..quadraticBezierTo(cx - r * 0.06, cy + r * 0.06, cx - r * 0.78, cy)
        ..quadraticBezierTo(cx - r * 0.06, cy - r * 0.06, cx, cy - r)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = const Color(0xFFFFDEA0).withValues(alpha: 0.44 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MidnightSkyStarsPainter oldDelegate) => false;
}

/// Standard rounded card matching `.card`, `.midnight .card`, and `.night .card`.
class MochiCard extends StatelessWidget {
  const MochiCard({
    super.key,
    required this.child,
    this.padding,
    this.radius = MochiThemeTokens.cardRadius,
    this.onTap,
    this.borderColor,
    this.glassNight = false,
    this.forceDark = false,
    this.selected = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? borderColor;
  final bool glassNight;
  final bool forceDark;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final br = BorderRadius.circular(radius);

    Gradient? gradient;
    Color? solidColor;
    Color effectiveBorder = borderColor ?? tokens.cardBorder;
    List<BoxShadow> shadows = tokens.cardShadow;

    if (glassNight) {
      gradient = const LinearGradient(
        begin: Alignment(-0.8, -0.8),
        end: Alignment(0.9, 0.9),
        colors: <Color>[Color(0xEF222B48), Color(0xEF101930)],
      );
      effectiveBorder = borderColor ?? const Color(0x2EBCCBFF);
      shadows = const <BoxShadow>[
        BoxShadow(color: Color(0x55080C1F), blurRadius: 22, offset: Offset(0, 10)),
      ];
    } else if (isDark) {
      gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: selected
            ? const <Color>[Color(0xFF3A3142), Color(0xFF23253D)]
            : const <Color>[Color(0xFF1D2845), Color(0xFF161F37)],
        stops: const <double>[0.0, 0.77],
      );
      effectiveBorder = borderColor ??
          (selected ? const Color(0x99FFCA65) : const Color(0x24AFC4FF));
    } else {
      solidColor = selected ? tokens.amberSoft : tokens.cardBackground;
      if (selected && borderColor == null) {
        effectiveBorder = tokens.amber;
      }
    }

    Widget content = padding != null ? Padding(padding: padding!, child: child) : child;
    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: br,
          child: content,
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: solidColor,
        gradient: gradient,
        borderRadius: br,
        border: Border.all(color: effectiveBorder, width: selected ? 1.4 : 1.0),
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: br,
        child: content,
      ),
    );
  }
}

/// Warm hero / highlight banner card matching `.card.warm` and `.midnight .card.warm`.
class MochiWarmCard extends StatelessWidget {
  const MochiWarmCard({
    super.key,
    required this.child,
    this.padding,
    this.radius = MochiThemeTokens.cardRadius,
    this.minHeight,
    this.forceDark = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final double? minHeight;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final br = BorderRadius.circular(radius);

    return Container(
      constraints: minHeight != null ? BoxConstraints(minHeight: minHeight!) : null,
      decoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(
          color: isDark ? const Color(0x38F5D398) : const Color(0x60F4C66C),
        ),
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment(-0.85, -0.7),
                end: Alignment(0.95, 0.85),
                colors: <Color>[
                  Color(0xFF202B4C),
                  Color(0xFF19223D),
                  Color(0xFF2C2A41),
                ],
                stops: <double>[0.0, 0.63, 1.0],
              )
            : const LinearGradient(
                begin: Alignment(-0.85, -0.8),
                end: Alignment(0.9, 0.9),
                colors: <Color>[
                  Color(0xFFFFFEFA),
                  Color(0xFFFFF7E7),
                  Color(0xFFFFF1CE),
                ],
                stops: <double>[0.0, 0.62, 1.0],
              ),
        boxShadow: isDark
            ? const <BoxShadow>[
                BoxShadow(color: Color(0x3D050919), blurRadius: 22, offset: Offset(0, 9)),
              ]
            : const <BoxShadow>[
                BoxShadow(color: Color(0x0B151829), blurRadius: 24, offset: Offset(0, 8)),
                BoxShadow(color: Color(0x04151829), blurRadius: 4, offset: Offset(0, 1)),
              ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? const RadialGradient(
                            center: Alignment(0.60, 0.24),
                            radius: 0.92,
                            colors: <Color>[
                              Color(0x5BBF7C40),
                              Color(0x00BF7C40),
                            ],
                            stops: <double>[0.0, 0.76],
                          )
                        : const RadialGradient(
                            center: Alignment(0.66, 0.08),
                            radius: 0.85,
                            colors: <Color>[
                              Color(0x88FFE09A),
                              Color(0x00FFE09A),
                            ],
                            stops: <double>[0.0, 0.68],
                          ),
                  ),
                ),
              ),
            ),
            if (isDark) ...[
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(1.14, -1.0),
                        radius: 0.95,
                        colors: <Color>[
                          Color(0x8A594770),
                          Color(0x00594770),
                        ],
                        stops: <double>[0.0, 0.71],
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _WarmCardSparklesPainter(),
                  ),
                ),
              ),
            ],
            if (padding != null) Padding(padding: padding!, child: child) else child,
          ],
        ),
      ),
    );
  }
}

class _WarmCardSparklesPainter extends CustomPainter {
  const _WarmCardSparklesPainter();

  static const List<List<double>> _points = <List<double>>[
    <double>[0.48, 0.26, 1.1, 0.62],
    <double>[0.62, 0.12, 1.0, 0.49],
    <double>[0.95, 0.16, 1.4, 0.55],
    <double>[0.55, 0.77, 1.1, 0.59],
    <double>[0.92, 0.79, 1.25, 0.49],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in _points) {
      canvas.drawCircle(
        Offset(size.width * p[0], size.height * p[1]),
        p[2],
        Paint()..color = const Color(0xFFFFE6A6).withValues(alpha: p[3]),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WarmCardSparklesPainter oldDelegate) => false;
}

/// Renders bundled Mochi artwork with a soft warm radial halo behind the dark
/// mascot in midnight dark mode so the silhouette separates crisply from cards.
class MochiGlowMascot extends StatelessWidget {
  const MochiGlowMascot(
    this.assetPath, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.semanticLabel,
    this.forceDark = false,
    this.haloStrength = 1.0,
  });

  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final String? semanticLabel;
  final bool forceDark;
  final double haloStrength;

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final img = MochiAssetImage(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      semanticLabel: semanticLabel,
    );
    if (!isDark || haloStrength <= 0) {
      return img;
    }

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFFFFCE86).withValues(alpha: 0.28 * haloStrength),
                      const Color(0xFFFF9D45).withValues(alpha: 0.11 * haloStrength),
                      const Color(0x00FF9D45),
                    ],
                    stops: const <double>[0.0, 0.48, 0.78],
                  ),
                ),
              ),
            ),
          ),
          img,
        ],
      ),
    );
  }
}

/// Full-pill CTA button matching `.tiny`, `.cta`, and `.homehero .tiny`.
class MochiGoldPillButton extends StatelessWidget {
  const MochiGoldPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.height = 40,
    this.expand = false,
    this.darkPillInLight = false,
    this.secondaryDark = false,
    this.outlined = false,
    this.fontSize = 13.5,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget? leading;
  final double height;
  final bool expand;
  final bool darkPillInLight;
  final bool secondaryDark;
  final bool outlined;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final br = BorderRadius.circular(99);

    Gradient? gradient;
    Color? background;
    Color ink;
    Border? border;
    List<BoxShadow>? shadows;

    if (outlined) {
      background = isDark ? const Color(0xFF222D4B) : Colors.white;
      ink = isDark ? const Color(0xFFF2F4FF) : const Color(0xFF222128);
      border = Border.all(
        color: isDark ? const Color(0x5196AEDE) : const Color(0xFFDFE0E7),
      );
    } else if (secondaryDark) {
      background = isDark ? const Color(0xFF263354) : const Color(0xFF202127);
      ink = Colors.white;
      border = isDark ? Border.all(color: const Color(0x36A8BEF2)) : null;
    } else if (darkPillInLight && !isDark) {
      background = const Color(0xFF18181B);
      ink = const Color(0xFFFFCA65);
      shadows = const <BoxShadow>[
        BoxShadow(color: Color(0x1E18181B), blurRadius: 12, offset: Offset(0, 4)),
      ];
    } else {
      gradient = isDark
          ? const LinearGradient(
              begin: Alignment(-0.9, -0.4),
              end: Alignment(0.95, 0.4),
              colors: <Color>[Color(0xFFFFDB85), Color(0xFFFFB039)],
            )
          : const LinearGradient(
              begin: Alignment(-0.9, -0.4),
              end: Alignment(0.95, 0.4),
              colors: <Color>[Color(0xFFFFBD28), Color(0xFFFF7610)],
            );
      ink = isDark ? const Color(0xFF33210E) : const Color(0xFF372308);
      shadows = <BoxShadow>[
        BoxShadow(
          color: isDark ? const Color(0x24FFAE36) : const Color(0x28F49518),
          blurRadius: 17,
          offset: const Offset(0, 5),
        ),
      ];
    }

    final inner = Padding(
      padding: EdgeInsets.symmetric(horizontal: expand ? 20 : 16, vertical: 8),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: ink,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    );

    return Opacity(
      opacity: onTap == null ? 0.58 : 1.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          gradient: gradient,
          borderRadius: br,
          border: border,
          boxShadow: shadows,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: height,
            minWidth: expand ? double.infinity : 0,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: br,
              child: inner,
            ),
          ),
        ),
      ),
    );
  }
}

enum MochiBadgeTone { orange, lilac, blue, green }

/// 32x32 rounded icon badge matching `.bit` in day and midnight themes.
class MochiIconBadge extends StatelessWidget {
  const MochiIconBadge({
    super.key,
    required this.tone,
    required this.child,
    this.size = 34,
    this.forceDark = false,
  });

  final MochiBadgeTone tone;
  final Widget child;
  final double size;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final Color bg;
    switch (tone) {
      case MochiBadgeTone.orange:
        bg = isDark ? const Color(0x21FFAD34) : const Color(0xFFFFF0D6);
        break;
      case MochiBadgeTone.lilac:
        bg = isDark ? const Color(0x26A789FF) : const Color(0xFFF1EAFF);
        break;
      case MochiBadgeTone.blue:
        bg = isDark ? const Color(0x285991FC) : const Color(0xFFE9EFFF);
        break;
      case MochiBadgeTone.green:
        bg = isDark ? const Color(0x2122D4A5) : const Color(0xFFDCF8EE);
        break;
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: child,
    );
  }
}
