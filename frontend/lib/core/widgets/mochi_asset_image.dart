import 'package:material_ui/material_ui.dart';

import '../theme/mochi_theme.dart';

/// Displays bundled artwork with a safe icon fallback so missing/failed images
/// never block interactive controls (E07).
class MochiAssetImage extends StatelessWidget {
  const MochiAssetImage(
    this.assetPath, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.semanticLabel,
    this.fallbackIcon = Icons.pets_rounded,
  });

  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final String? semanticLabel;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.cardMutedBackground,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            fallbackIcon,
            size: (width != null && width! < 48) ? 20 : 32,
            color: tokens.amber,
          ),
        );
      },
    );
  }
}

/// Shared honest boundary notice dialog when a feature depends on later waves
/// (e.g. login/cloud saving in APP-09/10 or audio playback in APP-08).
Future<void> showHonestBoundaryNotice(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      );
    },
  );
}
