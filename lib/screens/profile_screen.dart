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
import '../services/system_optimization_service.dart';
import '../theme/saku_theme.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/edit_wallet_balance_sheet.dart';
import '../widgets/add_wallet_sheet.dart';
import '../widgets/bank_logo_badge.dart';
import '../widgets/floating_glass_sheet.dart';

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
  final ValueChanged<String>? onUserNameChanged;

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
    this.onUserNameChanged,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with WidgetsBindingObserver {
  List<WalletAccount> _internalWallets = WalletAccount.defaultWallets;
  List<WalletAccount> get _wallets => widget.wallets ?? _internalWallets;

  bool _isBiometricEnabled = false;
  bool _isScreenPrivacyEnabled = false;
  bool _isNotifPermissionGranted = false;
  bool _isAutoNotifEnabled = true;
  SystemOptimizationStatus _systemStatus = SystemOptimizationStatus.fallback;
  String? _customDisplayName;

  String get _displayName {
    final custom = _customDisplayName?.trim() ?? '';
    if (custom.isNotEmpty) return custom;
    final name = widget.userName?.trim() ?? '';
    return name.isNotEmpty ? name : 'Pengguna Saku';
  }

  String get _displayEmail => 'Profil Lokal';

  String get _initials => _initialsFor(_displayName);

  static String _initialsFor(String sourceName) {
    final parts = sourceName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SA';
    if (parts.length == 1) {
      final word = parts.first;
      return word.length >= 2
          ? word.substring(0, 2).toUpperCase()
          : word.toUpperCase();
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
    final screenPrivacy = await PreferencesService.isScreenPrivacyEnabled();
    final autoNotif = await PreferencesService.isAutoNotifEnabled();
    final savedDisplayName = await PreferencesService.getDisplayName();
    final sysStatus = await SystemOptimizationService.getStatus();
    bool notifGranted = false;
    try {
      notifGranted = await NotificationListenerService.isPermissionGranted();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isBiometricEnabled = bio;
        _isScreenPrivacyEnabled = screenPrivacy;
        _isAutoNotifEnabled = autoNotif;
        if (savedDisplayName != null) {
          _customDisplayName = savedDisplayName;
        }
        _systemStatus = sysStatus;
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
                                      "${_wallets.length} Rekening • Offline-First",
                                      style: TextStyle(
                                        color: secondaryTextColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
                            final hasDuplicateName =
                                _wallets.where((w) => w.name == wallet.name).length > 1;
                            final realBalance = wallet.calculateBalance(
                              widget.transactions,
                              allWallets: _wallets,
                            );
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
                              subtitle: hasDuplicateName ? wallet.maskedAccountNo : null,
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
                            trailingText: !_isNotifPermissionGranted
                                ? "Perlu Izin"
                                : (_isAutoNotifEnabled ? "Aktif" : "Nonaktif"),
                            trailingTextColor:
                                (_isNotifPermissionGranted && _isAutoNotifEnabled)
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
                          trailingText: _isBiometricEnabled
                              ? (_isScreenPrivacyEnabled
                                  ? "Aktif • Privat"
                                  : "Aktif")
                              : (_isScreenPrivacyEnabled ? "Privat" : "Nonaktif"),
                          trailingTextColor:
                              (_isBiometricEnabled || _isScreenPrivacyEnabled)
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
                          trailingText: _isNotifPermissionGranted
                              ? "Diizinkan"
                              : "Perlu Izin",
                          trailingTextColor: _isNotifPermissionGranted
                              ? const Color(0xFF007AFF)
                              : const Color(0xFFFF9500),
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
                          trailingText: !_systemStatus.isAndroidNative
                              ? "Atur"
                              : (_systemStatus.isIgnoringBatteryOptimizations
                                  ? "Aktif"
                                  : "Perlu Atur"),
                          trailingTextColor: !_systemStatus.isAndroidNative
                              ? secondaryTextColor
                              : (_systemStatus.isIgnoringBatteryOptimizations
                                  ? const Color(0xFF007AFF)
                                  : const Color(0xFFFF9500)),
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
                          trailingText: _systemStatus.manufacturer.trim().isNotEmpty
                              ? _systemStatus.manufacturer.trim()
                              : "Panduan",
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
                          "SakuAman v2.0 • Liquid Glass Edition",
                          style: TextStyle(
                            color: secondaryTextColor.withValues(alpha: 0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "100% On-Device • Offline-First",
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

  // ── MODAL SHEET: PROFIL LOKAL (APPLE SETTINGS STYLE) ──
  void _showProfileAccountSheet(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);
    final initialText = _displayName == 'Pengguna Saku' ? '' : _displayName;
    final nameController = TextEditingController(text: initialText);

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Profil',
      maxHeightFraction: 0.86,
      builder: (ctx, closeSheet) => StatefulBuilder(
        builder: (innerCtx, setModalState) {
          final draft = nameController.text.trim();
          final hasChanges = draft != initialText;
          final previewName = draft.isNotEmpty ? draft : 'Pengguna Saku';

          void saveAndClose() {
            if (hasChanges) {
              HapticFeedback.selectionClick();
              final resolved = draft.isNotEmpty ? draft : 'Pengguna Saku';
              if (mounted) {
                setState(() => _customDisplayName = resolved);
                widget.onUserNameChanged?.call(resolved);
              }
              AuthService.instance
                  .updateLocalDisplayName(draft, userId: widget.userId)
                  .then<void>((_) {}, onError: (_) {});
            }
            closeSheet();
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                              color: Colors.white
                                  .withValues(alpha: isDark ? 0.30 : 0.70),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF007AFF)
                                    .withValues(alpha: 0.35),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              _initialsFor(previewName),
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
                          previewName,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Profil Lokal • On-Device',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.065)
                                : const Color(0xFF0F172A)
                                    .withValues(alpha: 0.045),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : Colors.black.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                CupertinoIcons.person_fill,
                                color: SakuTheme.electricBlue,
                                size: 16,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Nama',
                                style: TextStyle(
                                  color: secondaryTextColor,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: CupertinoTextField(
                                  controller: nameController,
                                  onChanged: (_) => setModalState(() {}),
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => saveAndClose(),
                                  maxLength: 32,
                                  placeholder: 'Nama panggilan di Beranda',
                                  placeholderStyle: TextStyle(
                                    color: secondaryTextColor.withValues(
                                        alpha: 0.55),
                                    fontSize: 13.5,
                                  ),
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.right,
                                  decoration: null,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.065)
                                : const Color(0xFF0F172A)
                                    .withValues(alpha: 0.045),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : Colors.black.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Column(
                            children: [
                              _buildInfoRow(
                                icon: CupertinoIcons.creditcard_fill,
                                iconColor: SakuTheme.electricBlue,
                                label: "Dompet Terhubung",
                                value: "${_wallets.length} Rekening",
                                textColor: textColor,
                                secondaryTextColor: secondaryTextColor,
                              ),
                              Divider(
                                height: 16,
                                thickness: 0.5,
                                color: isDark ? Colors.white10 : Colors.black12,
                              ),
                              _buildInfoRow(
                                icon: CupertinoIcons.doc_text_fill,
                                iconColor: SakuTheme.electricBlue,
                                label: "Total Catatan",
                                value: "${widget.transactions.length} Transaksi",
                                textColor: textColor,
                                secondaryTextColor: secondaryTextColor,
                              ),
                              Divider(
                                height: 16,
                                thickness: 0.5,
                                color: isDark ? Colors.white10 : Colors.black12,
                              ),
                              _buildInfoRow(
                                icon: CupertinoIcons.lock_fill,
                                iconColor: SakuTheme.electricBlue,
                                label: "Kunci Aplikasi",
                                value:
                                    _isBiometricEnabled ? "Aktif" : "Nonaktif",
                                textColor: textColor,
                                secondaryTextColor: secondaryTextColor,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        BouncyTouchWrapper(
                          scaleFactor: 0.97,
                          onTap: saveAndClose,
                          child: Container(
                            height: 50,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white
                                  : SakuTheme.lightPillBgActive,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Center(
                              child: Text(
                                hasChanges ? "Simpan" : "Tutup",
                                style: TextStyle(
                                  color: isDark
                                      ? SakuTheme.lightTextPrimary
                                      : Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(nameController.dispose);
  }

  // ── MODAL SHEET: DETAIL REKENING & E-WALLET ──
  void _showWalletDetailSheet({
    required BuildContext context,
    required WalletAccount wallet,
    required double currentBalance,
  }) {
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

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Detail Rekening',
      maxHeightFraction: 0.85,
      builder: (ctx, closeSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                              Expanded(
                                child: Text(
                                  wallet.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  wallet.maskedAccountNo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 13,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w500,
                                  ),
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
                            ? Colors.white.withValues(alpha: 0.065)
                            : const Color(0xFF0F172A).withValues(alpha: 0.045),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.09)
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
                          if (!wallet.isCashWallet) ...[
                            Divider(
                              height: 1,
                              thickness: 0.5,
                              color: isDark ? Colors.white10 : Colors.black12,
                              indent: 48,
                            ),
                            _buildModalActionRow(
                              icon: CupertinoIcons.creditcard,
                              iconColor: const Color(0xFF007AFF),
                              title: "Atur Nomor Rekening",
                              subtitle: wallet.hasRealAccountNumber
                                  ? "Tersimpan ${wallet.maskedAccountNo} • Ketuk untuk ubah"
                                  : "Isi nomor asli / HP e-wallet agar bisa disalin",
                              textColor: textColor,
                              onTap: () {
                                Navigator.pop(ctx);
                                _showEditAccountNoSheet(context, wallet);
                              },
                            ),
                          ],
                          if (wallet.hasRealAccountNumber) ...[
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
                              subtitle:
                                  "Salin nomor lengkap (${wallet.maskedAccountNo})",
                              textColor: textColor,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                Clipboard.setData(ClipboardData(
                                    text: wallet.copyableAccountNumber));
                                closeSheet();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        "Nomor rekening ${wallet.name} disalin!"),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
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
                              subtitle:
                                  "Keluarkan akun ini dari daftar dompet SakuAman",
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
                            ? Colors.white.withValues(alpha: 0.065)
                            : const Color(0xFF0F172A).withValues(alpha: 0.045),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.09)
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
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // ── CLOSE BUTTON (PINNED FOOTER DALAM ZONA JEMPOL) ──
            BouncyTouchWrapper(
              scaleFactor: 0.96,
              onTap: () => closeSheet(),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.07),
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

  void _showEditAccountNoSheet(BuildContext context, WalletAccount wallet) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);
    String digits =
        wallet.hasRealAccountNumber ? wallet.copyableAccountNumber : '';

    String formatGroupedDigits(String raw) {
      if (raw.isEmpty) return '';
      final buf = StringBuffer();
      for (int i = 0; i < raw.length; i++) {
        if (i > 0 && i % 4 == 0) buf.write(' ');
        buf.write(raw[i]);
      }
      return buf.toString();
    }

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Atur Nomor Rekening',
      maxHeightFraction: 0.86,
      builder: (ctx, closeSheet) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          void onKeyTap(String key) {
            HapticFeedback.lightImpact();
            setSheetState(() {
              if (key == 'backspace') {
                if (digits.isNotEmpty) {
                  digits = digits.substring(0, digits.length - 1);
                }
              } else if (key == 'clear') {
                digits = '';
              } else if (digits.length < 18) {
                digits += key;
              }
            });
          }

          Widget buildPadKey(String key) {
            final bool isAction = key == 'clear' || key == 'backspace';
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onKeyTap(key),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: isAction ? 0.05 : 0.10)
                          : Colors.white.withValues(alpha: isAction ? 0.34 : 0.72),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        width: 0.8,
                      ),
                    ),
                    child: Center(
                      child: key == 'backspace'
                          ? Icon(
                              CupertinoIcons.delete_left_fill,
                              size: 19,
                              color: textColor.withValues(alpha: 0.85),
                            )
                          : Text(
                              key == 'clear' ? 'C' : key,
                              style: TextStyle(
                                color: key == 'clear'
                                    ? const Color(0xFFFF3B30)
                                    : textColor,
                                fontSize: key == 'clear' ? 16 : 20,
                                fontWeight: key == 'clear'
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            );
          }

          final bool isReady = digits.length >= 6;
          final String previewHint = digits.isEmpty
              ? "Ketik nomor rekening / HP e-wallet tanpa jeda keyboard"
              : (isReady
                  ? "Di kartu tampil •••• ${digits.substring(digits.length - 4)} • Tombol Salin aktif"
                  : "Minimal 6 digit agar tombol Salin aktif (${digits.length}/6)");

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    BankLogoBadge(
                      bankKey: wallet.sourceKey,
                      name: wallet.name,
                      color: wallet.color,
                      size: 38,
                      borderRadius: 10,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Atur Nomor Rekening",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            wallet.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 58,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.32)
                                : Colors.white.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : Colors.black.withValues(alpha: 0.08),
                              width: 0.9,
                            ),
                          ),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                digits.isEmpty
                                    ? '0812 3456 7890'
                                    : formatGroupedDigits(digits),
                                maxLines: 1,
                                style: TextStyle(
                                  color: digits.isEmpty
                                      ? secondaryTextColor.withValues(alpha: 0.45)
                                      : textColor,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 22,
                          child: Center(
                            child: Text(
                              previewHint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isReady
                                    ? (isDark
                                        ? const Color(0xFF30D158)
                                        : const Color(0xFF248A3D))
                                    : secondaryTextColor,
                                fontSize: 11.5,
                                fontWeight:
                                    isReady ? FontWeight.w600 : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            buildPadKey('1'),
                            buildPadKey('2'),
                            buildPadKey('3'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            buildPadKey('4'),
                            buildPadKey('5'),
                            buildPadKey('6'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            buildPadKey('7'),
                            buildPadKey('8'),
                            buildPadKey('9'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            buildPadKey('clear'),
                            buildPadKey('0'),
                            buildPadKey('backspace'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => closeSheet(),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : Colors.black.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Center(
                            child: Text(
                              "Batal",
                              style: TextStyle(
                                color: textColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () async {
                          HapticFeedback.mediumImpact();
                          await WalletStorage.updateAccountNo(
                            wallet.id,
                            digits,
                            widget.userId,
                          );
                          widget.onWalletsChanged?.call();
                          if (mounted) {
                            await _loadWallets();
                          }
                          if (ctx.mounted) {
                            FloatingGlassSheet.close(ctx, fast: true);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  digits.isEmpty
                                      ? "Nomor rekening ${wallet.name} direset ke placeholder"
                                      : "Nomor rekening ${wallet.name} disimpan!",
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFF007AFF),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Center(
                            child: Text(
                              "Simpan Nomor",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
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
          );
        },
      ),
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
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    // Load state tersimpan dari SharedPreferences
    bool biometricActive = await PreferencesService.isBiometricEnabled();
    bool hideBalanceActive = await PreferencesService.isBalanceHidden();
    bool screenPrivacyActive = await PreferencesService.isScreenPrivacyEnabled();

    if (!context.mounted) return;

    Widget buildToggleRow({
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            CupertinoSwitch(
              value: value,
              activeTrackColor: const Color(0xFF007AFF),
              onChanged: (val) {
                HapticFeedback.selectionClick();
                onChanged(val);
              },
            ),
          ],
        ),
      );
    }

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Keamanan Biometrik',
      maxHeightFraction: 0.86,
      builder: (ctx, closeSheet) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Lindungi akses keuangan dengan Face ID, Sidik Jari, atau PIN",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.065)
                              : const Color(0xFF0F172A).withValues(alpha: 0.045),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.09)
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                        child: Column(
                          children: [
                            buildToggleRow(
                              title: "Kunci Biometrik App",
                              subtitle:
                                  "Kunci otomatis saat app dibuka & kembali dari background",
                              value: biometricActive,
                              onChanged: (val) =>
                                  setSheetState(() => biometricActive = val),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.5,
                              color: isDark ? Colors.white10 : Colors.black12,
                              indent: 14,
                            ),
                            buildToggleRow(
                              title: "Privasi Layar & Recents",
                              subtitle:
                                  "Blokir screenshot & lindungi pratinjau Recent Apps",
                              value: screenPrivacyActive,
                              onChanged: (val) =>
                                  setSheetState(() => screenPrivacyActive = val),
                            ),
                            Divider(
                              height: 1,
                              thickness: 0.5,
                              color: isDark ? Colors.white10 : Colors.black12,
                              indent: 14,
                            ),
                            buildToggleRow(
                              title: "Samarkan Saldo",
                              subtitle: "Sensor angka saldo di layar beranda",
                              value: hideBalanceActive,
                              onChanged: (val) =>
                                  setSheetState(() => hideBalanceActive = val),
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
                              reason: 'Aktifkan kunci biometrik SakuAman',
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
                          // Simpan ke SharedPreferences & terapkan FLAG_SECURE
                          await PreferencesService.setBiometricEnabled(
                              biometricActive);
                          await PreferencesService.setBalanceHidden(
                              hideBalanceActive);
                          await PreferencesService.setScreenPrivacyEnabled(
                              screenPrivacyActive);
                          await SystemOptimizationService.setScreenPrivacy(
                              screenPrivacyActive);
                          // Sinkronisasi visibilitas saldo & status label di layar Akun
                          BalanceVisibility.setVisible(!hideBalanceActive);
                          if (mounted) {
                            setState(() {
                              _isBiometricEnabled = biometricActive;
                              _isScreenPrivacyEnabled = screenPrivacyActive;
                            });
                          }
                          if (ctx.mounted) closeSheet();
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
            ],
          ),
        ),
      ),
    );
  }

  // ── MODAL SHEET: EKSPOR & CADANGKAN DATA ──
  void _showExportDataSheet(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Ekspor Data',
      maxHeightFraction: 0.86,
      builder: (ctx, closeSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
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
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Data kamu tersimpan aman secara offline",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.065)
                            : const Color(0xFF0F172A).withValues(alpha: 0.045),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.09)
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
                            title: "Cadangkan Brankas SakuAman (.saku)",
                            subtitle:
                                "File cadangan transaksi & dompet lokal (.saku)",
                            textColor: textColor,
                            onTap: () => _handleExportAction(
                              sheetCtx: ctx,
                              requireTransactions: _wallets.isEmpty,
                              fileName:
                                  'backup_sakuaman_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.saku',
                              mimeType: 'application/json',
                              buildContent: () => ExportService.buildBackupJson(
                                widget.transactions,
                                wallets: _wallets,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    BouncyTouchWrapper(
                      scaleFactor: 0.96,
                      onTap: () => closeSheet(),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.07),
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
          ],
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
      (sum, w) => sum + w.calculateBalance(widget.transactions, allWallets: _wallets),
    );

    final buf = StringBuffer()
      ..writeln('=== RINGKASAN KEUANGAN SAKUAMAN ===')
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
      buf.writeln(
        '- ${w.name}: ${fmt.format(w.calculateBalance(widget.transactions, allWallets: _wallets))}',
      );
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
          maxLines: 1,
          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: textColor,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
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

  // ── MODAL SHEET PANDUAN & OPTIMASI HP ASLI (SHARED LIQUID GLASS HELPER) ──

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
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Panduan',
      maxHeightFraction: heightFraction,
      builder: (ctx, closeSheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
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
            Flexible(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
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
    );
  }

  void _showNotificationPermissionSheet(BuildContext context) {
    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.72,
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
              "SakuAman memproses notifikasi finansial 100% on-device secara senyap di latar belakang (tanpa notifikasi menempel di lockscreen) sehingga panel tetap bersih dan data saldo aman di HP.",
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
          _buildStepRow("3", "Cari aplikasi 'SakuAman', lalu aktifkan tombol Izinkan (Allow).", textColor, secondaryTextColor),
          const SizedBox(height: 12),
        ],
      ),
      footerBuilder: (ctx) => BouncyTouchWrapper(
        scaleFactor: 0.97,
        onTap: () {
          HapticFeedback.mediumImpact();
          NativeNotificationService().initialize(onTransactionDetected: (_) {});
          FloatingGlassSheet.close(ctx, fast: true);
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
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.gear_alt_fill, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      "Buka Pengaturan Android Sekarang",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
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

  void _showBatteryOptimizationSheet(BuildContext context) {
    final bool isExempt = _systemStatus.isIgnoringBatteryOptimizations;
    final bool isAndroidNative = _systemStatus.isAndroidNative;

    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.72,
      icon: CupertinoIcons.battery_charging,
      accentColor: isExempt ? const Color(0xFF34C759) : const Color(0xFF007AFF),
      title: "2. Anti-Mati Latar Belakang",
      subtitle: isAndroidNative
          ? (isExempt
              ? "Aktif (Tidak Ada Batasan) • ${_systemStatus.displayDeviceLabel}"
              : "Perlu Diatur • ${_systemStatus.displayDeviceLabel}")
          : "Bebaskan dari Penghemat Baterai Android",
      bodyBuilder: (ctx, textColor, secondaryTextColor) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (isExempt ? const Color(0xFF34C759) : const Color(0xFF007AFF))
                  .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (isExempt ? const Color(0xFF34C759) : const Color(0xFF007AFF))
                    .withValues(alpha: 0.25),
                width: 0.8,
              ),
            ),
            child: Text(
              isExempt
                  ? "SakuAman sudah bebas dari pembatasan baterai sistem. Deteksi notifikasi latar belakang dapat berjalan optimal secara senyap."
                  : "Android sering menghentikan proses latar belakang saat layar mati. Ketuk tombol di bawah untuk langsung memberi izin 'Tidak Ada Batasan' bagi SakuAman.",
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "JIKA DIALOG OTOMATIS TIDAK MUNCUL:",
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          _buildStepRow("1", "Pilih 'Buka Pengaturan Baterai' di bawah.", textColor, secondaryTextColor),
          _buildStepRow("2", "Pastikan aplikasi yang dipilih adalah 'SakuAman'.", textColor, secondaryTextColor),
          _buildStepRow("3", "Pilih 'Penggunaan Baterai' / 'Penghemat Baterai'.", textColor, secondaryTextColor),
          _buildStepRow("4", "Ubah dari 'Dioptimalkan' ke 'Tidak Ada Batasan' (No Restrictions).", textColor, secondaryTextColor),
          const SizedBox(height: 12),
        ],
      ),
      footerBuilder: (ctx) => BouncyTouchWrapper(
        scaleFactor: 0.97,
        onTap: () async {
          HapticFeedback.mediumImpact();
          FloatingGlassSheet.close(ctx, fast: true);
          final launched =
              await SystemOptimizationService.requestIgnoreBatteryOptimizations();
          await _loadSecurityStatus();
          if (!launched && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                    "Buka Info Aplikasi SakuAman -> Baterai -> Tidak Ada Batasan."),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                duration: const Duration(seconds: 3),
              ),
            );
          }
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
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.battery_charging,
                      color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isExempt
                          ? "Periksa Pengaturan Baterai Android"
                          : "Bebaskan Penghemat Baterai Sekarang",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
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

  void _showAutoStartBrandGuideSheet(BuildContext context) {
    final bool isDark = widget.isDark;
    final String detectedBrand = _systemStatus.normalizedBrandKey;
    final List<({String key, String brand, List<String> steps})> brandGuides = [
      (
        key: 'xiaomi',
        brand: "Xiaomi / POCO / Redmi (MIUI & HyperOS)",
        steps: [
          "Buka Info Aplikasi 'SakuAman' -> Aktifkan toggle 'Mulai Otomatis' (Autostart).",
          "Di Penghemat Baterai: Pilih 'Tidak Ada Pembatasan'.",
          "Di Layar Multitasking (Recent Apps): Tekan lama kartu SakuAman -> Klik icon 'Gembok' agar tidak terhapus saat bersihkan RAM.",
        ],
      ),
      (
        key: 'samsung',
        brand: "Samsung Galaxy (One UI)",
        steps: [
          "Buka Pengaturan -> Perawatan Perangkat -> Baterai.",
          "Pilih 'Batas Penggunaan Latar Belakang'.",
          "Masukkan 'SakuAman' ke daftar 'Aplikasi yang tidak pernah tidur' (Never sleeping apps).",
        ],
      ),
      (
        key: 'oppo',
        brand: "Oppo & Realme (ColorOS / Realme UI)",
        steps: [
          "Buka Manajemen Aplikasi -> SakuAman -> Penggunaan Baterai.",
          "Aktifkan 'Izinkan Aktivitas Latar Belakang' dan 'Izinkan Mulai Otomatis'.",
        ],
      ),
      (
        key: 'vivo',
        brand: "Vivo & iQOO (Funtouch OS)",
        steps: [
          "Buka Pengaturan -> Baterai -> Konsumsi Daya Latar Belakang Tinggi.",
          "Cari SakuAman dan berikan izin aktif penuh.",
          "Di Pengelola Izin, aktifkan 'Mulai Otomatis'.",
        ],
      ),
    ];

    brandGuides.sort((a, b) {
      if (a.key == detectedBrand && b.key != detectedBrand) return -1;
      if (b.key == detectedBrand && a.key != detectedBrand) return 1;
      return 0;
    });

    _showGuideBottomSheet(
      context: context,
      heightFraction: 0.78,
      icon: CupertinoIcons.device_phone_portrait,
      accentColor: const Color(0xFF007AFF),
      title: "3. Izin Mulai Otomatis (Auto-Start)",
      subtitle: _systemStatus.manufacturer.trim().isNotEmpty
          ? "Perangkat Terdeteksi: ${_systemStatus.displayDeviceLabel}"
          : "Panduan Khusus Sesuai Merk HP Anda",
      bodyBuilder: (ctx, textColor, secondaryTextColor) => Column(
        children: [
          for (int idx = 0; idx < brandGuides.length; idx++) ...[
            if (idx > 0) const SizedBox(height: 10),
            _buildBrandCard(
              brand: brandGuides[idx].key == detectedBrand
                  ? "${brandGuides[idx].brand} • HP Ini"
                  : brandGuides[idx].brand,
              steps: brandGuides[idx].steps,
              isHighlighted: brandGuides[idx].key == detectedBrand,
              isDark: isDark,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
      footerBuilder: (ctx) => BouncyTouchWrapper(
        scaleFactor: 0.97,
        onTap: () async {
          HapticFeedback.mediumImpact();
          FloatingGlassSheet.close(ctx, fast: true);
          final target = await SystemOptimizationService.openAutoStartSettings();
          if (target == null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                    "Buka Pengaturan HP -> Aplikasi -> SakuAman -> Mulai Otomatis."),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                duration: const Duration(seconds: 3),
              ),
            );
          }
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
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.rocket_fill, color: Colors.white, size: 16),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      "Buka Pengaturan Mulai Otomatis",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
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
    bool isHighlighted = false,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlighted
            ? const Color(0xFF007AFF).withValues(alpha: isDark ? 0.14 : 0.07)
            : (isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.black.withValues(alpha: 0.03)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted
              ? const Color(0xFF007AFF).withValues(alpha: 0.35)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.black.withValues(alpha: 0.08)),
          width: isHighlighted ? 1.1 : 1.0,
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
