import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

/// Floating Capsule Island Top Bar (Opsi A)
///
/// An ultra-luxurious floating top bar island with real liquid glass refraction,
/// specular edge illumination, and soft-body touch elasticity (LiquidGlassTouch).
class LiquidTopBar extends StatelessWidget {
  final Widget left;
  final Widget? right;
  final bool isDark;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;

  const LiquidTopBar({
    super.key,
    required this.left,
    this.right,
    required this.isDark,
    this.margin = const EdgeInsets.fromLTRB(16, 10, 16, 8),
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    // Smoked Obsidian in Dark Mode / Pristine Crystal Ice in Light Mode
    final islandStyle = LiquidGlassStyle(
      shape: const LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: 22,
      ),
      color: isDark
          ? const Color(0xFF1C1C1E).withValues(alpha: 0.82)
          : Colors.white.withValues(alpha: 0.80),
      blur: 16.0,
      refractionIndex: 1.12,
      refractionWidth: 10,
      specular: LiquidGlassLight.specular(
        thickness: 3.5,
        intensity: isDark ? 0.85 : 1.0,
      ),
      shadow: LiquidGlassShadow(
        blur: 16,
        opacity: isDark ? 0.45 : 0.08,
        color: isDark ? Colors.black : const Color(0xFF0F172A),
      ),
    );

    return Container(
      margin: margin,
      child: LiquidGlassLens(
        style: islandStyle,
        touch: const LiquidGlassTouch(
          flex: LiquidGlassFlex.subtle(),
        ),
        child: Padding(
          padding: padding,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: left),
              if (right != null) ...[
                const SizedBox(width: 8),
                right!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pinned floating iOS 26-style Liquid Glass action pill (`< Kembali`, `• Auto-Catat`).
///
/// Menyediakan ukuran kapsul (`118 x 38`), jarak aman status bar (`topIslandPadding`),
/// shader [LiquidGlassTabBar.defaultStyle], serta animasi tahan-tarik kenyal ([jellyTouch])
/// yang melar saat ditarik dan memantul kembali ke bentuk semula saat dilepas.
class FloatingHeaderPill extends StatelessWidget {
  final AlignmentGeometry alignment;
  final VoidCallback onTap;
  final ValueChanged<bool>? onInteractionChanged;
  final Widget child;
  final double width;
  final double height;

  const FloatingHeaderPill({
    super.key,
    required this.alignment,
    required this.onTap,
    required this.child,
    this.onInteractionChanged,
    this.width = defaultWidth,
    this.height = defaultHeight,
  });

  static const double defaultWidth = 118.0;
  static const double defaultHeight = 38.0;

  static double resolveTopPadding(BuildContext context) {
    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    return statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;
  }

  static final LiquidGlassStyle pillGlassStyle =
      LiquidGlassTabBar.defaultStyle.copyWith(
    shape: const LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: 19,
      clipQuality: LiquidGlassClipQuality.exact,
    ),
  );

  static const LiquidGlassTouch jellyTouch = LiquidGlassTouch(
    flex: LiquidGlassFlex(
      stretch: 9,
      squeeze: 0.35,
      lean: 0.22,
      grip: 0.55,
      compressInward: true,
      holdScale: 0.02,
      tapScale: 0.018,
      maxPull: 22,
      advanced: LiquidGlassFlexAdvanced(
        childFollow: 0.45,
        refractionBoost: 0.12,
        stiffness: 320,
        damping: 22,
        releaseDamping: 18,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final double topIslandPadding = resolveTopPadding(context);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, topIslandPadding, 16, 6),
        child: Align(
          alignment: alignment,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => onInteractionChanged?.call(true),
            onPointerUp: (_) => onInteractionChanged?.call(false),
            onPointerCancel: (_) => onInteractionChanged?.call(false),
            child: SizedBox(
              width: width,
              height: height,
              child: LiquidGlassLens(
                style: pillGlassStyle,
                touch: jellyTouch,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
