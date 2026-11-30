import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import '../models/transaction.dart';
import '../services/ai_advisor.dart';
import '../theme/saku_theme.dart';

/// Screen Analisa AI Minimalist & Luxe
/// Desain Apple Intelligence (iOS 18 / VisionOS):
/// - Apple Large Title murni tanpa floating pill redundan.
/// - Apple Intelligence Fluid Hero Pod dengan iridescent chromatic glow.
/// - Tombol pemicu magnetik kenyal (fluid tactile recoil) saat ditekan.
/// - Alokasi 50/30/20 minimalis dalam wadah kaca terpadu.
/// - Siri Suggestion Tiles: rekomendasi terstruktur, bukan wall-of-text kaku.
class AIInsightsScreen extends StatefulWidget {
  final List<TransactionModel> transactions;
  final bool isDark;
  final ValueListenable<int>? scanSignal;
  final ValueChanged<bool>? onScanningChanged;

  const AIInsightsScreen({
    super.key,
    required this.transactions,
    required this.isDark,
    this.scanSignal,
    this.onScanningChanged,
  });

  @override
  State<AIInsightsScreen> createState() => _AIInsightsScreenState();
}

class _AIInsightsScreenState extends State<AIInsightsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _scanController;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1550),
    );
    widget.scanSignal?.addListener(_handleExternalScan);
  }

  @override
  void didUpdateWidget(covariant AIInsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scanSignal != widget.scanSignal) {
      oldWidget.scanSignal?.removeListener(_handleExternalScan);
      widget.scanSignal?.addListener(_handleExternalScan);
    }
  }

  @override
  void dispose() {
    widget.scanSignal?.removeListener(_handleExternalScan);
    _scanController.dispose();
    super.dispose();
  }

  void _handleExternalScan() {
    if (!mounted) return;
    _triggerScan();
  }

  void _triggerScan() async {
    if (_isScanning) return;
    HapticFeedback.mediumImpact();
    setState(() => _isScanning = true);
    widget.onScanningChanged?.call(true);
    _scanController.forward(from: 0.0);

    // Haptic rhythm sequence matching swim -> merge -> detach
    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted && _isScanning) HapticFeedback.selectionClick();

    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted && _isScanning) HapticFeedback.selectionClick();

    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    // Final lock-in haptic
    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 90), () {
      if (mounted) HapticFeedback.lightImpact();
    });
    setState(() => _isScanning = false);
    widget.onScanningChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final health = LocalAIAdvisor.analyze(widget.transactions);

    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor = isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double topIslandPadding = statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;

    const primaryBlue = Color(0xFF007AFF);
    final systemRed = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final gradeColor = !health.hasEnoughData
        ? secondaryTextColor
        : health.score >= 70
            ? primaryBlue
            : (health.score >= 50 ? secondaryTextColor : systemRed);

    // Filter out the redundant privacy line since the footer already displays it
    final filteredInsights = health.insights
        .where((s) =>
            !s.contains('100% lokal') &&
            !s.contains('tanpa koneksi internet') &&
            !s.contains('🔒'))
        .toList();
    final visibleInsights =
        filteredInsights.isNotEmpty ? filteredInsights : health.insights;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // ── KONTEN SCROLLABLE (OVERSCROLL OFF AGAR LENSA IMPELLER BEBAS FLICKER) ──
          ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Spacer top clearance
                SliverToBoxAdapter(
                  child: SizedBox(height: topIslandPadding + 10),
                ),

                // ── 1. APPLE LARGE TITLE HEADER ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Analisa Finansial",
                          style: TextStyle(
                            color: textColor,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.0,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          "Bulan Ini • Arus Kas & Alokasi",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 6)),

                // ── 2. HERO LIQUID GLASS BLENDER (WATER-DROP MERGING CLUSTER) ──
                SliverToBoxAdapter(
                  child: _buildLiquidBlenderHeroCard(
                    health: health,
                    gradeColor: gradeColor,
                    accentBlue: primaryBlue,
                    systemRed: systemRed,
                    textColor: textColor,
                    secondaryTextColor: secondaryTextColor,
                  ),
                ),

              // ── 3. SECTION: ALOKASI KAS (ATURAN 50 / 30 / 20) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 7),
                  child: Text(
                    "ALOKASI KAS (ATURAN 50 / 30 / 20)",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  decoration: SakuTheme.groupedCardDecoration(isDark: isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _buildAllocationCardBody(
                        health: health,
                        isDark: isDark,
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                    ),
                  ),
                ),
              ),

              // ── 4. SECTION: WAWASAN FINANSIAL ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 7),
                  child: Text(
                    "WAWASAN FINANSIAL",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  decoration: SakuTheme.groupedCardDecoration(isDark: isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      children: [
                        for (int i = 0; i < visibleInsights.length; i++) ...[
                          _buildInsightTile(
                            rawInsight: visibleInsights[i],
                            textColor: textColor,
                            secondaryTextColor: secondaryTextColor,
                            isDark: isDark,
                          ),
                          if (i < visibleInsights.length - 1)
                            Padding(
                              padding: const EdgeInsets.only(left: 69, right: 16),
                              child: Divider(
                                height: 1,
                                thickness: 0.5,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : const Color(0xFF3C3C43).withValues(alpha: 0.12),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // ── FOOTER PRIVASI MUTLAK ON-DEVICE ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.checkmark_shield_fill,
                          color: Color(0xFF007AFF),
                          size: 13,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            "Kalkulasi lokal di prosesor HP • Privasi mutlak tanpa cloud",
                            style: TextStyle(
                              color: secondaryTextColor.withValues(alpha: 0.78),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom Clearance Spacer (Adaptif terhadap Navigation/Gesture Bar)
              SliverToBoxAdapter(child: SizedBox(height: 112 + bottomInset)),
            ],
          ),
          ),

          // ── STATUS BAR FEATHERED BLUR (HANYA AREA STATUS BAR) ──
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: statusBarHeight > 0 ? statusBarHeight + 8 : 44,
            child: IgnorePointer(
              child: LiquidGlassScrollEdge(
                edge: LiquidGlassEdge.top,
                style: LiquidGlassScrollEdgeStyle.soft,
                blur: 9.0,
                blurCurve: Curves.easeInQuart,
                curve: Curves.easeOutCubic,
                color: widget.isDark
                    ? const Color(0xFF03050D).withValues(alpha: 0.72)
                    : const Color(0xFFF6F8FC).withValues(alpha: 0.68),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Hero Liquid Glass Water-Drop Cluster: terpisah bersih saat diam, berenang menyatu saat diperbarui
  Widget _buildLiquidBlenderHeroCard({
    required FinancialHealthScore health,
    required Color gradeColor,
    required Color accentBlue,
    required Color systemRed,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    const double cardHeight = 282;

    return AnimatedBuilder(
      animation: _scanController,
      builder: (context, _) {
        final t = _scanController.value;
        final double bounce = _isScanning
            ? math.sin(Curves.easeInOutSine.transform(t) * math.pi)
            : 0.0;

        final int displayScore;
        if (!health.hasEnoughData) {
          displayScore = 0;
        } else if (_isScanning) {
          final progress = Curves.easeOutCubic.transform(t);
          final startScore =
              (health.score > 30 ? health.score - 25 : 55).clamp(10, 95);
          final jitter = (math.sin(t * 22) * 3).round();
          displayScore =
              ((startScore + (health.score - startScore) * progress) + jitter)
                  .round()
                  .clamp(0, 100);
        } else {
          displayScore = health.score;
        }

        final double ringProgress = _isScanning
            ? ((t * 1.15).clamp(0.05, 1.0))
            : (health.hasEnoughData
                ? (displayScore / 100.0).clamp(0.04, 1.0)
                : 0.0);

        final String displayGrade =
            _isScanning ? "MENGKALKULASI..." : health.grade.toUpperCase();

        return Container(
          height: cardHeight,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF007AFF).withValues(alpha: 0.12 + bounce * 0.12),
                blurRadius: 24 + bounce * 10,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double w = constraints.maxWidth;
                final double pillWidth = w - 28;
                final Color savingPillTint =
                    health.savingsRate < 0 ? systemRed : accentBlue;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Layer 1: Kanvas Aurora Kromatik Kontras
                    CustomPaint(
                      painter: _HeroAuroraBackdropPainter(
                        scanPhase: _isScanning ? t : 0.0,
                        isScanning: _isScanning,
                      ),
                    ),

                    // Layer 2: LiquidGlassBlender (smoothness 44 -> diam terpisah, scan berenang & menyatu)
                    LiquidGlassBlender(
                      smoothness: 44,
                      style: LiquidGlassStyle(
                        color: Colors.white.withValues(alpha: 0.56),
                        blur: 5.5,
                        saturation: 1.80,
                        refractionIndex: 1.24,
                        refractionWidth: 18.0,
                        magnification: 1.05,
                        dispersion: 0.45,
                        specular: const LiquidGlassLight.specular(
                          thickness: 3.2,
                          sharpness: 0.66,
                          intensity: 1.30,
                          color: Color(0xCCFFFFFF),
                        ),
                        glow: const LiquidGlassLight.glow(
                          thickness: 7.0,
                          intensity: 0.45,
                          color: Color(0x45FFFFFF),
                        ),
                      ),
                      child: SizedBox(
                        width: w,
                        height: cardHeight,
                        child: Stack(
                          children: [
                            // Tetesan 1: Pod Utama Skor & Ring Kesehatan
                            Positioned(
                              left: 14,
                              top: 14,
                              width: w - 28,
                              height: 168,
                              child: LiquidGlassLens(
                                style: const LiquidGlassStyle(
                                  shape: LiquidGlassShape.continuousRoundedRectangle(
                                    cornerRadius: 30,
                                    clipQuality: LiquidGlassClipQuality.exact,
                                  ),
                                ),
                                touch: const LiquidGlassTouch.flexing(
                                  LiquidGlassFlex(
                                    stretch: 8,
                                    squeeze: 0.22,
                                    lean: 0.10,
                                    holdScale: 0.018,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  CupertinoIcons
                                                      .chart_bar_alt_fill,
                                                  color: Color(0xFF007AFF),
                                                  size: 13.5,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    "SKOR ARUS KAS",
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: textColor.withValues(
                                                          alpha: 0.65),
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: 0.7,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: gradeColor.withValues(
                                                    alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: gradeColor.withValues(
                                                      alpha: 0.25),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Text(
                                                displayGrade,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: gradeColor,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Spacer(),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.baseline,
                                                  textBaseline:
                                                      TextBaseline.alphabetic,
                                                  children: [
                                                    Text(
                                                      health.hasEnoughData ||
                                                              _isScanning
                                                          ? "$displayScore"
                                                          : "--",
                                                      style: TextStyle(
                                                        color: textColor,
                                                        fontSize: 42,
                                                        fontWeight: FontWeight.w800,
                                                        height: 1.0,
                                                        letterSpacing: -1.8,
                                                        fontFeatures: const [
                                                          FontFeature.tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      health.hasEnoughData ||
                                                              _isScanning
                                                          ? "/ 100"
                                                          : "Kosong",
                                                      style: TextStyle(
                                                        color: secondaryTextColor,
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  health.summary,
                                                  style: TextStyle(
                                                    color: textColor.withValues(
                                                      alpha: 0.72,
                                                    ),
                                                    fontSize: 11.5,
                                                    height: 1.32,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                  maxLines: 3,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          SizedBox(
                                            width: 72,
                                            height: 72,
                                            child: CustomPaint(
                                              painter: _HealthRingPainter(
                                                progress: ringProgress,
                                                color: gradeColor,
                                                trackColor: const Color(0xFF0F172A)
                                                    .withValues(alpha: 0.10),
                                                isScanning: _isScanning,
                                                scanPhase: t,
                                              ),
                                              child: Center(
                                                child: Icon(
                                                  health.hasEnoughData
                                                      ? CupertinoIcons
                                                          .waveform_path_ecg
                                                      : CupertinoIcons.tray,
                                                  color: gradeColor,
                                                  size: 22,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Tetesan 2: Pill Saving (diam terpisah di bawah, berenang naik menyatu saat scan)
                            Positioned(
                              left: 14,
                              bottom: 14 + (bounce * 18),
                              width: pillWidth,
                              height: 56,
                              child: LiquidGlassLens(
                                style: const LiquidGlassStyle(
                                  shape: LiquidGlassShape.continuousRoundedRectangle(
                                    cornerRadius: 28,
                                    clipQuality: LiquidGlassClipQuality.exact,
                                  ),
                                ),
                                touch: const LiquidGlassTouch.flexing(
                                  LiquidGlassFlex(
                                    stretch: 8,
                                    squeeze: 0.25,
                                    lean: 0.14,
                                    holdScale: 0.025,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: savingPillTint.withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          health.savingsRate < 0
                                              ? CupertinoIcons.arrow_down_right
                                              : CupertinoIcons.arrow_up_right,
                                          color: savingPillTint,
                                          size: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              health.hasEnoughData
                                                  ? "Saving ${health.savingsRate.toStringAsFixed(0)}%"
                                                  : "Belum Ada Mutasi",
                                              style: TextStyle(
                                                color: textColor,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.2,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              health.hasEnoughData
                                                  ? "Kebutuhan ${health.needsPercentage.toStringAsFixed(0)}% • Keinginan ${health.wantsPercentage.toStringAsFixed(0)}%"
                                                  : "Catat transaksi untuk analisa",
                                              style: TextStyle(
                                                color: textColor.withValues(
                                                  alpha: 0.62,
                                                ),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Apple Storage Style Bar + 3 Symmetrical Legend Pods (Zero Clipping)
  Widget _buildAllocationCardBody({
    required FinancialHealthScore health,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    const needsColor = Color(0xFF007AFF);
    final wantsColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF94A3B8);
    final systemRed = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final savingColor =
        health.savingsRate < 0 ? systemRed : const Color(0xFF5AC8FA);

    final segments = <(double pct, Color color)>[
      if (health.needsPercentage > 0.5) (health.needsPercentage, needsColor),
      if (health.wantsPercentage > 0.5) (health.wantsPercentage, wantsColor),
      if (health.savingsRate > 0.5) (health.savingsRate, savingColor),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sleek Apple iPhone Storage Segmented Capsule Bar (10px height)
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            height: 10,
            width: double.infinity,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFF0F172A).withValues(alpha: 0.06),
            child: segments.isEmpty
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      for (int i = 0; i < segments.length; i++) ...[
                        Expanded(
                          flex: segments[i].$1.round().clamp(2, 100),
                          child: Container(color: segments[i].$2),
                        ),
                        if (i < segments.length - 1)
                          Container(
                            width: 2.5,
                            color: isDark ? SakuTheme.darkCard : Colors.white,
                          ),
                      ],
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 15),

        // 3 Pods Legend (Left-aligned per column so text never collides with corners)
        Row(
          children: [
            _buildLegendItem(
              label: "Kebutuhan",
              percentage: "${health.needsPercentage.toStringAsFixed(0)}%",
              target: "Maks 50%",
              color: needsColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            _buildLegendItem(
              label: "Keinginan",
              percentage: "${health.wantsPercentage.toStringAsFixed(0)}%",
              target: "Maks 30%",
              color: wantsColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            _buildLegendItem(
              label: "Tabungan",
              percentage: health.savingsRate < 0
                  ? "Defisit"
                  : "${health.savingsRate.toStringAsFixed(0)}%",
              target: "Min 20%",
              color: savingColor,
              textColor: health.savingsRate < 0 ? systemRed : textColor,
              secondaryTextColor: secondaryTextColor,
            ),
          ],
        ),
      ],
    );
  }

  /// Baris Wawasan Finansial bersih (Apple Wallet neutral frosted squircle)
  Widget _buildInsightTile({
    required String rawInsight,
    required Color textColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    IconData icon = CupertinoIcons.info_circle_fill;
    Color iconColor = const Color(0xFF007AFF);
    String title = "Catatan Finansial";
    String body = rawInsight
        .replaceAll("⚠️ ", "")
        .replaceAll("🌟 ", "")
        .replaceAll("💡 ", "")
        .replaceAll("☕ ", "")
        .replaceAll("🎯 ", "")
        .replaceAll("🔒 ", "")
        .trim();

    if (rawInsight.contains("Defisit") || rawInsight.contains("⚠️")) {
      icon = CupertinoIcons.exclamationmark_triangle_fill;
      iconColor = const Color(0xFFFF3B30);
      title = "Peringatan Arus Kas";
    } else if (rawInsight.contains("Mantap") ||
        rawInsight.contains("🌟") ||
        rawInsight.contains(">25%")) {
      icon = CupertinoIcons.chart_bar_alt_fill;
      title = "Rasio Tabungan Prima";
    } else if (rawInsight.contains("Anggaran")) {
      icon = CupertinoIcons.slider_horizontal_3;
      title = "Pantauan Anggaran";
    } else if (rawInsight.contains("mendominasi") || rawInsight.contains("Kategori")) {
      icon = CupertinoIcons.chart_pie_fill;
      title = "Dominasi Pengeluaran";
    } else if (rawInsight.contains("ambang 30%") || rawInsight.contains("🎯")) {
      icon = CupertinoIcons.checkmark_shield_fill;
      title = "Gaya Hidup Terkendali";
    } else if (rawInsight.contains("Keinginan") ||
        rawInsight.contains("Lifestyle") ||
        rawInsight.contains("☕")) {
      icon = CupertinoIcons.bag_fill;
      title = "Porsi Gaya Hidup";
    } else if (rawInsight.contains("kosong")) {
      icon = CupertinoIcons.tray_fill;
      title = "Menunggu Transaksi";
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.065)
                  : const Color(0xFF0F172A).withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.04),
                width: 0.8,
              ),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3.5),
                Text(
                  body,
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 12.5,
                    height: 1.38,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem({
    required String label,
    required String percentage,
    required String target,
    required Color color,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  percentage,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1.5),
          Text(
            target,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// CustomPainter Ring Gauge gaya Apple Health / Activity
class _HealthRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool isScanning;
  final double scanPhase;

  const _HealthRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.isScanning,
    required this.scanPhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const double strokeWidth = 10.5;
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final startAngle = isScanning
        ? (-math.pi / 2 + scanPhase * 2 * math.pi)
        : -math.pi / 2;
    final sweepAngle = (2 * math.pi * progress).clamp(0.01, 2 * math.pi);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: isScanning
            ? const [
                Color(0xFF93C5FD),
                Color(0xFF007AFF),
                Color(0xFF2563EB),
                Color(0xFF93C5FD),
              ]
            : [
                color.withValues(alpha: 0.72),
                color,
                color,
              ],
        transform: GradientRotation(startAngle),
      ).createShader(rect);

    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _HealthRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.isScanning != isScanning ||
        oldDelegate.scanPhase != scanPhase;
  }
}

/// Backdrop Aurora Kromatik di belakang LiquidGlassBlender agar efek refraksi air terasa nyata
class _HeroAuroraBackdropPainter extends CustomPainter {
  final double scanPhase;
  final bool isScanning;

  const _HeroAuroraBackdropPainter({
    required this.scanPhase,
    required this.isScanning,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Base titanium silver frost (tenang, menyatu dengan estetika kaca Apple)
    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFEAF1FC),
          Color(0xFFF3F6FC),
          Color(0xFFE4ECF8),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final angle = scanPhase * 2 * math.pi;

    // 1. Soft Cobalt Blue glow
    final c1 = Offset(
      w * 0.24 + (isScanning ? math.cos(angle) * 28 : 0),
      h * 0.30 + (isScanning ? math.sin(angle) * 14 : 0),
    );
    canvas.drawCircle(
      c1,
      w * 0.42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF007AFF).withValues(alpha: 0.24),
            const Color(0xFF007AFF).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: c1, radius: w * 0.42)),
    );

    // 2. Soft Sky Ice Sheen (leher transisi antar dua tetesan kaca)
    final c2 = Offset(
      w * 0.68 - (isScanning ? math.sin(angle) * 24 : 0),
      h * 0.68 + (isScanning ? math.cos(angle) * 14 : 0),
    );
    canvas.drawCircle(
      c2,
      w * 0.44,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF60A5FA).withValues(alpha: 0.24),
            const Color(0xFF93C5FD).withValues(alpha: 0.08),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c2, radius: w * 0.44)),
    );

    // 3. Subtle Slate Depth di sudut bawah
    final c3 = Offset(w * 0.22, h * 0.86);
    canvas.drawCircle(
      c3,
      w * 0.34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF94A3B8).withValues(alpha: 0.16),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: c3, radius: w * 0.34)),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroAuroraBackdropPainter oldDelegate) {
    return oldDelegate.scanPhase != scanPhase ||
        oldDelegate.isScanning != isScanning;
  }
}
