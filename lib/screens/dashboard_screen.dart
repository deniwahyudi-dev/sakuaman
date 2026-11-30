import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import '../models/transaction.dart';
import '../models/wallet_account.dart';
import '../theme/saku_theme.dart';
import '../widgets/liquid_card.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/transaction_detail_sheet.dart';

class DashboardScreen extends StatelessWidget {
  final List<TransactionModel> transactions;
  final List<WalletAccount> wallets;
  final String? userId;
  final String? userName;
  final VoidCallback? onWalletsChanged;
  final Function(TransactionModel) onAddTransaction;
  final Function(String) onDeleteTransaction;
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback? onOpenAutoNotif;
  final VoidCallback? onNavigateToHistory;

  const DashboardScreen({
    super.key,
    required this.transactions,
    this.wallets = const [],
    this.userId,
    this.userName,
    this.onWalletsChanged,
    required this.onAddTransaction,
    required this.onDeleteTransaction,
    required this.isDark,
    required this.onToggleTheme,
    this.onOpenAutoNotif,
    this.onNavigateToHistory,
  });

  @override
  Widget build(BuildContext context) {
    return _DashboardView(
      transactions: transactions,
      wallets: wallets,
      userName: userName,
      onAddTransaction: onAddTransaction,
      onDeleteTransaction: onDeleteTransaction,
      isDark: isDark,
      onToggleTheme: onToggleTheme,
      onOpenAutoNotif: onOpenAutoNotif,
      onNavigateToHistory: onNavigateToHistory,
    );
  }
}

class _DashboardView extends StatefulWidget {
  final List<TransactionModel> transactions;
  final List<WalletAccount> wallets;
  final String? userName;
  final Function(TransactionModel) onAddTransaction;
  final Function(String) onDeleteTransaction;
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback? onOpenAutoNotif;
  final VoidCallback? onNavigateToHistory;

  const _DashboardView({
    required this.transactions,
    this.wallets = const [],
    this.userName,
    required this.onAddTransaction,
    required this.onDeleteTransaction,
    required this.isDark,
    required this.onToggleTheme,
    this.onOpenAutoNotif,
    this.onNavigateToHistory,
  });

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  bool _isInteractingBalanceCard = false;
  final bool _isLoading = false;
  Timer? _loadingTimer;

  @override
  void dispose() {
    _loadingTimer?.cancel();
    super.dispose();
  }

  double get _totalIncome {
    return widget.transactions
        .where((tx) => tx.type == TransactionType.income)
        .fold(0.0, (sum, item) => sum + item.amount);
  }

  double get _totalExpense {
    return widget.transactions
        .where((tx) => tx.type == TransactionType.expense)
        .fold(0.0, (sum, item) => sum + item.amount);
  }

  double get _totalInitialWalletsBalance {
    return widget.wallets.fold(0.0, (sum, w) => sum + w.initialBalance);
  }

  double get _balance => _totalInitialWalletsBalance + _totalIncome - _totalExpense;

  List<TransactionModel> get _recentTransactions =>
      widget.transactions.take(5).toList();

  String get _greetingText {
    final raw = widget.userName?.trim() ?? '';
    if (raw.isEmpty) return "Halo";
    final firstName = raw.split(RegExp(r'\s+')).first;
    return "Halo, $firstName";
  }

  Widget _buildAutoCatatHeaderPill(Color textColor) {
    final systemGreen = widget.isDark
        ? const Color(0xFF30D158)
        : const Color(0xFF34C759);

    return BouncyTouchWrapper(
      scaleFactor: 0.94,
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onOpenAutoNotif?.call();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.76),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: widget.isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white,
                width: widget.isDark ? 0.8 : 1.1,
              ),
              boxShadow: [
                if (!widget.isDark)
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: systemGreen,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: systemGreen.withValues(alpha: 0.45),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  "Auto-Catat",
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor = widget.isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double topIslandPadding = statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // ── KONTEN SCROLLABLE DENGAN LIQUID SHIMMER SKELETON (ZERO JANK UNTUK HP KENTANG) ──
          Positioned.fill(
            child: AnimatedCrossFade(
              duration: const Duration(milliseconds: 380),
              firstCurve: Curves.easeOut,
              secondCurve: Curves.easeIn,
              crossFadeState: _isLoading
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: _buildDashboardSkeleton(context, topIslandPadding),
              secondChild: SizedBox(
                width: MediaQuery.sizeOf(context).width,
                height: MediaQuery.sizeOf(context).height,
                child: CustomScrollView(
                  physics: _isInteractingBalanceCard
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  slivers: [
                    // Top clearance agar konten mulai tepat di bawah status bar & notif bell
                    SliverToBoxAdapter(
                      child: SizedBox(height: topIslandPadding + 6),
                    ),

                    // ── APPLE LARGE TITLE "Beranda" + COMPACT AUTO-CATAT STATUS PILL ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _greetingText,
                                    style: TextStyle(
                                      color: secondaryTextColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Beranda",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.onOpenAutoNotif != null) ...[
                              const SizedBox(width: 12),
                              _buildAutoCatatHeaderPill(textColor),
                            ],
                          ],
                        ),
                      ),
                    ),

            // Liquid Balance Card
            SliverToBoxAdapter(
              child: LiquidBalanceCard(
                balance: _balance,
                totalIncome: _totalIncome,
                totalExpense: _totalExpense,
                isDark: widget.isDark,
                onScrollLockChanged: (locked) {
                  if (_isInteractingBalanceCard != locked) {
                    setState(() => _isInteractingBalanceCard = locked);
                  }
                },
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // ── TITLE SECTION: AKTIVITAS TERKINI & LIHAT SEMUA ALA APPLE WALLET ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        "Aktivitas Terkini",
                        style: TextStyle(
                          color: textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.onNavigateToHistory != null) ...[
                      const SizedBox(width: 8),
                      BouncyTouchWrapper(
                        scaleFactor: 0.94,
                        onTap: widget.onNavigateToHistory,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Text(
                              "Lihat Semua",
                              style: TextStyle(
                                color: Color(0xFF007AFF),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 2),
                            Icon(
                              CupertinoIcons.chevron_right,
                              color: Color(0xFF007AFF),
                              size: 13,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 10)),

            // ── GROUPED INSET GLASS CONTAINER (SATU KONTEN KACA BERSAMA ALA APPLE WALLET) ──
            SliverToBoxAdapter(
              child: _recentTransactions.isEmpty
                  ? Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                      decoration: SakuTheme.groupedCardDecoration(
                        isDark: widget.isDark,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Column(
                            children: [
                              Icon(
                                CupertinoIcons.tray_fill,
                                size: 40,
                                color: secondaryTextColor.withValues(alpha: 0.35),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                "Belum ada transaksi",
                                style: TextStyle(
                                  color: secondaryTextColor,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      decoration: SakuTheme.groupedCardDecoration(
                        isDark: widget.isDark,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Column(
                            children: [
                              for (int i = 0; i < _recentTransactions.length; i++) ...[
                                _buildTransactionRow(
                                  _recentTransactions[i],
                                  textColor: textColor,
                                ),
                                if (i < _recentTransactions.length - 1)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 69, right: 16),
                                    child: Divider(
                                      height: 1,
                                      thickness: 0.5,
                                      color: widget.isDark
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
            ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 170),
            ),
          ],
        ),
      ),
    ),
  ),

        // ── DYNAMIC NOTCH / TOP STATUS VIGNETTE (HANYA AREA STATUS BAR AGAR SALAM TIDAK BLUR) ──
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

  Widget _buildTransactionRow(
    TransactionModel tx, {
    required Color textColor,
  }) {
    final isIncome = tx.type == TransactionType.income;
    final incomeColor = widget.isDark
        ? const Color(0xFF30D158)
        : const Color(0xFF34C759);

    return Dismissible(
      key: Key(tx.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        widget.onDeleteTransaction(tx.id);
      },
      background: buildSwipeDeleteBackground(),
      child: BouncyTouchWrapper(
        scaleFactor: 0.98,
        onTap: () => TransactionDetailSheet.show(
          context,
          transaction: tx,
          isDark: widget.isDark,
          onDelete: () => widget.onDeleteTransaction(tx.id),
          onViewAllHistory: widget.onNavigateToHistory,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10.5),
          child: Row(
            children: [
              // Category Icon (Apple Wallet Neutral Frosted Squircle + Tinted Glyph)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? Colors.white.withValues(alpha: 0.065)
                      : const Color(0xFF0F172A).withValues(alpha: 0.045),
                  borderRadius: BorderRadius.circular(12.5),
                  border: Border.all(
                    color: widget.isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.04),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  tx.categoryIcon,
                  color: tx.categoryColor,
                  size: 19,
                ),
              ),
              const SizedBox(width: 13),

              // Nama / Merchant murni 1 baris (detail kategori & tanggal di Struk / Riwayat)
              Expanded(
                child: Text(
                  tx.title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),

              const SizedBox(width: 10),

              // Amount (Apple Wallet Tabular Figures)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    tx.formattedAmount,
                    style: TextStyle(
                      color: isIncome ? incomeColor : textColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── SKELETON LOADER TIER 1 FINTECH (WARM-UP UNTUK HP KENTANG & PERFORMA HALUS) ──
  Widget _buildDashboardSkeleton(BuildContext context, double topIslandPadding) {
    final isDark = widget.isDark;

    return _LiquidShimmer(
      isDark: isDark,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: topIslandPadding + 6),

          // 1. Title Placeholder
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ShimmerBone(width: 96, height: 14, isDark: isDark),
                    const SizedBox(height: 6),
                    _ShimmerBone(width: 140, height: 34, isDark: isDark),
                  ],
                ),
                _ShimmerBone(width: 96, height: 30, borderRadius: 100, isDark: isDark),
              ],
            ),
          ),

          // 2. Hero Balance Card Placeholder
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _ShimmerBone(
              width: double.infinity,
              height: 196,
              borderRadius: 26,
              isDark: isDark,
            ),
          ),

          const SizedBox(height: 18),

          // 3. Section Title Placeholder
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _ShimmerBone(width: 130, height: 18, isDark: isDark),
                _ShimmerBone(width: 70, height: 14, isDark: isDark),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 5. Inset Transaction List Skeleton (Single-line Apple Wallet Style)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : Colors.black.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.03),
              ),
            ),
            child: Column(
              children: List.generate(3, (index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      _ShimmerBone(
                        width: 40,
                        height: 40,
                        borderRadius: 12.5,
                        isDark: isDark,
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: _ShimmerBone(width: 140, height: 14, isDark: isDark),
                      ),
                      const SizedBox(width: 12),
                      _ShimmerBone(width: 76, height: 16, isDark: isDark),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 160),
        ],
      ),
    ),
  );
  }
}

/// Shimmer Shader Mask Ringan (Zero CPU Overhead, Cocok untuk HP Low-End)
class _LiquidShimmer extends StatefulWidget {
  final Widget child;
  final bool isDark;

  const _LiquidShimmer({required this.child, required this.isDark});

  @override
  State<_LiquidShimmer> createState() => _LiquidShimmerState();
}

class _LiquidShimmerState extends State<_LiquidShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: const Alignment(-1.5, -0.3),
              end: const Alignment(1.5, 0.3),
              stops: [
                (_shimmerController.value - 0.3).clamp(0.0, 1.0),
                _shimmerController.value,
                (_shimmerController.value + 0.3).clamp(0.0, 1.0),
              ],
              colors: [
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: widget.isDark ? 0.22 : 0.40),
                Colors.white.withValues(alpha: 0.0),
              ],
            ).createShader(bounds);
          },
          child: widget.child,
        );
      },
    );
  }
}

/// Placeholder Bone Komponen
class _ShimmerBone extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final bool isDark;

  const _ShimmerBone({
    required this.width,
    required this.height,
    this.borderRadius = 12,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.04),
          width: 0.8,
        ),
      ),
    );
  }
}



