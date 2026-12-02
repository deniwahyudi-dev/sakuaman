import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import '../models/transaction.dart';
import '../services/ai_advisor.dart';
import '../theme/saku_theme.dart';

class _MonthlyCashflowMetrics {
  final double income;
  final double expense;
  final double needsAmount;
  final double wantsAmount;
  final double savedAmount;
  final double netCashflow;

  const _MonthlyCashflowMetrics({
    required this.income,
    required this.expense,
    required this.needsAmount,
    required this.wantsAmount,
    required this.savedAmount,
    required this.netCashflow,
  });

  factory _MonthlyCashflowMetrics.fromTransactions(
    List<TransactionModel> transactions,
  ) {
    final now = DateTime.now();
    double income = 0;
    double expense = 0;
    double needs = 0;
    double wants = 0;
    double investment = 0;

    for (final tx in transactions) {
      if (tx.date.year != now.year || tx.date.month != now.month) continue;
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
        switch (tx.category.toLowerCase()) {
          case 'makanan':
          case 'makanan & minuman':
          case 'transportasi':
          case 'tagihan':
          case 'kesehatan':
            needs += tx.amount;
            break;
          case 'investasi':
            investment += tx.amount;
            break;
          default:
            wants += tx.amount;
            break;
        }
      }
    }

    final double net = income - expense;
    return _MonthlyCashflowMetrics(
      income: income,
      expense: expense,
      needsAmount: needs,
      wantsAmount: wants,
      savedAmount: net + investment,
      netCashflow: net,
    );
  }
}

/// Screen Analisa Finansial (Apple Intelligence / VisionOS Craft)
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

  static final NumberFormat _rpFormatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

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

    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted && _isScanning) HapticFeedback.selectionClick();

    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted && _isScanning) HapticFeedback.selectionClick();

    await Future.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 90), () {
      if (mounted) HapticFeedback.lightImpact();
    });
    setState(() => _isScanning = false);
    widget.onScanningChanged?.call(false);
  }

  String _formatCompactRp(double value) {
    final abs = value.abs();
    final prefix = value < 0 ? '-' : '';
    if (abs >= 1000000000) {
      return '${prefix}Rp ${(abs / 1000000000).toStringAsFixed(1)} M';
    }
    if (abs >= 1000000) {
      final jt = abs / 1000000;
      final str = jt == jt.roundToDouble()
          ? jt.toStringAsFixed(0)
          : jt.toStringAsFixed(1).replaceAll('.', ',');
      return '${prefix}Rp $str jt';
    }
    if (abs >= 10000 && abs < 1000000) {
      final rb = (abs / 1000).round();
      return '${prefix}Rp $rb rb';
    }
    return '$prefix${_rpFormatter.format(abs)}';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final health = LocalAIAdvisor.analyze(widget.transactions);
    final metrics = _MonthlyCashflowMetrics.fromTransactions(widget.transactions);

    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double topIslandPadding = statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;

    const primaryBlue = Color(0xFF007AFF);
    final systemRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final systemAmber =
        isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
    final Color gradeColor = !health.hasEnoughData
        ? secondaryTextColor
        : health.score >= 70
            ? primaryBlue
            : (health.score >= 50 ? systemAmber : systemRed);

    final filteredInsights = health.insights
        .where(
          (s) =>
              !s.contains('100% lokal') &&
              !s.contains('tanpa koneksi internet') &&
              !s.contains('🔒'),
        )
        .toList();
    final visibleInsights =
        filteredInsights.isNotEmpty ? filteredInsights : health.insights;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(height: topIslandPadding + 10),
                ),

                // ── 1. APPLE LARGE TITLE ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analisa Finansial',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.0,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Bulan Ini • Arus Kas & Alokasi',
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

                // ── 2. HERO LIQUID GLASS BLENDER (SKOR & ARUS KAS BERSIH) ──
                SliverToBoxAdapter(
                  child: _buildLiquidBlenderHeroCard(
                    health: health,
                    metrics: metrics,
                    gradeColor: gradeColor,
                    accentBlue: primaryBlue,
                    systemRed: systemRed,
                    textColor: textColor,
                    secondaryTextColor: secondaryTextColor,
                    isDark: isDark,
                  ),
                ),

                // ── 3. SECTION: ALOKASI KAS (ATURAN 50 / 30 / 20) ──
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 7),
                    child: Text(
                      'ALOKASI KAS (ATURAN 50 / 30 / 20)',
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
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    decoration: SakuTheme.groupedCardDecoration(isDark: isDark),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _buildAllocationCardBody(
                          health: health,
                          metrics: metrics,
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
                      'WAWASAN FINANSIAL',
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
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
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
                                padding:
                                    const EdgeInsets.only(left: 68, right: 16),
                                child: Divider(
                                  height: 1,
                                  thickness: 0.5,
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : const Color(0xFF3C3C43)
                                          .withValues(alpha: 0.12),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

                // Grouped Footer ala iOS Settings (tenang, bebas icon brag)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Text(
                      'Analisa dihitung 100% lokal di perangkat dari mutasi bulan berjalan.',
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 12,
                        height: 1.38,
                      ),
                    ),
                  ),
                ),

                SliverToBoxAdapter(child: SizedBox(height: 108 + bottomInset)),
              ],
            ),
          ),

          // ── STATUS BAR FEATHERED BLUR ──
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

  /// Hero Liquid Glass Water-Drop Cluster: Skor Arus Kas + Ringkasan Surplus Bulan Ini
  Widget _buildLiquidBlenderHeroCard({
    required FinancialHealthScore health,
    required _MonthlyCashflowMetrics metrics,
    required Color gradeColor,
    required Color accentBlue,
    required Color systemRed,
    required Color textColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    const double cardHeight = 258;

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
            _isScanning ? 'MENGKALKULASI...' : health.grade.toUpperCase();

        final bool hasAnyTx = metrics.income > 0 || metrics.expense > 0;
        final bool isDeficit = metrics.netCashflow < 0;
        final Color cashflowTint = !hasAnyTx
            ? secondaryTextColor
            : (isDeficit ? systemRed : accentBlue);

        final String cashflowTitle;
        final String cashflowSubtitle;
        if (!hasAnyTx) {
          cashflowTitle = 'Belum Ada Mutasi';
          cashflowSubtitle = 'Catat pemasukan & pengeluaran bulan ini';
        } else if (metrics.income <= 0) {
          cashflowTitle = 'Keluar ${_formatCompactRp(metrics.expense)}';
          cashflowSubtitle = 'Tambahkan pemasukan untuk skor arus kas';
        } else {
          final prefix = metrics.netCashflow >= 0 ? 'Surplus +' : 'Defisit ';
          cashflowTitle =
              '$prefix${_rpFormatter.format(metrics.netCashflow.abs())}';
          cashflowSubtitle =
              'Masuk ${_formatCompactRp(metrics.income)} • Keluar ${_formatCompactRp(metrics.expense)}';
        }

        return Container(
          height: cardHeight,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: gradeColor.withValues(
                  alpha: (isDark ? 0.16 : 0.11) + bounce * 0.10,
                ),
                blurRadius: 22 + bounce * 10,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.045),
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

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _HeroAuroraBackdropPainter(
                        scanPhase: _isScanning ? t : 0.0,
                        isScanning: _isScanning,
                        isDark: isDark,
                        accentColor: gradeColor,
                      ),
                    ),

                    LiquidGlassBlender(
                      smoothness: 44,
                      style: LiquidGlassStyle(
                        color: isDark
                            ? const Color(0xFF182034).withValues(alpha: 0.68)
                            : Colors.white.withValues(alpha: 0.62),
                        blur: 5.5,
                        saturation: 1.65,
                        refractionIndex: 1.22,
                        refractionWidth: 16.0,
                        magnification: 1.04,
                        dispersion: 0.35,
                        specular: LiquidGlassLight.specular(
                          thickness: 2.8,
                          sharpness: 0.64,
                          intensity: isDark ? 0.75 : 1.25,
                          color: isDark
                              ? const Color(0x36FFFFFF)
                              : const Color(0xCCFFFFFF),
                        ),
                        glow: LiquidGlassLight.glow(
                          thickness: 6.0,
                          intensity: isDark ? 0.20 : 0.40,
                          color: const Color(0x40FFFFFF),
                        ),
                      ),
                      child: SizedBox(
                        width: w,
                        height: cardHeight,
                        child: Stack(
                          children: [
                            // Tetesan 1: Pod Utama Skor & Ring Gauge
                            Positioned(
                              left: 14,
                              top: 14,
                              width: w - 28,
                              height: 158,
                              child: LiquidGlassLens(
                                style: const LiquidGlassStyle(
                                  shape: LiquidGlassShape
                                      .continuousRoundedRectangle(
                                    cornerRadius: 26,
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
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    14,
                                    18,
                                    14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  CupertinoIcons
                                                      .chart_bar_alt_fill,
                                                  color: accentBlue,
                                                  size: 13.5,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    'SKOR ARUS KAS',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: textColor
                                                          .withValues(alpha: 0.65),
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w700,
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
                                                  alpha: isDark ? 0.18 : 0.13,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: gradeColor.withValues(
                                                    alpha: 0.25,
                                                  ),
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
                                      const SizedBox(height: 10),
                                      Expanded(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .baseline,
                                                    textBaseline:
                                                        TextBaseline.alphabetic,
                                                    children: [
                                                      Text(
                                                        health.hasEnoughData ||
                                                                _isScanning
                                                            ? '$displayScore'
                                                            : '--',
                                                        style: TextStyle(
                                                          color: textColor,
                                                          fontSize: 40,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          height: 1.0,
                                                          letterSpacing: -1.8,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures(),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        health.hasEnoughData ||
                                                                _isScanning
                                                            ? '/ 100'
                                                            : 'Kosong',
                                                        style: TextStyle(
                                                          color:
                                                              secondaryTextColor,
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    health.summary,
                                                    style: TextStyle(
                                                      color:
                                                          textColor.withValues(
                                                        alpha: 0.72,
                                                      ),
                                                      fontSize: 11.5,
                                                      height: 1.32,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                    maxLines: 3,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            SizedBox(
                                              width: 68,
                                              height: 68,
                                              child: CustomPaint(
                                                painter: _HealthRingPainter(
                                                  progress: ringProgress,
                                                  color: gradeColor,
                                                  trackColor: (isDark
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF0F172A))
                                                      .withValues(
                                                    alpha: isDark ? 0.12 : 0.08,
                                                  ),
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
                                                    size: 20,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Tetesan 2: Pill Surplus / Arus Bersih Bulan Ini (non-duplikatif dengan Alokasi Kas)
                            Positioned(
                              left: 14,
                              bottom: 14 + (bounce * 18),
                              width: pillWidth,
                              height: 54,
                              child: LiquidGlassLens(
                                style: const LiquidGlassStyle(
                                  shape: LiquidGlassShape
                                      .continuousRoundedRectangle(
                                    cornerRadius: 27,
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
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: cashflowTint.withValues(
                                            alpha: isDark ? 0.20 : 0.13,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          !hasAnyTx
                                              ? CupertinoIcons.minus
                                              : (isDeficit
                                                  ? CupertinoIcons
                                                      .arrow_down_right
                                                  : CupertinoIcons
                                                      .arrow_up_right),
                                          color: cashflowTint,
                                          size: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              cashflowTitle,
                                              style: TextStyle(
                                                color: isDeficit
                                                    ? systemRed
                                                    : textColor,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -0.2,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              cashflowSubtitle,
                                              style: TextStyle(
                                                color: textColor.withValues(
                                                  alpha: 0.62,
                                                ),
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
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

  /// Apple Storage Style Bar + 3 Symmetrical Legend Pods dengan Nominal Rupiah & Target
  Widget _buildAllocationCardBody({
    required FinancialHealthScore health,
    required _MonthlyCashflowMetrics metrics,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    const needsColor = Color(0xFF007AFF);
    final wantsColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF94A3B8);
    final systemRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final savingColor =
        health.savingsRate < 0 ? systemRed : const Color(0xFF34C759);

    final segments = <(double pct, Color color)>[
      if (health.needsPercentage > 0.5) (health.needsPercentage, needsColor),
      if (health.wantsPercentage > 0.5) (health.wantsPercentage, wantsColor),
      if (health.savingsRate > 0.5) (health.savingsRate, savingColor),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            height: 9,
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
                          flex: segments[i].$1.round().clamp(3, 100),
                          child: Container(color: segments[i].$2),
                        ),
                        if (i < segments.length - 1)
                          Container(
                            width: 2,
                            color: isDark ? SakuTheme.darkCard : Colors.white,
                          ),
                      ],
                    ],
                  ),
          ),
        ),

        const SizedBox(height: 15),

        Row(
          children: [
            _buildLegendItem(
              label: 'Kebutuhan',
              percentage: '${health.needsPercentage.toStringAsFixed(0)}%',
              amountLabel: metrics.needsAmount > 0
                  ? _formatCompactRp(metrics.needsAmount)
                  : 'Maks 50%',
              target: metrics.needsAmount > 0 ? 'Maks 50%' : null,
              color: needsColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            _buildLegendItem(
              label: 'Keinginan',
              percentage: '${health.wantsPercentage.toStringAsFixed(0)}%',
              amountLabel: metrics.wantsAmount > 0
                  ? _formatCompactRp(metrics.wantsAmount)
                  : 'Maks 30%',
              target: metrics.wantsAmount > 0 ? 'Maks 30%' : null,
              color: wantsColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            _buildLegendItem(
              label: 'Tabungan',
              percentage: health.savingsRate < 0
                  ? 'Defisit'
                  : '${health.savingsRate.toStringAsFixed(0)}%',
              amountLabel: metrics.savedAmount != 0
                  ? _formatCompactRp(metrics.savedAmount)
                  : 'Min 20%',
              target: metrics.savedAmount != 0 ? 'Min 20%' : null,
              color: savingColor,
              textColor: health.savingsRate < 0 ? systemRed : textColor,
              secondaryTextColor: secondaryTextColor,
            ),
          ],
        ),
      ],
    );
  }

  /// Baris Wawasan Finansial bersih dengan aksen semantik halus
  Widget _buildInsightTile({
    required String rawInsight,
    required Color textColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    IconData icon = CupertinoIcons.info_circle_fill;
    Color iconColor = const Color(0xFF007AFF);
    String title = 'Catatan Finansial';
    String body = rawInsight
        .replaceAll('⚠️ ', '')
        .replaceAll('🌟 ', '')
        .replaceAll('💡 ', '')
        .replaceAll('☕ ', '')
        .replaceAll('🎯 ', '')
        .replaceAll('🔒 ', '')
        .replaceFirst(RegExp(r'^(?:Mantap!\s*)', caseSensitive: false), '')
        .trim();

    if (rawInsight.contains('Defisit') || rawInsight.contains('⚠️')) {
      icon = CupertinoIcons.exclamationmark_triangle_fill;
      iconColor = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
      title = 'Arus Kas Defisit';
    } else if (rawInsight.contains('Mantap') ||
        rawInsight.contains('🌟') ||
        rawInsight.contains('>25%')) {
      icon = CupertinoIcons.chart_bar_alt_fill;
      iconColor = isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
      title = 'Rasio Tabungan Prima';
    } else if (rawInsight.contains('Anggaran')) {
      icon = CupertinoIcons.slider_horizontal_3;
      iconColor = isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
      title = 'Pantauan Anggaran';
    } else if (rawInsight.contains('mendominasi') ||
        rawInsight.contains('Kategori')) {
      icon = CupertinoIcons.chart_pie_fill;
      iconColor = isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
      title = 'Dominasi Pengeluaran';
    } else if (rawInsight.contains('ambang 30%') || rawInsight.contains('🎯')) {
      icon = CupertinoIcons.checkmark_shield_fill;
      iconColor = isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
      title = 'Gaya Hidup Terkendali';
    } else if (rawInsight.contains('Keinginan') ||
        rawInsight.contains('Lifestyle') ||
        rawInsight.contains('☕')) {
      icon = CupertinoIcons.bag_fill;
      iconColor = isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);
      title = 'Porsi Gaya Hidup';
    } else if (rawInsight.contains('kosong')) {
      icon = CupertinoIcons.tray_fill;
      iconColor = secondaryTextColor;
      title = 'Menunggu Transaksi';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: isDark ? 0.16 : 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: iconColor, size: 18),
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
                const SizedBox(height: 3),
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
    required String amountLabel,
    String? target,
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
                    fontSize: 15.5,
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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              target != null ? '$amountLabel • $target' : amountLabel,
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// CustomPainter Ring Gauge gaya Apple Health / Activity (halus tanpa seam di 100%)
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
    const double strokeWidth = 8.5;
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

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
            : (progress >= 0.99
                ? [color, color, color]
                : [
                    color.withValues(alpha: 0.72),
                    color,
                    color,
                  ]),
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
  final bool isDark;
  final Color accentColor;

  const _HeroAuroraBackdropPainter({
    required this.scanPhase,
    required this.isScanning,
    required this.isDark,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [
                Color(0xFF101728),
                Color(0xFF151E34),
                Color(0xFF0E1424),
              ]
            : const [
                Color(0xFFE7EFFC),
                Color(0xFFF3F6FC),
                Color(0xFFE1EBF9),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    final angle = scanPhase * 2 * math.pi;

    final c1 = Offset(
      w * 0.24 + (isScanning ? math.cos(angle) * 28 : 0),
      h * 0.30 + (isScanning ? math.sin(angle) * 14 : 0),
    );
    canvas.drawCircle(
      c1,
      w * 0.44,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accentColor.withValues(alpha: isDark ? 0.28 : 0.22),
            accentColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: c1, radius: w * 0.44)),
    );

    final c2 = Offset(
      w * 0.72 - (isScanning ? math.sin(angle) * 24 : 0),
      h * 0.68 + (isScanning ? math.cos(angle) * 14 : 0),
    );
    canvas.drawCircle(
      c2,
      w * 0.46,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF5AC8FA).withValues(alpha: isDark ? 0.18 : 0.24),
            const Color(0xFF93C5FD).withValues(alpha: 0.07),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c2, radius: w * 0.46)),
    );

    final c3 = Offset(w * 0.22, h * 0.86);
    canvas.drawCircle(
      c3,
      w * 0.34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF64748B).withValues(alpha: isDark ? 0.20 : 0.12),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: c3, radius: w * 0.34)),
    );
  }

  @override
  bool shouldRepaint(covariant _HeroAuroraBackdropPainter oldDelegate) {
    return oldDelegate.scanPhase != scanPhase ||
        oldDelegate.isScanning != isScanning ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accentColor != accentColor;
  }
}
