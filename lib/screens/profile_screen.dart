import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import '../models/transaction.dart';
import '../models/wallet_account.dart';
import '../services/native_notification_service.dart';
import '../services/auth_service.dart';
import '../services/wallet_storage.dart';
import '../services/biometric_service.dart';
import '../services/balance_visibility.dart';
import '../services/preferences_service.dart';
import '../services/export_service.dart';
import '../services/file_share.dart';
import '../theme/saku_theme.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/edit_wallet_balance_sheet.dart';
import '../widgets/add_wallet_sheet.dart';
import '../widgets/bank_logo_badge.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback? onOpenAutoNotif;
  final List<TransactionModel> transactions;
  final String? userId;
  final String? userName;
  final String? userEmail;
  final List<WalletAccount>? wallets;
  final VoidCallback? onWalletsChanged;

  const ProfileScreen({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    this.onOpenAutoNotif,
    this.transactions = const [],
    this.userId,
    this.userName,
    this.userEmail,
    this.wallets,
    this.onWalletsChanged,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with WidgetsBindingObserver {
  List<WalletAccount> _internalWallets = WalletAccount.defaultWallets;
  List<WalletAccount> get _wallets => widget.wallets ?? _internalWallets;

  bool _isBiometricEnabled = false;
  bool _isNotifPermissionGranted = false;

  String get _displayName {
    final name = widget.userName?.trim() ?? '';
    return name.isNotEmpty ? name : 'Pengguna Saku';
  }

  String get _displayEmail {
    final email = widget.userEmail?.trim() ?? '';
    return email.isNotEmpty ? email : 'akun@sakuaman.local';
  }

  String get _initials {
    final parts = _displayName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'SA';
    if (parts.length == 1) {
      final word = parts.first;
      return word.length >= 2 ? word.substring(0, 2).toUpperCase() : word.toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWallets();
    _loadSecurityStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadSecurityStatus();
    }
  }

  Future<void> _loadSecurityStatus() async {
    final bio = await PreferencesService.isBiometricEnabled();
    bool notifGranted = false;
    try {
      notifGranted = await NotificationListenerService.isPermissionGranted();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isBiometricEnabled = bio;
        _isNotifPermissionGranted = notifGranted;
      });
    }
  }

  Future<void> _loadWallets() async {
    final loaded = await WalletStorage.load(widget.userId);
    if (mounted) {
      setState(() => _internalWallets = loaded);
    }
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _loadWallets();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double topIslandPadding = statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // ── KONTEN SCROLLABLE DI BAWAH KACA (FLOWS UNDERNEATH PINNED TOP BAR) ──
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Spacer top clearance
              SliverToBoxAdapter(
                child: SizedBox(height: topIslandPadding + 10),
              ),

              // ── 1. APPLE LARGE TITLE HEADER ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Pengaturan",
                        style: TextStyle(
                          color: textColor,
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Preferensi Akun, Dompet & Sistem",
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

              // ── 2. APPLE ID HERO POD (DENI WAHYUDI) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: BouncyTouchWrapper(
                    scaleFactor: 0.98,
                    onTap: () => _showProfileAccountSheet(context),
                    child: Container(
                      decoration: SakuTheme.groupedCardDecoration(
                        isDark: isDark,
                        darkOpacity: 0.90,
                        lightOpacity: 0.90,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              // Avatar Initials "DW" with Specular Ring
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFF007AFF), Color(0xFF2563EB)],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: isDark ? 0.25 : 0.60),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    _initials,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _displayName,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 18.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.4,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      "$_displayEmail • Saku ID",
                                      style: TextStyle(
                                        color: secondaryTextColor,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7.5, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF007AFF)
                                            .withValues(alpha: isDark ? 0.16 : 0.10),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFF007AFF)
                                              .withValues(alpha: isDark ? 0.30 : 0.20),
                                          width: 0.7,
                                        ),
                                      ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              CupertinoIcons
                                                  .checkmark_shield_fill,
                                              color: Color(0xFF007AFF),
                                              size: 10.5,
                                            ),
                                            SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                "SakuAman Vault Aktif",
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: Color(0xFF007AFF),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                CupertinoIcons.chevron_forward,
                                color: secondaryTextColor.withValues(alpha: 0.40),
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              // ── 3. SECTION: REKENING & E-WALLET ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    "REKENING & E-WALLET",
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
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: _buildGroupedCardDecoration(isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      children: [
                        for (int i = 0; i < _wallets.length; i++) ...[
                          if (i > 0) _buildDivider(isDark),
                          () {
                            final wallet = _wallets[i];
                            final realBalance =
                                wallet.calculateBalance(widget.transactions);
                            final formattedBalance = NumberFormat.currency(
                              locale: 'id_ID',
                              symbol: 'Rp ',
                              decimalDigits: 0,
                            ).format(realBalance);

                            return _buildAppleSettingRow(
                              customLeading: BankLogoBadge(
                                bankKey: wallet.sourceKey,
                                name: wallet.name,
                                color: wallet.color,
                                size: 32,
                                borderRadius: 9,
                              ),
                              icon: wallet.icon,
                              iconColor: wallet.color,
                              title: wallet.name,
                              trailingText: formattedBalance,
                              onTap: () => _showWalletDetailSheet(
                                context: context,
                                wallet: wallet,
                                currentBalance: realBalance,
                              ),
                              textColor: textColor,
                              secondaryTextColor: secondaryTextColor,
                              isDark: isDark,
                            );
                          }(),
                        ],
                        _buildDivider(isDark),
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.plus_circle_fill,
                          iconColor: const Color(0xFF007AFF),
                          title: "Tambah Rekening / Dompet",
                          trailingText: "18+ Bank",
                          onTap: () {
                            HapticFeedback.selectionClick();
                            AddWalletSheet.show(
                              context,
                              userId: widget.userId,
                              isDark: isDark,
                              onWalletAdded: () async {
                                widget.onWalletsChanged?.call();
                                await _loadWallets();
                              },
                            );
                          },
                          textColor: const Color(0xFF007AFF),
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              // ── 4. SECTION: KEAMANAN & SISTEM ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    "KEAMANAN & SISTEM",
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
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: _buildGroupedCardDecoration(isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      children: [
                        if (widget.onOpenAutoNotif != null) ...[
                          _buildAppleSettingRow(
                            icon: CupertinoIcons.bell_fill,
                            iconColor: const Color(0xFF007AFF),
                            title: "Auto-Detect Notifikasi",
                            trailingText:
                                _isNotifPermissionGranted ? "Aktif" : "Perlu Izin",
                            trailingTextColor: _isNotifPermissionGranted
                                ? const Color(0xFF007AFF)
                                : secondaryTextColor,
                            onTap: widget.onOpenAutoNotif,
                            textColor: textColor,
                            secondaryTextColor: secondaryTextColor,
                            isDark: isDark,
                          ),
                          _buildDivider(isDark),
                        ],
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.lock_shield_fill,
                          iconColor: const Color(0xFF007AFF),
                          title: "Kunci Biometrik / PIN",
                          trailingText:
                              _isBiometricEnabled ? "Aktif" : "Nonaktif",
                          trailingTextColor: _isBiometricEnabled
                              ? const Color(0xFF007AFF)
                              : secondaryTextColor,
                          onTap: () => _showBiometricSecuritySheet(context),
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                        _buildDivider(isDark),
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.cloud_download_fill,
                          iconColor: const Color(0xFF007AFF),
                          title: "Ekspor & Cadangkan Data",
                          trailingText: "CSV / .saku",
                          onTap: () => _showExportDataSheet(context),
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                        _buildDivider(isDark),
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.arrow_right_square_fill,
                          iconColor: const Color(0xFFFF3B30),
                          title: "Keluar Akun",
                          trailingText: "",
                          onTap: () => _showLogoutDialog(context),
                          textColor: const Color(0xFFFF3B30),
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 22)),

              // ── 5. SECTION: IZIN & NOTIFIKASI SISTEM ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    "OPTIMASI SISTEM & BACKGROUND",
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
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: _buildGroupedCardDecoration(isDark),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      children: [
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.bell_circle_fill,
                          iconColor: const Color(0xFF007AFF),
                          title: "Akses Notifikasi Transaksi",
                          trailingText:
                              _isNotifPermissionGranted ? "Aktif" : "Perlu Izin",
                          trailingTextColor: _isNotifPermissionGranted
                              ? const Color(0xFF007AFF)
                              : secondaryTextColor,
                          onTap: () => _showNotificationPermissionSheet(context),
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                        _buildDivider(isDark),
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.battery_charging,
                          iconColor: const Color(0xFF007AFF),
                          title: "Bypass Penghemat Daya",
                          trailingText: "Atur",
                          onTap: () => _showBatteryOptimizationSheet(context),
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                        _buildDivider(isDark),
                        _buildAppleSettingRow(
                          icon: CupertinoIcons.device_phone_portrait,
                          iconColor: const Color(0xFF007AFF),
                          title: "Izin Mulai Otomatis per Merk",
                          trailingText: "Panduan",
                          onTap: () => _showAutoStartBrandGuideSheet(context),
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),

              // App Footer Info
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                          "Saku v2.0 • Liquid Glass Edition",
                          style: TextStyle(
                            color: secondaryTextColor.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "Terenkripsi Lokal • 100% On-Device",
                          style: TextStyle(
                            color: secondaryTextColor.withValues(alpha: 0.6),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom Clearance Spacer for Floating Dock
              SliverToBoxAdapter(
                child: SizedBox(height: 112 + MediaQuery.paddingOf(context).bottom),
              ),
          ],
        ),

        // ── DYNAMIC NOTCH / TOP STATUS VIGNETTE (HANYA AREA STATUS BAR AGAR JUDUL TIDAK BLUR) ──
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
              color: isDark
                  ? const Color(0xFF03050D).withValues(alpha: 0.72)
                  : const Color(0xFFF6F8FC).withValues(alpha: 0.68),
            ),
          ),
        ),
      ],
    ),
  );
}

  // ── MODAL SHEET: PROFIL & AKUN (APPLE ID STYLE) ──
  void _showProfileAccountSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF141416).withValues(alpha: 0.94)
                  : Colors.white.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.white,
                  width: 1.2,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: secondaryTextColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF007AFF), Color(0xFF2563EB)],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.30 : 0.70),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      _initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _displayName,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "$_displayEmail • Saku ID",
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildInfoRow(
                        icon: CupertinoIcons.shield_fill,
                        iconColor: const Color(0xFF007AFF),
                        label: "Status Vault",
                        value: "Terenkripsi AES-256",
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                      Divider(
                        height: 16,
                        thickness: 0.5,
                        color: isDark ? Colors.white10 : Colors.black12,
                      ),
                      _buildInfoRow(
                        icon: CupertinoIcons.device_phone_portrait,
                        iconColor: const Color(0xFF007AFF),
                        label: "Penyimpanan",
                        value: "100% On-Device",
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                      Divider(
                        height: 16,
                        thickness: 0.5,
                        color: isDark ? Colors.white10 : Colors.black12,
                      ),
                      _buildInfoRow(
                        icon: CupertinoIcons.star_fill,
                        iconColor: const Color(0xFF007AFF),
                        label: "Tingkat Akun",
                        value: "Founder Edition",
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                BouncyTouchWrapper(
                  scaleFactor: 0.96,
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFF007AFF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Center(
                      child: Text(
                        "Selesai",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text("Keluar Akun"),
        content: const Text("Apakah Anda yakin ingin keluar?"),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text("Batal"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              final nav = Navigator.of(context);
              await AuthService.instance.logout();
              if (!mounted) return;
              nav.pushAndRemoveUntil(
                CupertinoPageRoute(builder: (_) => AuthScreen(isDark: widget.isDark, onThemeChanged: () {})),
                (route) => false,
              );
            },
            child: const Text("Keluar"),
          ),
        ],
      ),
    );
  }

  // ── MODAL SHEET: DETAIL REKENING & E-WALLET ──
  void _showWalletDetailSheet({
    required BuildContext context,
    required WalletAccount wallet,
    required double currentBalance,
  }) {
    HapticFeedback.selectionClick();
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final formattedBalance = currencyFormatter.format(currentBalance);
    final formattedInitial = currencyFormatter.format(wallet.initialBalance);

    final walletTransactions = wallet.getTransactions(widget.transactions);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.65 : 0.35),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => RepaintBoundary(
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : const Color(0xFFE5E5EA),
                  width: 1.0,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.10),
                  blurRadius: 30,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: secondaryTextColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // ── WALLET HERO CARD ──
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            wallet.color,
                            wallet.color.withValues(alpha: 0.75),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: wallet.color.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              BankLogoBadge(
                                bankKey: wallet.sourceKey,
                                name: wallet.name,
                                color: wallet.color,
                                size: 36,
                                borderRadius: 10,
                                showShadow: true,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  wallet.role.split("•").first.trim(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            formattedBalance,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Saldo Awal: $formattedInitial",
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                wallet.name,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.95),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                wallet.accountNo,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 13,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── ACTION BUTTONS ──
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.05),
                        ),
                      ),
                      child: Column(
                        children: [
                          _buildModalActionRow(
                            icon: CupertinoIcons.pencil_ellipsis_rectangle,
                            iconColor: const Color(0xFF007AFF),
                            title: "Atur Saldo Awal",
                            subtitle:
                                "Sesuaikan saldo pembuka akun ini (saat ini: $formattedInitial)",
                            textColor: textColor,
                            onTap: () {
                              Navigator.pop(ctx);
                              _showEditInitialBalanceDialog(context, wallet);
                            },
                          ),
                          Divider(
                            height: 1,
                            thickness: 0.5,
                            color: isDark ? Colors.white10 : Colors.black12,
                            indent: 48,
                          ),
                          _buildModalActionRow(
                            icon: CupertinoIcons.doc_on_clipboard,
                            iconColor: wallet.color,
                            title: "Salin Nomor Rekening",
                            textColor: textColor,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Clipboard.setData(
                                  ClipboardData(text: wallet.accountNo));
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      "Nomor rekening ${wallet.name} disalin!"),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                          if (_wallets.length > 1) ...[
                            Divider(
                              height: 1,
                              thickness: 0.5,
                              color: isDark ? Colors.white10 : Colors.black12,
                              indent: 48,
                            ),
                            _buildModalActionRow(
                              icon: CupertinoIcons.trash,
                              iconColor: const Color(0xFFFF3B30),
                              title: "Hapus Rekening",
                              subtitle: "Keluarkan akun ini dari daftar dompet Saku",
                              textColor: const Color(0xFFFF3B30),
                              onTap: () {
                                Navigator.pop(ctx);
                                _confirmDeleteWallet(context, wallet);
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── SECTION MUTASI TRANSAKSI TERKAIT ──
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        "MUTASI TERBARU (${walletTransactions.length})",
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.05),
                        ),
                      ),
                      child: walletTransactions.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(20),
                              child: Center(
                                child: Text(
                                  "Belum ada transaksi mutasi untuk ${wallet.name}",
                                  style: TextStyle(
                                    color: secondaryTextColor,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            )
                          : Column(
                              children: [
                                for (int i = 0;
                                    i <
                                        (walletTransactions.length > 5
                                            ? 5
                                            : walletTransactions.length);
                                    i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      thickness: 0.5,
                                      color: isDark
                                          ? Colors.white10
                                          : Colors.black12,
                                      indent: 52,
                                    ),
                                  () {
                                    final tx = walletTransactions[i];
                                    final isIncome =
                                        tx.type == TransactionType.income;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 12),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: (isIncome
                                                      ? const Color(0xFF34C759)
                                                      : const Color(0xFFFF3B30))
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              isIncome
                                                  ? CupertinoIcons
                                                      .arrow_down_left
                                                  : CupertinoIcons
                                                      .arrow_up_right,
                                              size: 18,
                                              color: isIncome
                                                  ? const Color(0xFF34C759)
                                                  : const Color(0xFFFF3B30),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  tx.title,
                                                  style: TextStyle(
                                                    color: textColor,
                                                    fontSize: 14,
                                                    fontWeight:
                                                        FontWeight.w600,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  tx.formattedDate,
                                                  style: TextStyle(
                                                    color: secondaryTextColor,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            tx.formattedAmount,
                                            style: TextStyle(
                                              color: isIncome
                                                  ? const Color(0xFF34C759)
                                                  : textColor,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }(),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 20),

                    // ── CLOSE BUTTON ──
                    BouncyTouchWrapper(
                      scaleFactor: 0.96,
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : const Color(0xFFE5E5EA),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Center(
                          child: Text(
                            "Tutup",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }

  void _showEditInitialBalanceDialog(
      BuildContext context, WalletAccount wallet) {
    EditWalletBalanceSheet.show(
      context,
      wallet: wallet,
      userId: widget.userId,
      isDark: widget.isDark,
      onSaved: () async {
        widget.onWalletsChanged?.call();
        if (mounted) {
          await _loadWallets();
        }
      },
    );
  }

  void _confirmDeleteWallet(BuildContext context, WalletAccount wallet) {
    HapticFeedback.selectionClick();
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text("Hapus ${wallet.name}?"),
        content: const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            "Rekening ini akan dihapus dari daftar dompet Anda. Data transaksi sebelumnya tetap tersimpan di riwayat.",
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              await WalletStorage.deleteWallet(wallet.id, widget.userId);
              widget.onWalletsChanged?.call();
              if (mounted) {
                await _loadWallets();
              }
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Rekening ${wallet.name} berhasil dihapus"),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text("Hapus"),
          ),
        ],
      ),
    );
  }

  // ── MODAL SHEET: KEAMANAN & BIOMETRIK ──
  void _showBiometricSecuritySheet(BuildContext context) async {
    HapticFeedback.selectionClick();
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    // Load state tersimpan dari SharedPreferences
    bool biometricActive = await PreferencesService.isBiometricEnabled();
    bool hideBalanceActive = await PreferencesService.isBalanceHidden();

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF141416).withValues(alpha: 0.94)
                    : Colors.white.withValues(alpha: 0.95),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.white,
                    width: 1.2,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: secondaryTextColor.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF007AFF).withValues(alpha: 0.14),
                      border: Border.all(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.28),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.lock_shield_fill,
                      color: Color(0xFF007AFF),
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Keamanan & Biometrik",
                    style: TextStyle(
                      color: textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Lindungi akses keuangan dengan Face ID / Sidik Jari",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05),
                      ),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Kunci Biometrik App",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Verifikasi saat membuka Saku",
                                    style: TextStyle(
                                      color: secondaryTextColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              CupertinoSwitch(
                                value: biometricActive,
                                activeTrackColor: const Color(0xFF007AFF),
                                onChanged: (val) {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() => biometricActive = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          thickness: 0.5,
                          color: isDark ? Colors.white10 : Colors.black12,
                          indent: 14,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Samarkan Saldo",
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Sensor angka di layar beranda",
                                    style: TextStyle(
                                      color: secondaryTextColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              CupertinoSwitch(
                                value: hideBalanceActive,
                                activeTrackColor: const Color(0xFF007AFF),
                                onChanged: (val) {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() => hideBalanceActive = val);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  BouncyTouchWrapper(
                    scaleFactor: 0.96,
                    onTap: () async {
                      // Jika biometrik diaktifkan, verifikasi dulu sebelum menyimpan
                      if (biometricActive) {
                        final isAvail =
                            await BiometricService.instance.isAvailable();
                        if (!isAvail) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: const Text(
                                    'Perangkat tidak mendukung biometrik'),
                                backgroundColor: const Color(0xFFFF3B30),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            );
                          }
                          return;
                        }
                        final authenticated =
                            await BiometricService.instance.authenticate(
                          reason: 'Aktifkan kunci biometrik Saku',
                        );
                        if (!authenticated) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: const Text(
                                    'Autentikasi gagal atau dibatalkan'),
                                backgroundColor: const Color(0xFFFF9500),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            );
                          }
                          return;
                        }
                      }
                      // Simpan ke SharedPreferences
                      await PreferencesService.setBiometricEnabled(
                          biometricActive);
                      await PreferencesService.setBalanceHidden(
                          hideBalanceActive);
                      // Sinkronisasi visibilitas saldo & status label di layar Akun
                      BalanceVisibility.setVisible(!hideBalanceActive);
                      if (mounted) {
                        setState(() => _isBiometricEnabled = biometricActive);
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text(
                          "Simpan Pengaturan",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── MODAL SHEET: EKSPOR & CADANGKAN DATA ──
  void _showExportDataSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF141416).withValues(alpha: 0.94)
                  : Colors.white.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.white,
                  width: 1.2,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: secondaryTextColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF007AFF).withValues(alpha: 0.14),
                    border: Border.all(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    CupertinoIcons.cloud_download_fill,
                    color: Color(0xFF007AFF),
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "Ekspor & Cadangan Data",
                  style: TextStyle(
                    color: textColor,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Data kamu tersimpan aman secara offline",
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.05),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildModalActionRow(
                        icon: CupertinoIcons.table_badge_more,
                        iconColor: const Color(0xFF007AFF),
                        title: "Ekspor ke CSV (Spreadsheet)",
                        subtitle: "Kompatibel dengan Microsoft Excel & Google Sheets",
                        textColor: textColor,
                        onTap: () => _handleExportAction(
                          sheetCtx: ctx,
                          requireTransactions: true,
                          fileName:
                              'transaksi_saku_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
                          mimeType: 'text/csv',
                          buildContent: () =>
                              ExportService.buildCsv(widget.transactions),
                        ),
                      ),
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        color: isDark ? Colors.white10 : Colors.black12,
                        indent: 48,
                      ),
                      _buildModalActionRow(
                        icon: CupertinoIcons.doc_text_fill,
                        iconColor: const Color(0xFF007AFF),
                        title: "Ekspor Ringkasan Laporan (.txt)",
                        subtitle: "Ringkasan saldo, pemasukan & pengeluaran siap bagikan",
                        textColor: textColor,
                        onTap: () => _handleExportAction(
                          sheetCtx: ctx,
                          requireTransactions: false,
                          fileName:
                              'ringkasan_saku_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.txt',
                          mimeType: 'text/plain',
                          buildContent: _buildSummaryReportText,
                        ),
                      ),
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        color: isDark ? Colors.white10 : Colors.black12,
                        indent: 48,
                      ),
                      _buildModalActionRow(
                        icon: CupertinoIcons.lock_shield_fill,
                        iconColor: const Color(0xFF007AFF),
                        title: "Cadangkan Brankas Saku (.saku)",
                        subtitle: "File cadangan JSON lokal untuk pemulihan transaksi",
                        textColor: textColor,
                        onTap: () => _handleExportAction(
                          sheetCtx: ctx,
                          requireTransactions: true,
                          fileName:
                              'backup_saku_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.saku',
                          mimeType: 'application/json',
                          buildContent: () =>
                              ExportService.buildBackupJson(widget.transactions),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                BouncyTouchWrapper(
                  scaleFactor: 0.96,
                  onTap: () => Navigator.pop(ctx),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFFE5E5EA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(
                        "Batal",
                        style: TextStyle(
                          color: textColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleExportAction({
    required BuildContext sheetCtx,
    required bool requireTransactions,
    required String fileName,
    required String mimeType,
    required String Function() buildContent,
  }) async {
    HapticFeedback.lightImpact();
    if (requireTransactions && widget.transactions.isEmpty) {
      Navigator.pop(sheetCtx);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Belum ada transaksi untuk diekspor'),
          backgroundColor: const Color(0xFFFF9500),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    Navigator.pop(sheetCtx);
    try {
      final content = buildContent();
      await FileShareService.shareTextFile(
        fileName: fileName,
        content: content,
        mimeType: mimeType,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor data: $e'),
          backgroundColor: const Color(0xFFFF3B30),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  String _buildSummaryReportText() {
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    double totalIncome = 0;
    double totalExpense = 0;
    for (final tx in widget.transactions) {
      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
      } else {
        totalExpense += tx.amount;
      }
    }
    final totalWalletBalance = _wallets.fold<double>(
      0,
      (sum, w) => sum + w.calculateBalance(widget.transactions),
    );

    final buf = StringBuffer()
      ..writeln('=== RINGKASAN KEUANGAN SAKU ===')
      ..writeln('Nama: $_displayName ($_displayEmail)')
      ..writeln('Dibuat: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}')
      ..writeln('')
      ..writeln('Total Saldo Dompet : ${fmt.format(totalWalletBalance)}')
      ..writeln('Total Pemasukan    : ${fmt.format(totalIncome)}')
      ..writeln('Total Pengeluaran  : ${fmt.format(totalExpense)}')
      ..writeln('Selisih Arus Kas   : ${fmt.format(totalIncome - totalExpense)}')
      ..writeln('Jumlah Transaksi   : ${widget.transactions.length}')
      ..writeln('')
      ..writeln('--- RINCIAN REKENING & DOMPET ---');
    for (final w in _wallets) {
      buf.writeln('- ${w.name}: ${fmt.format(w.calculateBalance(widget.transactions))}');
    }
    return buf.toString();
  }

  Widget _buildInfoRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 16),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 13.5,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildModalActionRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return BouncyTouchWrapper(
      scaleFactor: 0.98,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: iconColor, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_forward,
              color: Color(0xFF8E8E93),
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppleSettingRow({
    IconData? icon,
    Color? iconColor,
    Widget? customLeading,
    required String title,
    String? subtitle,
    String? trailingText,
    Color? trailingTextColor,
    VoidCallback? onTap,
    required Color textColor,
    required Color secondaryTextColor,
    required bool isDark,
    bool showChevron = true,
  }) {
    return BouncyTouchWrapper(
      scaleFactor: 0.98,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            // Custom Leading or Apple Jewel Squircle
            if (customLeading != null)
              customLeading
            else
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: (iconColor ?? const Color(0xFF007AFF))
                      .withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: (iconColor ?? const Color(0xFF007AFF))
                        .withValues(alpha: isDark ? 0.28 : 0.16),
                    width: 0.8,
                  ),
                ),
                child: Icon(icon ?? CupertinoIcons.circle,
                    color: iconColor ?? const Color(0xFF007AFF), size: 16.5),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 1.5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText,
                style: TextStyle(
                  color: trailingTextColor ?? secondaryTextColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (showChevron)
              Icon(
                CupertinoIcons.chevron_forward,
                color: secondaryTextColor.withValues(alpha: isDark ? 0.45 : 0.35),
                size: 14,
              ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _buildGroupedCardDecoration(bool isDark) {
    return SakuTheme.groupedCardDecoration(
      isDark: isDark,
      lightOpacity: 0.88,
    );
  }

  Widget _buildDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 58, right: 14),
      child: Divider(
        height: 1,
        thickness: 0.5,
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF3C3C43).withValues(alpha: 0.12),
      ),
    );
  }

  // ── MODAL SHEET PANDUAN & OPTIMASI HP ASLI (SHARED OLED/LIGHT GLASS HELPER) ──

  void _showGuideBottomSheet({
    required BuildContext context,
    required double heightFraction,
    required IconData icon,
    required Color accentColor,
    required String title,
    required String subtitle,
    required Widget Function(BuildContext sheetCtx, Color textColor, Color secondaryTextColor) bodyBuilder,
    Widget Function(BuildContext sheetCtx)? footerBuilder,
  }) {
    HapticFeedback.selectionClick();
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: MediaQuery.of(ctx).size.height * heightFraction,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF141416).withValues(alpha: 0.94)
                  : Colors.white.withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(
                top: BorderSide(
                  color: isDark ? Colors.white.withValues(alpha: 0.14) : Colors.white,
                  width: 1.2,
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: secondaryTextColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: isDark ? 0.18 : 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accentColor.withValues(alpha: isDark ? 0.28 : 0.18),
                          width: 0.8,
                        ),
                      ),
                      child: Icon(icon, color: accentColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: bodyBuilder(ctx, textColor, secondaryTextColor),
                  ),
                ),
                if (footerBuilder != null) ...[
                  const SizedBox(height: 12),
                  footerBuilder(ctx),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showNotificationPermissionSheet(BuildContext context) {
    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.70,
      icon: CupertinoIcons.bell_circle_fill,
      accentColor: const Color(0xFF007AFF),
      title: "1. Izin Akses Notifikasi",
      subtitle: "Membaca SMS Bank & Notifikasi E-Wallet",
      bodyBuilder: (ctx, textColor, secondaryTextColor) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Text(
              "Android memproteksi notifikasi finansial pengguna. SakuAman memproses 100% notifikasi secara on-device (tanpa internet) sehingga data saldo dan rekening Anda aman di HP.",
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "LANGKAH MENGAKTIFKAN:",
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          _buildStepRow("1", "Tekan tombol biru 'Buka Pengaturan Android' di bawah.", textColor, secondaryTextColor),
          _buildStepRow("2", "HP akan membuka menu 'Akses Notifikasi' sistem Android.", textColor, secondaryTextColor),
          _buildStepRow("3", "Cari aplikasi 'Finances' atau 'SakuAman', lalu aktifkan tombol Izinkan (Allow).", textColor, secondaryTextColor),
          const SizedBox(height: 12),
        ],
      ),
      footerBuilder: (ctx) => BouncyTouchWrapper(
        scaleFactor: 0.97,
        onTap: () {
          HapticFeedback.mediumImpact();
          NativeNotificationService().initialize(onTransactionDetected: (_) {});
          Navigator.pop(ctx);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF007AFF),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF007AFF).withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.gear_alt_fill, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Text(
                  "Buka Pengaturan Android Sekarang",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBatteryOptimizationSheet(BuildContext context) {
    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.70,
      icon: CupertinoIcons.battery_charging,
      accentColor: const Color(0xFF007AFF),
      title: "2. Anti-Mati Latar Belakang",
      subtitle: "Bebaskan dari Penghemat Baterai Android",
      bodyBuilder: (ctx, textColor, secondaryTextColor) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF007AFF).withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Text(
              "Android sering membunuh aplikasi yang berjalan di background setelah 15 menit layar mati. Agar transaksi m-banking tetap tercatat saat HP di saku, ubah opsi baterai menjadi 'Tidak Ada Batasan'.",
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "PANDUAN LANGKAH (1 MENIT):",
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          _buildStepRow("1", "Buka Pengaturan HP -> Aplikasi -> Kelola Aplikasi.", textColor, secondaryTextColor),
          _buildStepRow("2", "Cari aplikasi 'Finances' (atau SakuAman).", textColor, secondaryTextColor),
          _buildStepRow("3", "Pilih menu 'Penggunaan Baterai' / 'Penghemat Baterai'.", textColor, secondaryTextColor),
          _buildStepRow("4", "Ubah dari 'Dioptimalkan' ke 'Tidak Ada Batasan' (No Restrictions).", textColor, secondaryTextColor),
          const SizedBox(height: 12),
        ],
      ),
      footerBuilder: (ctx) => BouncyTouchWrapper(
        scaleFactor: 0.97,
        onTap: () {
          HapticFeedback.mediumImpact();
          Clipboard.setData(const ClipboardData(text: "Finances"));
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text("Nama aplikasi 'Finances' disalin ke clipboard!"),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              duration: const Duration(seconds: 2),
            ),
          );
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF007AFF),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF007AFF).withValues(alpha: 0.28),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.doc_on_clipboard_fill, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Text(
                  "Salin Nama Aplikasi untuk Dicari di HP",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAutoStartBrandGuideSheet(BuildContext context) {
    final bool isDark = widget.isDark;
    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.78,
      icon: CupertinoIcons.device_phone_portrait,
      accentColor: const Color(0xFF007AFF),
      title: "3. Izin Mulai Otomatis (Auto-Start)",
      subtitle: "Panduan Khusus Sesuai Merk HP Anda",
      bodyBuilder: (ctx, textColor, secondaryTextColor) => Column(
        children: [
          _buildBrandCard(
            brand: "Xiaomi / POCO / Redmi (MIUI & HyperOS)",
            steps: [
              "Buka Info Aplikasi 'Finances' -> Aktifkan toggle 'Mulai Otomatis' (Autostart).",
              "Di Penghemat Baterai: Pilih 'Tidak Ada Pembatasan'.",
              "Di Layar Multitasking (Recent Apps): Tekan lama kartu Finances -> Klik icon 'Gembok' agar tidak terhapus saat bersihkan RAM.",
            ],
            isDark: isDark,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          const SizedBox(height: 10),
          _buildBrandCard(
            brand: "Samsung Galaxy (One UI)",
            steps: [
              "Buka Pengaturan -> Perawatan Perangkat -> Baterai.",
              "Pilih 'Batas Penggunaan Latar Belakang'.",
              "Masukkan 'Finances' ke daftar 'Aplikasi yang tidak pernah tidur' (Never sleeping apps).",
            ],
            isDark: isDark,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          const SizedBox(height: 10),
          _buildBrandCard(
            brand: "Oppo & Realme (ColorOS / Realme UI)",
            steps: [
              "Buka Manajemen Aplikasi -> Finances -> Penggunaan Baterai.",
              "Aktifkan 'Izinkan Aktivitas Latar Belakang' dan 'Izinkan Mulai Otomatis'.",
            ],
            isDark: isDark,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          const SizedBox(height: 10),
          _buildBrandCard(
            brand: "Vivo & iQOO (Funtouch OS)",
            steps: [
              "Buka Pengaturan -> Baterai -> Konsumsi Daya Latar Belakang Tinggi.",
              "Cari Finances dan berikan izin aktif penuh.",
              "Di Pengelola Izin, aktifkan 'Mulai Otomatis'.",
            ],
            isDark: isDark,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildStepRow(String number, String text, Color textColor, Color secondaryTextColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Color(0xFF007AFF),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandCard({
    required String brand,
    required List<String> steps,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            brand,
            style: const TextStyle(
              color: Color(0xFF007AFF),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < steps.length; i++)
            _buildStepRow("${i + 1}", steps[i], textColor, secondaryTextColor),
        ],
      ),
    );
  }
}
