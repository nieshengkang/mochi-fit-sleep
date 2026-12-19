import 'package:material_ui/material_ui.dart';

/// Semantic design tokens matching PRD §12.1 and light/dark UI design.
class MochiThemeTokens extends ThemeExtension<MochiThemeTokens> {
  const MochiThemeTokens({
    required this.pageBackground,
    required this.cardBackground,
    required this.cardMutedBackground,
    required this.cardBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.dividerColor,
    required this.amber,
    required this.amberSoft,
    required this.mint,
    required this.mintSoft,
    required this.lavender,
    required this.lavenderSoft,
    required this.heroStart,
    required this.heroEnd,
    required this.heroBorder,
    required this.tabBarBackground,
    required this.tabBarBorder,
    required this.trackColor,
  });

  final Color pageBackground;
  final Color cardBackground;
  final Color cardMutedBackground;
  final Color cardBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color dividerColor;
  final Color amber;
  final Color amberSoft;
  final Color mint;
  final Color mintSoft;
  final Color lavender;
  final Color lavenderSoft;
  final Color heroStart;
  final Color heroEnd;
  final Color heroBorder;
  final Color tabBarBackground;
  final Color tabBarBorder;
  final Color trackColor;

  static const double cardRadiusLg = 24;
  static const double cardRadiusMd = 16;

  static MochiThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<MochiThemeTokens>() ?? MochiTheme.lightTokens;
  }

  @override
  MochiThemeTokens copyWith({
    Color? pageBackground,
    Color? cardBackground,
    Color? cardMutedBackground,
    Color? cardBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? dividerColor,
    Color? amber,
    Color? amberSoft,
    Color? mint,
    Color? mintSoft,
    Color? lavender,
    Color? lavenderSoft,
    Color? heroStart,
    Color? heroEnd,
    Color? heroBorder,
    Color? tabBarBackground,
    Color? tabBarBorder,
    Color? trackColor,
  }) {
    return MochiThemeTokens(
      pageBackground: pageBackground ?? this.pageBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      cardMutedBackground: cardMutedBackground ?? this.cardMutedBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      dividerColor: dividerColor ?? this.dividerColor,
      amber: amber ?? this.amber,
      amberSoft: amberSoft ?? this.amberSoft,
      mint: mint ?? this.mint,
      mintSoft: mintSoft ?? this.mintSoft,
      lavender: lavender ?? this.lavender,
      lavenderSoft: lavenderSoft ?? this.lavenderSoft,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      heroBorder: heroBorder ?? this.heroBorder,
      tabBarBackground: tabBarBackground ?? this.tabBarBackground,
      tabBarBorder: tabBarBorder ?? this.tabBarBorder,
      trackColor: trackColor ?? this.trackColor,
    );
  }

  @override
  MochiThemeTokens lerp(ThemeExtension<MochiThemeTokens>? other, double t) {
    if (other is! MochiThemeTokens) return this;
    return MochiThemeTokens(
      pageBackground: Color.lerp(pageBackground, other.pageBackground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardMutedBackground: Color.lerp(cardMutedBackground, other.cardMutedBackground, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      mintSoft: Color.lerp(mintSoft, other.mintSoft, t)!,
      lavender: Color.lerp(lavender, other.lavender, t)!,
      lavenderSoft: Color.lerp(lavenderSoft, other.lavenderSoft, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      heroBorder: Color.lerp(heroBorder, other.heroBorder, t)!,
      tabBarBackground: Color.lerp(tabBarBackground, other.tabBarBackground, t)!,
      tabBarBorder: Color.lerp(tabBarBorder, other.tabBarBorder, t)!,
      trackColor: Color.lerp(trackColor, other.trackColor, t)!,
    );
  }
}

class MochiTheme {
  static const MochiThemeTokens lightTokens = MochiThemeTokens(
    pageBackground: Color(0xFFF6F7F9),
    cardBackground: Color(0xFFFFFFFF),
    cardMutedBackground: Color(0xFFF3F4F6),
    cardBorder: Color(0x1418181B),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF52525B),
    textTertiary: Color(0xFF71717A),
    dividerColor: Color(0x1218181B),
    amber: Color(0xFFF59E0B),
    amberSoft: Color(0xFFFEF3C7),
    mint: Color(0xFF10B981),
    mintSoft: Color(0xFFD1FAE5),
    lavender: Color(0xFF8B5CF6),
    lavenderSoft: Color(0xFFEDE9FE),
    heroStart: Color(0xFFFFFDF8),
    heroEnd: Color(0xFFFEF2D4),
    heroBorder: Color(0xFFF6DFAF),
    tabBarBackground: Color(0xFFFFFFFF),
    tabBarBorder: Color(0x1418181B),
    trackColor: Color(0xFFECEEF0),
  );

  static const MochiThemeTokens darkTokens = MochiThemeTokens(
    pageBackground: Color(0xFF0D1324),
    cardBackground: Color(0xFF161E35),
    cardMutedBackground: Color(0xFF1E2946),
    cardBorder: Color(0xFF263254),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFB0BDD5),
    textTertiary: Color(0xFF8E9FBD),
    dividerColor: Color(0x2494A3B8),
    amber: Color(0xFFFBBF24),
    amberSoft: Color(0xFF493723),
    mint: Color(0xFF34D399),
    mintSoft: Color(0xFF193937),
    lavender: Color(0xFFA78BFA),
    lavenderSoft: Color(0xFF332952),
    heroStart: Color(0xFF1A233E),
    heroEnd: Color(0xFF2B2A42),
    heroBorder: Color(0xFF483B39),
    tabBarBackground: Color(0xFF141B30),
    tabBarBorder: Color(0x14FFFFFF),
    trackColor: Color(0xFF344368),
  );

  static ThemeData light() => _build(Brightness.light, lightTokens);

  static ThemeData dark() => _build(Brightness.dark, darkTokens);

  static ThemeData _build(Brightness brightness, MochiThemeTokens tokens) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: tokens.amber,
      brightness: brightness,
      surface: tokens.pageBackground,
    ).copyWith(
      primary: tokens.amber,
      secondary: tokens.mint,
      tertiary: tokens.lavender,
      surface: tokens.pageBackground,
      onSurface: tokens.textPrimary,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.pageBackground,
      cardColor: tokens.cardBackground,
      dividerColor: tokens.dividerColor,
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: ThemeData(brightness: brightness).textTheme.apply(
            bodyColor: tokens.textPrimary,
            displayColor: tokens.textPrimary,
          ),
    );
  }
}
