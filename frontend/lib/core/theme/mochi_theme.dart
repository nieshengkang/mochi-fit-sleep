import 'package:material_ui/material_ui.dart';

/// Semantic design tokens aligned 1:1 with the day/midnight visual concept.
class MochiThemeTokens extends ThemeExtension<MochiThemeTokens> {
  const MochiThemeTokens({
    required this.pageBackground,
    required this.cardBackground,
    required this.cardMutedBackground,
    required this.cardBorder,
    required this.cardShadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.dividerColor,
    required this.amber,
    required this.amberBright,
    required this.amberSoft,
    required this.amberText,
    required this.mint,
    required this.mintSoft,
    required this.mintRing,
    required this.mintText,
    required this.lavender,
    required this.lavenderSoft,
    required this.lavenderRing,
    required this.lavenderText,
    required this.heroStart,
    required this.heroEnd,
    required this.heroGlow,
    required this.heroBorder,
    required this.duskHeroStart,
    required this.duskHeroEnd,
    required this.duskHeroGlow,
    required this.duskHeroBorder,
    required this.tabBarBackground,
    required this.tabBarBorder,
    required this.trackColor,
    required this.sportCtaBackground,
    required this.sportCtaText,
    required this.sleepCtaBackground,
    required this.sleepCtaText,
    required this.ambientBgStart,
    required this.ambientBgEnd,
  });

  final Color pageBackground;
  final Color cardBackground;
  final Color cardMutedBackground;
  final Color cardBorder;
  final List<BoxShadow> cardShadow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color dividerColor;
  final Color amber;
  final Color amberBright;
  final Color amberSoft;
  final Color amberText;
  final Color mint;
  final Color mintSoft;
  final Color mintRing;
  final Color mintText;
  final Color lavender;
  final Color lavenderSoft;
  final Color lavenderRing;
  final Color lavenderText;
  final Color heroStart;
  final Color heroEnd;
  final Color heroGlow;
  final Color heroBorder;
  final Color duskHeroStart;
  final Color duskHeroEnd;
  final Color duskHeroGlow;
  final Color duskHeroBorder;
  final Color tabBarBackground;
  final Color tabBarBorder;
  final Color trackColor;
  final Color sportCtaBackground;
  final Color sportCtaText;
  final Color sleepCtaBackground;
  final Color sleepCtaText;
  final Color ambientBgStart;
  final Color ambientBgEnd;

  static const double cardRadius = 23;
  static const double cardRadiusLg = 24;
  static const double cardRadiusMd = 18;

  static MochiThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<MochiThemeTokens>() ?? MochiTheme.lightTokens;
  }

  @override
  MochiThemeTokens copyWith({
    Color? pageBackground,
    Color? cardBackground,
    Color? cardMutedBackground,
    Color? cardBorder,
    List<BoxShadow>? cardShadow,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? dividerColor,
    Color? amber,
    Color? amberBright,
    Color? amberSoft,
    Color? amberText,
    Color? mint,
    Color? mintSoft,
    Color? mintRing,
    Color? mintText,
    Color? lavender,
    Color? lavenderSoft,
    Color? lavenderRing,
    Color? lavenderText,
    Color? heroStart,
    Color? heroEnd,
    Color? heroGlow,
    Color? heroBorder,
    Color? duskHeroStart,
    Color? duskHeroEnd,
    Color? duskHeroGlow,
    Color? duskHeroBorder,
    Color? tabBarBackground,
    Color? tabBarBorder,
    Color? trackColor,
    Color? sportCtaBackground,
    Color? sportCtaText,
    Color? sleepCtaBackground,
    Color? sleepCtaText,
    Color? ambientBgStart,
    Color? ambientBgEnd,
  }) {
    return MochiThemeTokens(
      pageBackground: pageBackground ?? this.pageBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      cardMutedBackground: cardMutedBackground ?? this.cardMutedBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      cardShadow: cardShadow ?? this.cardShadow,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      dividerColor: dividerColor ?? this.dividerColor,
      amber: amber ?? this.amber,
      amberBright: amberBright ?? this.amberBright,
      amberSoft: amberSoft ?? this.amberSoft,
      amberText: amberText ?? this.amberText,
      mint: mint ?? this.mint,
      mintSoft: mintSoft ?? this.mintSoft,
      mintRing: mintRing ?? this.mintRing,
      mintText: mintText ?? this.mintText,
      lavender: lavender ?? this.lavender,
      lavenderSoft: lavenderSoft ?? this.lavenderSoft,
      lavenderRing: lavenderRing ?? this.lavenderRing,
      lavenderText: lavenderText ?? this.lavenderText,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      heroGlow: heroGlow ?? this.heroGlow,
      heroBorder: heroBorder ?? this.heroBorder,
      duskHeroStart: duskHeroStart ?? this.duskHeroStart,
      duskHeroEnd: duskHeroEnd ?? this.duskHeroEnd,
      duskHeroGlow: duskHeroGlow ?? this.duskHeroGlow,
      duskHeroBorder: duskHeroBorder ?? this.duskHeroBorder,
      tabBarBackground: tabBarBackground ?? this.tabBarBackground,
      tabBarBorder: tabBarBorder ?? this.tabBarBorder,
      trackColor: trackColor ?? this.trackColor,
      sportCtaBackground: sportCtaBackground ?? this.sportCtaBackground,
      sportCtaText: sportCtaText ?? this.sportCtaText,
      sleepCtaBackground: sleepCtaBackground ?? this.sleepCtaBackground,
      sleepCtaText: sleepCtaText ?? this.sleepCtaText,
      ambientBgStart: ambientBgStart ?? this.ambientBgStart,
      ambientBgEnd: ambientBgEnd ?? this.ambientBgEnd,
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
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberBright: Color.lerp(amberBright, other.amberBright, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      amberText: Color.lerp(amberText, other.amberText, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      mintSoft: Color.lerp(mintSoft, other.mintSoft, t)!,
      mintRing: Color.lerp(mintRing, other.mintRing, t)!,
      mintText: Color.lerp(mintText, other.mintText, t)!,
      lavender: Color.lerp(lavender, other.lavender, t)!,
      lavenderSoft: Color.lerp(lavenderSoft, other.lavenderSoft, t)!,
      lavenderRing: Color.lerp(lavenderRing, other.lavenderRing, t)!,
      lavenderText: Color.lerp(lavenderText, other.lavenderText, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      heroGlow: Color.lerp(heroGlow, other.heroGlow, t)!,
      heroBorder: Color.lerp(heroBorder, other.heroBorder, t)!,
      duskHeroStart: Color.lerp(duskHeroStart, other.duskHeroStart, t)!,
      duskHeroEnd: Color.lerp(duskHeroEnd, other.duskHeroEnd, t)!,
      duskHeroGlow: Color.lerp(duskHeroGlow, other.duskHeroGlow, t)!,
      duskHeroBorder: Color.lerp(duskHeroBorder, other.duskHeroBorder, t)!,
      tabBarBackground: Color.lerp(tabBarBackground, other.tabBarBackground, t)!,
      tabBarBorder: Color.lerp(tabBarBorder, other.tabBarBorder, t)!,
      trackColor: Color.lerp(trackColor, other.trackColor, t)!,
      sportCtaBackground: Color.lerp(sportCtaBackground, other.sportCtaBackground, t)!,
      sportCtaText: Color.lerp(sportCtaText, other.sportCtaText, t)!,
      sleepCtaBackground: Color.lerp(sleepCtaBackground, other.sleepCtaBackground, t)!,
      sleepCtaText: Color.lerp(sleepCtaText, other.sleepCtaText, t)!,
      ambientBgStart: Color.lerp(ambientBgStart, other.ambientBgStart, t)!,
      ambientBgEnd: Color.lerp(ambientBgEnd, other.ambientBgEnd, t)!,
    );
  }
}

class MochiTheme {
  static const MochiThemeTokens lightTokens = MochiThemeTokens(
    pageBackground: Color(0xFFF6F7F9),
    cardBackground: Color(0xFFFFFFFF),
    cardMutedBackground: Color(0xFFF3F4F7),
    cardBorder: Color(0x10181821),
    cardShadow: <BoxShadow>[
      BoxShadow(color: Color(0x09151829), blurRadius: 24, offset: Offset(0, 8)),
      BoxShadow(color: Color(0x03151829), blurRadius: 4, offset: Offset(0, 1)),
    ],
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF676976),
    textTertiary: Color(0xFF9094A2),
    dividerColor: Color(0x10181821),
    amber: Color(0xFFF99B0A),
    amberBright: Color(0xFFFFBD28),
    amberSoft: Color(0xFFFFF2DA),
    amberText: Color(0xFF9C5306),
    mint: Color(0xFF10B981),
    mintSoft: Color(0xFFDCF8EE),
    mintRing: Color(0x2E10B981),
    mintText: Color(0xFF087653),
    lavender: Color(0xFF8964F4),
    lavenderSoft: Color(0xFFF1EAFF),
    lavenderRing: Color(0x2E8964F4),
    lavenderText: Color(0xFF7955BF),
    heroStart: Color(0xFFFFFEFA),
    heroEnd: Color(0xFFFFF1CE),
    heroGlow: Color(0x88FFE09A),
    heroBorder: Color(0x60F4C66C),
    duskHeroStart: Color(0xFFFFFDFC),
    duskHeroEnd: Color(0xFFF3ECFF),
    duskHeroGlow: Color(0xFFE4D8FF),
    duskHeroBorder: Color(0xFFE8E2FC),
    tabBarBackground: Color(0xFFFFFFFF),
    tabBarBorder: Color(0x10181821),
    trackColor: Color(0xFFE8EAEF),
    sportCtaBackground: Color(0xFF18181B),
    sportCtaText: Color(0xFFFFCA65),
    sleepCtaBackground: Color(0xFFEDE9FE),
    sleepCtaText: Color(0xFF7C3AED),
    ambientBgStart: Color(0xFFFFF7E6),
    ambientBgEnd: Color(0xFFE5EBF5),
  );

  static const MochiThemeTokens darkTokens = MochiThemeTokens(
    pageBackground: Color(0xFF0D1324),
    cardBackground: Color(0xFF18223A),
    cardMutedBackground: Color(0xFF253050),
    cardBorder: Color(0x24AFC4FF),
    cardShadow: <BoxShadow>[
      BoxShadow(color: Color(0x33050919), blurRadius: 22, offset: Offset(0, 9)),
    ],
    textPrimary: Color(0xFFF6F7FF),
    textSecondary: Color(0xFFB5C1DB),
    textTertiary: Color(0xFF99AACA),
    dividerColor: Color(0x22AFC0EC),
    amber: Color(0xFFFFBA4C),
    amberBright: Color(0xFFFFCF76),
    amberSoft: Color(0xFF3B3040),
    amberText: Color(0xFFFFCF76),
    mint: Color(0xFF45DFAF),
    mintSoft: Color(0x2122D4A5),
    mintRing: Color(0x2E5BDFB3),
    mintText: Color(0xFF7AE4BE),
    lavender: Color(0xFFC7B2FF),
    lavenderSoft: Color(0x26A789FF),
    lavenderRing: Color(0x2EB295FF),
    lavenderText: Color(0xFFC7B2FF),
    heroStart: Color(0xFF202B4C),
    heroEnd: Color(0xFF2C2A41),
    heroGlow: Color(0x5BBF7C40),
    heroBorder: Color(0x38F5D398),
    duskHeroStart: Color(0xFF1E2443),
    duskHeroEnd: Color(0xFF31294C),
    duskHeroGlow: Color(0xFF594777),
    duskHeroBorder: Color(0xFF403764),
    tabBarBackground: Color(0xFF1A243D),
    tabBarBorder: Color(0x359CAEE6),
    trackColor: Color(0xFF485476),
    sportCtaBackground: Color(0xFFFFB039),
    sportCtaText: Color(0xFF33210E),
    sleepCtaBackground: Color(0xFF2E2656),
    sleepCtaText: Color(0xFFDDD6FE),
    ambientBgStart: Color(0xFF111A32),
    ambientBgEnd: Color(0xFF0A1123),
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
