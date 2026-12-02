import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';

/// Touch-flex preset kenyal ala Apple untuk sheet mengapung (`Struk Singkat`, panel `+`, dan sheet Pengaturan/Akun).
const LiquidGlassFlex receiptSheetTouchFlex = LiquidGlassFlex(
  stretch: 15.0,
  squeeze: 0.48,
  lean: 0.32,
  grip: 0.65,
  compressInward: true,
  holdScale: 0.024,
  tapScale: 0.016,
  maxPull: 44.0,
  advanced: LiquidGlassFlexAdvanced(
    childFollow: 0.58,
    refractionBoost: 0.16,
    stiffness: 260.0,
    damping: 20.0,
    releaseDamping: 12.5,
  ),
);

/// Kurva resistensi karet lembut (`tanh`) untuk over-pull sheet.
double rubberBandTanh(double x) {
  final double e2x = math.exp(2.0 * x.clamp(-10.0, 10.0));
  return (e2x - 1.0) / (e2x + 1.0);
}

/// Style Liquid Glass standar untuk floating sheet Apple iOS 26.
LiquidGlassStyle buildTransactionReceiptGlassStyle({
  required bool isDark,
  required double cornerRadius,
}) {
  return LiquidGlassStyle(
    shape: LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: cornerRadius,
      clipQuality: LiquidGlassClipQuality.exact,
    ),
    color: isDark ? const Color(0xA6141826) : const Color(0xCCFFFFFF),
    saturation: isDark ? 1.15 : 1.25,
    blur: 3.5,
    refractionIndex: isDark ? 1.12 : 1.15,
    refractionWidth: 16.0,
    magnification: 1.02,
    dispersion: 0.0,
    specular: LiquidGlassLight.specular(
      thickness: isDark ? 1.4 : 2.4,
      sharpness: isDark ? 0.42 : 0.62,
      spread: 0.78,
      intensity: isDark ? 0.75 : 1.10,
      color: isDark ? const Color(0x36FFFFFF) : Colors.white,
    ),
    glow: LiquidGlassLight.glow(
      thickness: 1.4,
      spread: 0.65,
      intensity: isDark ? 0.16 : 0.24,
      color: isDark ? const Color(0x36FFFFFF) : const Color(0xFFCBD5E1),
    ),
    shadow: LiquidGlassShadow(
      blur: 24.0,
      opacity: isDark ? 0.36 : 0.14,
      color: isDark ? Colors.black : const Color(0xFF334155),
      offset: const Offset(0, 8),
      insideGlass: false,
    ),
  );
}

typedef FloatingGlassSheetClose = void Function({bool fast});
typedef FloatingGlassSheetBuilder = Widget Function(
  BuildContext context,
  FloatingGlassSheetClose closeSheet,
);

/// Floating Apple-style Liquid Glass sheet reusable dengan fisika pegas kenyal
/// (`liquidGlassSpringStep`), width-bloom saat mendarat, dan rubber-band drag.
class FloatingGlassSheet extends StatefulWidget {
  final bool isDark;
  final FloatingGlassSheetBuilder builder;
  final double cornerRadius;
  final double maxHeightFraction;
  final double? maxHeightCap;

  const FloatingGlassSheet({
    super.key,
    required this.isDark,
    required this.builder,
    this.cornerRadius = 32.0,
    this.maxHeightFraction = 0.86,
    this.maxHeightCap,
  });

  /// Menampilkan [FloatingGlassSheet] sebagai overlay mengapung transparan.
  static Future<T?> show<T>(
    BuildContext context, {
    required bool isDark,
    required FloatingGlassSheetBuilder builder,
    String barrierLabel = 'Tutup Sheet',
    double cornerRadius = 32.0,
    double maxHeightFraction = 0.86,
    double? maxHeightCap,
  }) {
    HapticFeedback.selectionClick();
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: false,
      barrierLabel: barrierLabel,
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (dialogCtx, _, _) => FloatingGlassSheet(
        isDark: isDark,
        cornerRadius: cornerRadius,
        maxHeightFraction: maxHeightFraction,
        maxHeightCap: maxHeightCap,
        builder: builder,
      ),
    );
  }

  /// Menutup [FloatingGlassSheet] terdekat dengan animasi pegas keluar, atau
  /// fallback ke `Navigator.maybePop` bila widget dirender standalone (mis. test).
  static void close(BuildContext context, {bool fast = false}) {
    final state = context.findAncestorStateOfType<_FloatingGlassSheetState>();
    if (state != null) {
      state._requestClose(fast: fast);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  State<FloatingGlassSheet> createState() => _FloatingGlassSheetState();
}

class _FloatingGlassSheetState extends State<FloatingGlassSheet>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration? _lastTick;

  // Entrance/exit spring (0.0 = bawah layar, 1.0 = posisi diam; mentul > 1.0)
  double _yProgress = 0.0;
  double _yVel = 0.0;
  double _yTarget = 1.0;

  // Width bloom spring (0.76 -> melebar ~1.064 saat mentul -> balik ke 1.00)
  double _wProgress = 0.76;
  double _wVel = 0.0;
  double _wTarget = 1.0;

  // Drag + rubber-band spring
  double _dragOffsetY = 0.0;
  double _dragVel = 0.0;
  double _rawPullY = 0.0;
  bool _isDragging = false;
  bool _isClosing = false;
  bool _fastClose = false;

  Size? _measuredSize;
  double? _lastCardWidth;

  @override
  void initState() {
    super.initState();
    _ensureTicking();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    final ticker = _ticker ??= createTicker(_onTick);
    if (!ticker.isActive) {
      _lastTick = null;
      ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final Duration prev = _lastTick ?? elapsed;
    final double dt =
        ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    if (dt <= 0) return;

    bool busy = false;

    final double yStiffness =
        _isClosing ? (_fastClose ? 360.0 : 230.0) : 105.0;
    final double yDamping =
        _isClosing ? (_fastClose ? 38.0 : 30.0) : 12.6;

    final (double ny, double nv) = liquidGlassSpringStep(
      x: _yProgress,
      vel: _yVel,
      target: _yTarget,
      dt: dt,
      stiffness: yStiffness,
      damping: yDamping,
    );
    _yProgress = ny;
    _yVel = nv;

    if ((_yProgress - _yTarget).abs() > 0.0008 || _yVel.abs() > 0.005) {
      busy = true;
    } else {
      _yProgress = _yTarget;
      _yVel = 0.0;
    }

    final (double nw, double nwv) = liquidGlassSpringStep(
      x: _wProgress,
      vel: _wVel,
      target: _wTarget,
      dt: dt,
      stiffness: _isClosing ? 260.0 : 115.0,
      damping: _isClosing ? 28.0 : 8.3,
    );
    _wProgress = nw;
    _wVel = nwv;

    if ((_wProgress - _wTarget).abs() > 0.0008 || _wVel.abs() > 0.005) {
      busy = true;
    } else {
      _wProgress = _wTarget;
      _wVel = 0.0;
    }

    if (!_isDragging &&
        (_dragOffsetY.abs() > 0.1 || _dragVel.abs() > 0.5)) {
      final (double dy, double dv) = liquidGlassSpringStep(
        x: _dragOffsetY,
        vel: _dragVel,
        target: 0.0,
        dt: dt,
        stiffness: 155.0,
        damping: 14.5,
      );
      _dragOffsetY = dy;
      _dragVel = dv;
      busy = true;
    } else if (!_isDragging) {
      _dragOffsetY = 0.0;
      _dragVel = 0.0;
    }

    if (_isClosing && _yProgress <= 0.015) {
      _ticker?.stop();
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    if (!busy) {
      _ticker?.stop();
    }

    if (mounted) setState(() {});
  }

  void _requestClose({bool fast = false}) {
    if (_isClosing) return;
    FocusScope.of(context).unfocus();
    _isClosing = true;
    _fastClose = fast;
    _isDragging = false;
    _yTarget = -0.04;
    _wTarget = 0.90;
    _ensureTicking();
  }

  void _handleMeasuredSize(Size size) {
    if (!mounted || _measuredSize == size) return;
    setState(() => _measuredSize = size);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final double topInset = padding.top + 8.0;
    final double safeBottomMargin = padding.bottom > 0 ? 4.0 : 14.0;
    final double bottomInset =
        math.max(padding.bottom + safeBottomMargin, keyboardInset + 10.0);
    final double cardWidth = (screenSize.width - 28.0).clamp(240.0, 520.0);
    final double availableHeight =
        (screenSize.height - topInset - bottomInset).clamp(200.0, 1200.0);
    final double fractionCap = screenSize.height * widget.maxHeightFraction;
    final double maxCardHeight = (widget.maxHeightCap != null
            ? math.min(availableHeight, widget.maxHeightCap!)
            : math.min(availableHeight, fractionCap))
        .clamp(200.0, availableHeight);

    if (_lastCardWidth != cardWidth) {
      _lastCardWidth = cardWidth;
      _measuredSize = null;
    }

    final Size? clampedSize = _measuredSize == null
        ? null
        : Size(cardWidth, _measuredSize!.height.clamp(0.0, maxCardHeight));
    final double cardHeight =
        clampedSize?.height ?? (screenSize.height * 0.58).clamp(320.0, 520.0);
    final double travelPx = cardHeight + bottomInset + 28.0;
    final double slideDy = (1.0 - _yProgress) * travelPx + _dragOffsetY;

    final double bloomDelta = _wProgress - 1.0;
    final double pullUpStretch = _dragOffsetY < 0
        ? ((-_dragOffsetY) / 42.0 * 0.036).clamp(0.0, 0.04)
        : 0.0;

    final double scaleX = (_wProgress - pullUpStretch * 0.45).clamp(0.74, 1.08);
    final double scaleY =
        (1.0 - bloomDelta * 0.48 + pullUpStretch).clamp(0.94, 1.08);

    final double scrimFactor = _yProgress.clamp(0.0, 1.0);

    final bool isKeyboardOpen = keyboardInset > 0;
    final LiquidGlassStyle glassStyle = buildTransactionReceiptGlassStyle(
      isDark: isDark,
      cornerRadius: widget.cornerRadius,
    );
    // Saat keyboard IME aktif/menganimasi, turunkan ke liteGlass + matikan flex touch
    // agar Gboard & pengetikan tidak frame-drop oleh shader refraksi tiap frame.
    final LiquidGlassStyle effectiveGlassStyle =
        isKeyboardOpen ? glassStyle.copyWith(liteGlass: true) : glassStyle;

    final BoxConstraints boxConstraints = clampedSize == null
        ? BoxConstraints(
            minWidth: cardWidth,
            maxWidth: cardWidth,
            maxHeight: maxCardHeight,
          )
        : BoxConstraints.tight(clampedSize);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  _requestClose();
                },
                child: ColoredBox(
                  color: Colors.black.withValues(
                    alpha: (isDark ? 0.48 : 0.22) * scrimFactor,
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(14, topInset, 14, bottomInset),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Transform.translate(
                  offset: Offset(0, slideDy),
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onVerticalDragStart: (_) {
                        _isDragging = true;
                        _rawPullY = _dragOffsetY;
                        _dragVel = 0.0;
                      },
                      onVerticalDragUpdate: (details) {
                        if (_isClosing) return;
                        _rawPullY += details.delta.dy;
                        final double nextOffset = _rawPullY >= 0
                            ? _rawPullY.clamp(0.0, 260.0)
                            : -42.0 * rubberBandTanh((-_rawPullY) / 76.0);
                        setState(() => _dragOffsetY = nextOffset);
                      },
                      onVerticalDragEnd: (details) {
                        _isDragging = false;
                        if (_isClosing) return;
                        final double v = details.primaryVelocity ?? 0.0;
                        if (v > 360 || _dragOffsetY > 78) {
                          HapticFeedback.selectionClick();
                          _requestClose();
                        } else {
                          _dragVel = v.clamp(-600.0, 600.0);
                          _wVel += 0.52;
                          _ensureTicking();
                        }
                      },
                      child: ConstrainedBox(
                        constraints: boxConstraints,
                        child: LiquidGlassLens(
                          style: effectiveGlassStyle,
                          touch: (clampedSize == null || isKeyboardOpen)
                              ? null
                              : const LiquidGlassTouch.flexing(
                                  receiptSheetTouchFlex,
                                ),
                          child: _DynamicMeasureBox(
                            maxWidth: cardWidth,
                            maxHeight: maxCardHeight,
                            onChange: _handleMeasuredSize,
                            child: RepaintBoundary(
                              child: Builder(
                                builder: (innerCtx) =>
                                    widget.builder(innerCtx, _requestClose),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DynamicMeasureBox extends SingleChildRenderObjectWidget {
  final double maxWidth;
  final double maxHeight;
  final ValueChanged<Size> onChange;

  const _DynamicMeasureBox({
    required this.maxWidth,
    required this.maxHeight,
    required this.onChange,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDynamicMeasureBox(maxWidth, maxHeight, onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDynamicMeasureBox renderObject,
  ) {
    renderObject
      ..maxWidth = maxWidth
      ..maxHeight = maxHeight
      ..onChange = onChange;
  }
}

class _RenderDynamicMeasureBox extends RenderProxyBox {
  double _maxWidth;
  double _maxHeight;
  ValueChanged<Size> onChange;
  Size? _oldSize;

  _RenderDynamicMeasureBox(this._maxWidth, this._maxHeight, this.onChange);

  set maxWidth(double value) {
    if (_maxWidth == value) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  set maxHeight(double value) {
    if (_maxHeight == value) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints incoming) => BoxConstraints(
        minWidth: incoming.minWidth.clamp(0.0, _maxWidth),
        maxWidth: _maxWidth,
        minHeight: 0.0,
        maxHeight: _maxHeight,
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(child.getDryLayout(_childConstraints(constraints)));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    final Size newSize = child.size;
    size = constraints.constrain(newSize);
    if (_oldSize != newSize && !newSize.isEmpty) {
      _oldSize = newSize;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        onChange(newSize);
      });
    }
  }
}

/// Apple-style rounded grabber pill (`36 x 4.5`) sebagai penanda seragam
/// bahwa modal/sheet mengapung dapat ditarik ke bawah untuk menutup.
class SheetDragHandle extends StatelessWidget {
  final Color color;
  final EdgeInsetsGeometry margin;

  const SheetDragHandle({
    super.key,
    required this.color,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4.5,
        margin: margin,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}
