import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import '../models/transaction.dart';
import '../theme/saku_theme.dart';
import 'bank_logo_badge.dart';
import 'bouncy_touch_wrapper.dart';

/// Label tampilan akun/metode pembayaran untuk struk transaksi.
String formatTransactionSourceLabel(String source) {
  final raw = source.trim();
  if (raw.isEmpty || raw.toLowerCase() == 'manual') return 'Tunai / Cash';
  return raw;
}

/// Style Liquid Glass untuk floating `Struk Singkat` sheet.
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

/// Konten penuh `Struk Singkat` yang ditampilkan di dalam `TransactionDetailSheet`.
class TransactionReceiptCardContent extends StatelessWidget {
  final TransactionModel transaction;
  final bool isDark;
  final VoidCallback onClose;
  final VoidCallback? onViewAllHistory;
  final VoidCallback? onDelete;

  const TransactionReceiptCardContent({
    super.key,
    required this.transaction,
    required this.isDark,
    required this.onClose,
    this.onViewAllHistory,
    this.onDelete,
  });

  String get _formattedFullDate {
    try {
      return DateFormat('EEEE, d MMM yyyy • HH:mm', 'id_ID')
          .format(transaction.date);
    } catch (_) {
      return transaction.formattedDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final textColor =
        isDark ? SakuTheme.darkTextPrimary : SakuTheme.lightTextPrimary;
    final secondaryTextColor =
        isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;
    final incomeColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
    final expenseColor =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final statusColor = isIncome ? incomeColor : expenseColor;
    final headerTextColor = textColor.withValues(alpha: isDark ? 0.88 : 0.82);
    final sourceLabel = formatTransactionSourceLabel(transaction.source);
    final note = transaction.note?.trim() ?? '';

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag Handle
                Container(
                  width: 36,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: textColor.withValues(alpha: isDark ? 0.34 : 0.32),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 8),

                // Top Row: Label + Close Button (48dp touch area)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.doc_text_fill,
                          size: 13.5,
                          color: headerTextColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "Struk Singkat",
                          style: TextStyle(
                            color: headerTextColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                    BouncyTouchWrapper(
                      scaleFactor: 0.88,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onClose();
                      },
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.18)
                                  : Colors.black.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Icon(
                                CupertinoIcons.xmark,
                                color: headerTextColor,
                                size: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [

            // ── Hero Receipt Anchor ──
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: transaction.categoryColor
                    .withValues(alpha: isDark ? 0.18 : 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: transaction.categoryColor
                      .withValues(alpha: isDark ? 0.30 : 0.24),
                  width: 0.9,
                ),
              ),
              child: Icon(
                transaction.categoryIcon,
                color: transaction.categoryColor,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),

            Text(
              transaction.title,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),

            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                transaction.formattedAmount,
                style: TextStyle(
                  color: isIncome ? incomeColor : textColor,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: statusColor.withValues(alpha: isDark ? 0.30 : 0.22),
                  width: 0.8,
                ),
              ),
              child: Text(
                isIncome ? "Uang Masuk" : "Pengeluaran",
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── Inset Metadata Platter ──
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.065)
                    : const Color(0xFF0F172A).withValues(alpha: 0.045),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.09)
                      : Colors.black.withValues(alpha: 0.05),
                  width: 0.8,
                ),
              ),
              child: Column(
                children: [
                  _buildReceiptRow(
                    label: "Kategori",
                    valueWidget: Text(
                      transaction.category,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.right,
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  _buildHairlineDivider(isDark),
                  _buildReceiptRow(
                    label: "Akun",
                    valueWidget: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BankLogoBadge(
                          bankKey: transaction.source,
                          name: sourceLabel,
                          size: 18,
                          borderRadius: 5,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            sourceLabel,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  _buildHairlineDivider(isDark),
                  _buildReceiptRow(
                    label: "Waktu",
                    valueWidget: Text(
                      _formattedFullDate,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                      textAlign: TextAlign.right,
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  if (note.isNotEmpty) ...[
                    _buildHairlineDivider(isDark),
                    _buildReceiptRow(
                      label: "Catatan",
                      valueWidget: Text(
                        note,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.right,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      secondaryTextColor: secondaryTextColor,
                    ),
                  ],
                ],
              ),
            ),

            if (onViewAllHistory != null || onDelete != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  if (onViewAllHistory != null) ...[
                    Expanded(
                      child: _buildActionButton(
                        label: "Semua Riwayat",
                        icon: CupertinoIcons.list_bullet,
                        color: textColor,
                        bgColor: isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.black.withValues(alpha: 0.06),
                        borderColor: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.07),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onViewAllHistory!();
                        },
                      ),
                    ),
                    if (onDelete != null) const SizedBox(width: 10),
                  ],
                  if (onDelete != null)
                    Expanded(
                      child: _buildActionButton(
                        label: "Hapus",
                        icon: CupertinoIcons.trash,
                        color: expenseColor,
                        bgColor: expenseColor.withValues(
                          alpha: isDark ? 0.16 : 0.10,
                        ),
                        borderColor: expenseColor.withValues(alpha: 0.28),
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          onDelete!();
                        },
                      ),
                    ),
                ],
              ),
            ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptRow({
    required String label,
    required Widget valueWidget,
    required Color secondaryTextColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHairlineDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Divider(
        height: 1,
        thickness: 0.5,
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.07),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return BouncyTouchWrapper(
      scaleFactor: 0.96,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 15.5),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Touch-flex preset kenyal ala Apple untuk sheet mengapung (`Struk Singkat` & panel `+`).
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

/// Latar belakang geser-untuk-hapus gaya iOS (ikon tong sampah + label "Hapus").
Widget buildSwipeDeleteBackground() {
  return Container(
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 20),
    color: const Color(0xFFFF3B30),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          CupertinoIcons.trash_fill,
          color: Colors.white,
          size: 18,
        ),
        SizedBox(width: 6),
        Text(
          'Hapus',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ],
    ),
  );
}

/// Floating Apple-style Liquid Glass sheet dengan fisika pegas kenyal (`liquidGlassSpringStep`).
class TransactionDetailSheet extends StatefulWidget {
  final TransactionModel transaction;
  final bool isDark;
  final VoidCallback? onDelete;
  final VoidCallback? onViewAllHistory;

  const TransactionDetailSheet({
    super.key,
    required this.transaction,
    required this.isDark,
    this.onDelete,
    this.onViewAllHistory,
  });

  static Future<void> show(
    BuildContext context, {
    required TransactionModel transaction,
    required bool isDark,
    VoidCallback? onDelete,
    VoidCallback? onViewAllHistory,
  }) {
    HapticFeedback.selectionClick();
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Tutup Struk Singkat',
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (dialogCtx, _, _) => TransactionDetailSheet(
        transaction: transaction,
        isDark: isDark,
        onDelete: onDelete,
        onViewAllHistory: onViewAllHistory,
      ),
    );
  }

  @override
  State<TransactionDetailSheet> createState() => _TransactionDetailSheetState();
}

class _TransactionDetailSheetState extends State<TransactionDetailSheet>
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
  double? _lastMaxHeight;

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
    _isClosing = true;
    _fastClose = fast;
    _isDragging = false;
    _yTarget = -0.04;
    _wTarget = 0.90;
    _ensureTicking();
  }

  void _handleMeasuredSize(Size size) {
    if (!mounted) return;
    if (_measuredSize == size) return;
    setState(() => _measuredSize = size);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double topInset = padding.top + 8.0;
    final double bottomInset = padding.bottom + 12.0;
    final double cardWidth = (screenSize.width - 28.0).clamp(240.0, 520.0);
    final double maxCardHeight =
        (screenSize.height - topInset - bottomInset).clamp(240.0, 620.0);

    if (_lastCardWidth != cardWidth || _lastMaxHeight != maxCardHeight) {
      _lastCardWidth = cardWidth;
      _lastMaxHeight = maxCardHeight;
      _measuredSize = null;
    }

    final double cardHeight =
        _measuredSize?.height ?? (screenSize.height * 0.58).clamp(320.0, 520.0);
    final double travelPx = cardHeight + bottomInset + 28.0;
    final double slideDy = (1.0 - _yProgress) * travelPx + _dragOffsetY;

    // Coupled width-bloom & jelly squash:
    // Naik ramping (0.76), melebar lembut melewati 1.0 (~1.064) saat mendarat mentul,
    // lalu kembali mulus ke proporsi normal (1.00).
    final double bloomDelta = _wProgress - 1.0;
    final double pullUpStretch = _dragOffsetY < 0
        ? ((-_dragOffsetY) / 42.0 * 0.036).clamp(0.0, 0.04)
        : 0.0;

    final double scaleX = (_wProgress - pullUpStretch * 0.45).clamp(0.74, 1.08);
    final double scaleY =
        (1.0 - bloomDelta * 0.48 + pullUpStretch).clamp(0.94, 1.08);

    final double scrimFactor = _yProgress.clamp(0.0, 1.0);

    final LiquidGlassStyle glassStyle = buildTransactionReceiptGlassStyle(
      isDark: isDark,
      cornerRadius: 32,
    );

    final Widget content = TransactionReceiptCardContent(
      transaction: widget.transaction,
      isDark: isDark,
      onClose: _requestClose,
      onViewAllHistory: widget.onViewAllHistory != null
          ? () {
              widget.onViewAllHistory!();
              _requestClose(fast: true);
            }
          : null,
      onDelete: widget.onDelete != null
          ? () {
              widget.onDelete!();
              _requestClose(fast: true);
            }
          : null,
    );

    final BoxConstraints boxConstraints = _measuredSize == null
        ? BoxConstraints(
            minWidth: cardWidth,
            maxWidth: cardWidth,
            maxHeight: maxCardHeight,
          )
        : BoxConstraints.tight(_measuredSize!);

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
                        child: _MeasureSize(
                          onChange: _handleMeasuredSize,
                          child: LiquidGlassLens(
                            style: glassStyle,
                            touch: _measuredSize == null
                                ? null
                                : const LiquidGlassTouch.flexing(
                                    receiptSheetTouchFlex,
                                  ),
                            child: content,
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

class _MeasureSize extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;

  const _MeasureSize({
    required this.onChange,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  ValueChanged<Size> onChange;
  Size? _oldSize;

  _RenderMeasureSize(this.onChange);

  @override
  void performLayout() {
    super.performLayout();
    final Size newSize = child?.size ?? Size.zero;
    if (_oldSize == newSize || newSize.isEmpty) return;
    _oldSize = newSize;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onChange(newSize);
    });
  }
}
