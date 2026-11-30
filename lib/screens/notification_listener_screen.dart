import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import '../models/transaction.dart';
import '../services/notification_parser.dart';
import '../services/native_notification_service.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/ambient_mesh_background.dart';
import '../theme/saku_theme.dart';

class NotificationListenerScreen extends StatefulWidget {
  final Function(TransactionModel) onTransactionDetected;
  final bool isDark;

  const NotificationListenerScreen({
    super.key,
    required this.onTransactionDetected,
    required this.isDark,
  });

  @override
  State<NotificationListenerScreen> createState() =>
      _NotificationListenerScreenState();
}

class _NotificationListenerScreenState extends State<NotificationListenerScreen> {
  bool _isServiceEnabled = false; // Default off, will request permission when turned on
  final ValueNotifier<bool> _isInteractingTopBar = ValueNotifier<bool>(false);
  final TextEditingController _customNotifController = TextEditingController();
  final NativeNotificationService _nativeService = NativeNotificationService();

  // Dynamic Floating Glass Toast state
  TransactionModel? _detectedToast;
  String? _toastError;
  Timer? _toastTimer;

  // Preset Notifikasi Nyata Bank & E-Wallet Indonesia dengan Identitas Brand Asli
  final List<Map<String, dynamic>> _samplePresets = [
    {
      "source": "BCA Mobile",
      "title": "Transaksi QRIS Berhasil",
      "body": "Pembayaran QRIS di KOPI KENANGAN sebesar Rp 28.000 berhasil.",
      "merchant": "Kopi Kenangan",
      "amountFormatted": "- Rp 28.000",
      "tag": "QRIS",
      "time": "Baru saja",
      "icon": CupertinoIcons.creditcard_fill,
      "brandColor": const Color(0xFF005BAC),
      "isIncome": false,
    },
    {
      "source": "GoPay",
      "title": "Pembayaran Berhasil",
      "body": "Kamu telah membayar Rp 18.500 ke GoRide.",
      "merchant": "GoRide Transport",
      "amountFormatted": "- Rp 18.500",
      "tag": "E-Wallet",
      "time": "15 mnt lalu",
      "icon": CupertinoIcons.bolt_fill,
      "brandColor": const Color(0xFF00AED6),
      "isIncome": false,
    },
    {
      "source": "Livin by Mandiri",
      "title": "Transfer Masuk",
      "body": "Dana Rp 3.500.000 dari PT SOLUSI DIGITAL telah masuk ke rekeningmu.",
      "merchant": "Transfer PT Solusi Digital",
      "amountFormatted": "+ Rp 3.500.000",
      "tag": "Gaji / Transfer",
      "time": "45 mnt lalu",
      "icon": CupertinoIcons.arrow_down_left_circle_fill,
      "brandColor": const Color(0xFFFFB700),
      "isIncome": true,
    },
    {
      "source": "DANA",
      "title": "Transaksi Sukses",
      "body": "Pembayaran sebesar Rp 64.000 di ALFAMART berhasil.",
      "merchant": "Alfamart Belanja",
      "amountFormatted": "- Rp 64.000",
      "tag": "Minimarket",
      "time": "2 jam lalu",
      "icon": CupertinoIcons.qrcode_viewfinder,
      "brandColor": const Color(0xFF118EEA),
      "isIncome": false,
    },
    {
      "source": "ShopeePay",
      "title": "SPay Berhasil",
      "body": "Pembayaran SPay di INDOMARET sebesar Rp 45.000 sukses.",
      "merchant": "Indomaret Belanja",
      "amountFormatted": "- Rp 45.000",
      "tag": "SPay",
      "time": "Kemarin",
      "icon": CupertinoIcons.bag_fill,
      "brandColor": const Color(0xFFEE4D2D),
      "isIncome": false,
    },
    {
      "source": "BRImo",
      "title": "QRIS BRImo",
      "body": "Pembayaran QRIS Rp 120.000 di SPBU PERTAMINA berhasil diproses.",
      "merchant": "SPBU Pertamina",
      "amountFormatted": "- Rp 120.000",
      "tag": "BBM",
      "time": "Kemarin",
      "icon": CupertinoIcons.building_2_fill,
      "brandColor": const Color(0xFF00529C),
      "isIncome": false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkServiceStatus();
  }

  Future<void> _checkServiceStatus() async {
    try {
      final bool isGranted =
          await NotificationListenerService.isPermissionGranted();
      final bool isListening = _nativeService.isListening;

      if (isGranted && !isListening) {
        await _nativeService.initialize(
            onTransactionDetected: _onTransactionReceived);
        _nativeService.startListening();
      }

      if (mounted) {
        setState(() {
          _isServiceEnabled = isGranted || isListening;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _isInteractingTopBar.dispose();
    _customNotifController.dispose();
    // PERBAIKAN PENTING: Jangan matikan service listener di sini.
    // Service background harus tetap aktif mendengarkan notifikasi m-banking
    // saat user keluar dari layar ini atau saat HP terkunci.
    super.dispose();
  }

  void _onTransactionReceived(TransactionModel tx) {
    if (mounted) {
      widget.onTransactionDetected(tx);
      _triggerSuccessToast(tx);
    }
  }

  Future<void> _toggleNativeService(bool enable) async {
    HapticFeedback.selectionClick();
    if (enable) {
      final isGranted = await _nativeService.initialize(onTransactionDetected: _onTransactionReceived);
      if (isGranted) {
        _nativeService.startListening();
        setState(() {
          _isServiceEnabled = true;
        });
        _triggerSuccessToast(TransactionModel(
            id: 'system',
            title: 'Sistem Terhubung',
            amount: 0,
            type: TransactionType.income,
            category: 'System',
            date: DateTime.now(),
            source: 'Saku',
            note: 'Mendengarkan notifikasi secara native...'));
      } else {
        _triggerErrorToast("Izin Notification Access ditolak.");
        setState(() {
          _isServiceEnabled = false;
        });
      }
    } else {
      _nativeService.stopListening();
      setState(() {
        _isServiceEnabled = false;
      });
    }
  }

  void _triggerSuccessToast(TransactionModel tx) {
    HapticFeedback.mediumImpact();
    _toastTimer?.cancel();
    setState(() {
      _detectedToast = tx;
      _toastError = null;
    });
    _toastTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) {
        setState(() {
          _detectedToast = null;
        });
      }
    });
  }

  void _triggerErrorToast(String message) {
    HapticFeedback.heavyImpact();
    _toastTimer?.cancel();
    setState(() {
      _toastError = message;
      _detectedToast = null;
    });
    _toastTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) {
        setState(() {
          _toastError = null;
        });
      }
    });
  }

  void _testPreset(Map<String, dynamic> preset) {
    if (!_isServiceEnabled) {
      _triggerErrorToast("Aktifkan Listener terlebih dahulu untuk membaca notifikasi.");
      return;
    }

    final result = NotificationParserEngine.parseNotification(
      appOrSender: preset["source"] as String,
      title: preset["title"] as String,
      body: preset["body"] as String,
    );

    if (result != null) {
      final tx = result.toTransaction();
      widget.onTransactionDetected(tx);
      _triggerSuccessToast(tx);
    }
  }

  void _testCustomInput() {
    final text = _customNotifController.text.trim();
    if (text.isEmpty) {
      _triggerErrorToast("Teks notifikasi masih kosong.");
      return;
    }

    if (!_isServiceEnabled) {
      _triggerErrorToast("Aktifkan Listener terlebih dahulu.");
      return;
    }

    final result = NotificationParserEngine.parseNotification(
      appOrSender: "Manual Simulator",
      title: "Notifikasi Uji Coba",
      body: text,
    );

    if (result != null) {
      final tx = result.toTransaction();
      widget.onTransactionDetected(tx);
      _customNotifController.clear();
      _triggerSuccessToast(tx);
    } else {
      _triggerErrorToast("Format tidak terbaca! Pastikan ada nominal (e.g. 'Rp 50.000') dan merchant.");
    }
  }

  Future<void> _pasteFromClipboard() async {
    HapticFeedback.selectionClick();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null && data.text!.isNotEmpty) {
      setState(() {
        _customNotifController.text = data.text!;
      });
    } else {
      _triggerErrorToast("Papan klip (clipboard) Anda kosong.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double topIslandPadding = statusBarHeight > 0 ? statusBarHeight + 6 : 8.0;

    // Selaras dengan kapsul kaca cair Saku v2 (Light Mode Only)
    final LiquidGlassStyle pillGlassStyle =
        LiquidGlassTabBar.defaultStyle.copyWith(
      shape: const LiquidGlassShape.continuousRoundedRectangle(
        cornerRadius: 19,
        clipQuality: LiquidGlassClipQuality.exact,
      ),
    );

    const jellyTouch = LiquidGlassTouch(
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Theme(
        data: SakuTheme.getTheme(isDark: isDark),
        child: AmbientMeshBackground(
          isDark: isDark,
          child: Stack(
            fit: StackFit.expand,
            children: [
          // ── KONTEN SCROLLABLE DI BAWAH KACA (FLOWS UNDERNEATH PINNED TOP BAR) ──
          ValueListenableBuilder<bool>(
            valueListenable: _isInteractingTopBar,
            builder: (context, isInteracting, _) => CustomScrollView(
              physics: isInteracting
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
            slivers: [
              // Spacer di bawah floating islands
              SliverToBoxAdapter(
                child: SizedBox(height: topIslandPadding + 46),
              ),

              // ── 1. LARGE TITLE "Auto-Catat Notif HP" & SUBTITLE ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Auto-Catat Notif HP",
                        style: TextStyle(
                          color: textColor,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Deteksi Otomatis Transaksi Bank & E-Wallet",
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

              // ── 2. HERO LIVE STATUS & LISTENER RADAR CARD ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: _buildHeroListenerCard(isDark, textColor, secondaryTextColor),
                ),
              ),

              // ── 3. SUPPORTED CHANNELS RIBBON (APPLE UPPERCASE SECTION) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "SALURAN TERHUBUNG",
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        "6 Aktif",
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _buildBankChip("BCA Mobile", const Color(0xFF005BAC), isDark),
                      _buildBankChip("Livin Mandiri", const Color(0xFFFFB700), isDark),
                      _buildBankChip("GoPay", const Color(0xFF00AED6), isDark),
                      _buildBankChip("DANA", const Color(0xFF118EEA), isDark),
                      _buildBankChip("ShopeePay", const Color(0xFFEE4D2D), isDark),
                      _buildBankChip("BRImo", const Color(0xFF00529C), isDark),
                    ],
                  ),
                ),
              ),

              // ── 4. SIMULATOR PRESET LIST (APPLE INSET GROUPED) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                  child: Text(
                    "SIMULASI NOTIFIKASI",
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: _buildGroupedPresetsCard(isDark, textColor, secondaryTextColor),
                ),
              ),

              // ── 5. MANUAL NOTIFICATION TESTER (APPLE INSET GROUPED) ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                  child: Text(
                    "UJI TEKS KUSTOM",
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: _buildCustomTesterCard(isDark, textColor, secondaryTextColor),
                ),
              ),

              // ── 6. 100% ON-DEVICE PRIVACY GUARANTEE FOOTER ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 18, 16, 40 + bottomInset),
                  child: _buildPrivacyCard(isDark, textColor, secondaryTextColor),
                ),
              ),
            ],
            ),
          ),

          // ── FLOATING TOP STATUS VIGNETTE (SECUKUP AREA STATUS BAR & BACK PILL) ──
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: (statusBarHeight > 0 ? statusBarHeight : 44) + 50,
            child: IgnorePointer(
              child: LiquidGlassScrollEdge(
                edge: LiquidGlassEdge.top,
                style: LiquidGlassScrollEdgeStyle.soft,
                blur: 8.5,
                blurCurve: Curves.easeInQuart,
                curve: Curves.easeOutCubic,
                color: isDark
                    ? Colors.black.withValues(alpha: 0.42)
                    : const Color(0xFFF6F8FC).withValues(alpha: 0.65),
              ),
            ),
          ),

          // ── PINNED TOP BACK PILL (< Kembali ALA IOS 26 TANPA PILL DUPLIKAT) ──
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) {
                if (!_isInteractingTopBar.value) {
                  _isInteractingTopBar.value = true;
                }
              },
              onPointerUp: (_) {
                if (_isInteractingTopBar.value) {
                  _isInteractingTopBar.value = false;
                }
              },
              onPointerCancel: (_) {
                if (_isInteractingTopBar.value) {
                  _isInteractingTopBar.value = false;
                }
              },
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, topIslandPadding, 16, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 108,
                    height: 38,
                    child: LiquidGlassLens(
                      style: pillGlassStyle,
                      touch: jellyTouch,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.chevron_left,
                                  color: isDark
                                      ? const Color(0xFF0A84FF)
                                      : const Color(0xFF007AFF),
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  "Kembali",
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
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

          // ── FLOATING LIQUID GLASS DYNAMIC ISLAND TOAST (INTERACTIVE INSTANT FEEDBACK) ──
          if (_detectedToast != null || _toastError != null)
            Positioned(
              top: topIslandPadding + 46,
              left: 20,
              right: 20,
              child: _buildDynamicToast(isDark, textColor),
            ),
            ],
          ),
        ),
      ),
    );
  }

  // ── WIDGET: HERO LISTENER RADAR CARD ──
  Widget _buildHeroListenerCard(
      bool isDark, Color textColor, Color secondaryTextColor) {
    final activeGreen =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);

    return Container(
      decoration: SakuTheme.groupedCardDecoration(
        isDark: isDark,
        borderRadius: 24,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    // Glowing Radar Beacon Avatar
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (_isServiceEnabled
                                ? activeGreen
                                : const Color(0xFF8E8E93))
                            .withValues(alpha: isDark ? 0.16 : 0.12),
                        border: Border.all(
                          color: (_isServiceEnabled
                                  ? activeGreen
                                  : const Color(0xFF8E8E93))
                              .withValues(alpha: isDark ? 0.28 : 0.30),
                          width: 0.9,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          _isServiceEnabled
                              ? CupertinoIcons.bell_fill
                              : CupertinoIcons.bell_slash_fill,
                          color: _isServiceEnabled
                              ? activeGreen
                              : const Color(0xFF8E8E93),
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Listener Notifikasi",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2.5),
                          Text(
                            _isServiceEnabled
                                ? "Memantau m-Banking & E-Wallet"
                                : "Aktifkan untuk deteksi otomatis",
                            style: TextStyle(
                              color: _isServiceEnabled
                                  ? activeGreen
                                  : secondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CupertinoSwitch(
                      value: _isServiceEnabled,
                      activeTrackColor: activeGreen,
                      onChanged: (val) => _toggleNativeService(val),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFF3C3C43).withValues(alpha: 0.12),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMiniBadge(
                      icon: CupertinoIcons.sparkles,
                      label: "On-Device AI",
                      color: secondaryTextColor,
                      textColor: textColor,
                    ),
                    _buildMiniBadge(
                      icon: CupertinoIcons.lock_shield_fill,
                      label: "100% Privat",
                      color: secondaryTextColor,
                      textColor: textColor,
                    ),
                    _buildMiniBadge(
                      icon: CupertinoIcons.checkmark_seal_fill,
                      label: "Bebas Biaya",
                      color: secondaryTextColor,
                      textColor: textColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniBadge({
    required IconData icon,
    required String label,
    required Color color,
    required Color textColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 13.5),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.80),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ── WIDGET: BANK CHIP RIBBON ──
  Widget _buildBankChip(String name, Color brandColor, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? SakuTheme.darkCard.withValues(alpha: 0.88)
            : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.065)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.75,
        ),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: brandColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            name,
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF0F172A),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }

  // ── WIDGET: GROUPED INSET PRESETS CONTAINER ──
  Widget _buildGroupedPresetsCard(
      bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      decoration: SakuTheme.groupedCardDecoration(isDark: isDark),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Column(
            children: [
              for (int i = 0; i < _samplePresets.length; i++) ...[
                _buildPresetItem(
                  _samplePresets[i],
                  isDark,
                  textColor,
                  secondaryTextColor,
                ),
                if (i < _samplePresets.length - 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 70, right: 16),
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
    );
  }

  Widget _buildPresetItem(
    Map<String, dynamic> preset,
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
  ) {
    final brandColor = preset["brandColor"] as Color;
    final icon = preset["icon"] as IconData;
    final merchant = preset["merchant"] as String;
    final source = preset["source"] as String;
    final amountFormatted = preset["amountFormatted"] as String;
    final tag = preset["tag"] as String;
    final isIncome = preset["isIncome"] as bool;
    final incomeColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);

    return BouncyTouchWrapper(
      scaleFactor: 0.98,
      onTap: () => _testPreset(preset),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Apple Frosted Tinted Squircle Brand Icon
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: brandColor.withValues(alpha: isDark ? 0.15 : 0.10),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: brandColor.withValues(alpha: isDark ? 0.25 : 0.16),
                  width: 0.75,
                ),
              ),
              child: Center(
                child: Icon(icon, color: brandColor, size: 19),
              ),
            ),
            const SizedBox(width: 12),
            // Merchant & Source Details (1 baris bersih, zero ragged wrap)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    merchant,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    "$source • $tag • ${preset['time']}",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Amount (Tabular Figures) & Test Hint
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountFormatted,
                  style: TextStyle(
                    color: isIncome ? incomeColor : textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Uji",
                      style: TextStyle(
                        color: secondaryTextColor.withValues(alpha: 0.75),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      CupertinoIcons.chevron_forward,
                      color: secondaryTextColor.withValues(alpha: 0.45),
                      size: 11,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── WIDGET: CUSTOM TESTER CARD ──
  Widget _buildCustomTesterCard(
      bool isDark, Color textColor, Color secondaryTextColor) {
    final activeBlue =
        isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);

    return Container(
      decoration: SakuTheme.groupedCardDecoration(isDark: isDark),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Input Teks Notifikasi",
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pasteFromClipboard,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.doc_on_clipboard,
                              color: activeBlue,
                              size: 13.5,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              "Tempel",
                              style: TextStyle(
                                color: activeBlue,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CupertinoTextField(
                  controller: _customNotifController,
                  placeholder:
                      "Contoh: Pembayaran QRIS di Starbucks Rp 55.000 sukses",
                  placeholderStyle: TextStyle(
                    color: secondaryTextColor.withValues(alpha: 0.55),
                    fontSize: 13,
                  ),
                  style: TextStyle(color: textColor, fontSize: 13.5),
                  maxLines: 3,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.35)
                        : const Color(0xFF767680).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.065)
                          : Colors.black.withValues(alpha: 0.04),
                      width: 0.75,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                BouncyTouchWrapper(
                  scaleFactor: 0.96,
                  onTap: _testCustomInput,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: activeBlue,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: activeBlue.withValues(alpha: 0.30),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          CupertinoIcons.sparkles,
                          color: Colors.white,
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          "Jalankan Engine Parser",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }

  // ── WIDGET: 100% ON-DEVICE PRIVACY CARD ──
  Widget _buildPrivacyCard(
      bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? SakuTheme.darkCard.withValues(alpha: 0.70)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.75,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            CupertinoIcons.lock_shield_fill,
            color: secondaryTextColor,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "100% Keamanan & Privasi On-Device",
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "SakuAman tidak membutuhkan akses login akun bank atau API perbankan pihak ketiga. Seluruh parsing notifikasi berjalan 100% offline di smartphone Anda tanpa transmisi data keluar.",
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── WIDGET: FLOATING DYNAMIC ISLAND TOAST BANNER ──
  Widget _buildDynamicToast(bool isDark, Color textColor) {
    final bool isError = _toastError != null;
    final tx = _detectedToast;
    final accentColor = isError
        ? const Color(0xFFFF3B30)
        : (isDark ? const Color(0xFF30D158) : const Color(0xFF34C759));

    return GestureDetector(
      onTap: () {
        setState(() {
          _detectedToast = null;
          _toastError = null;
        });
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? SakuTheme.darkCard.withValues(alpha: 0.92)
                    : Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: accentColor.withValues(alpha: isDark ? 0.38 : 0.45),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(alpha: 0.15),
                    ),
                    child: Center(
                      child: Icon(
                        isError
                            ? CupertinoIcons.exclamationmark_circle_fill
                            : CupertinoIcons.checkmark_circle_fill,
                        color: accentColor,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isError
                              ? "Peringatan Parser"
                              : "Auto-Catat Berhasil",
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          isError
                              ? _toastError!
                              : "${tx?.title ?? ''} • ${tx?.source ?? ''}",
                          style: TextStyle(
                            color: textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!isError && tx != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      tx.formattedAmount,
                      style: TextStyle(
                        color: tx.type == TransactionType.income
                            ? accentColor
                            : textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
