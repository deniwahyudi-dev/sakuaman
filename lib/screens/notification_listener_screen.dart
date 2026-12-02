import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import '../models/transaction.dart';
import '../services/native_notification_service.dart';
import '../services/notification_parser.dart';
import '../services/preferences_service.dart';
import '../theme/saku_theme.dart';
import '../widgets/ambient_mesh_background.dart';
import '../widgets/bank_logo_badge.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/floating_glass_sheet.dart';
import '../widgets/liquid_top_bar.dart';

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

class _NotificationListenerScreenState extends State<NotificationListenerScreen>
    with WidgetsBindingObserver {
  bool _isServiceEnabled = false;
  bool _isPermissionGranted = false;
  final ValueNotifier<bool> _isInteractingTopBar = ValueNotifier<bool>(false);
  final TextEditingController _customNotifController = TextEditingController();
  final NativeNotificationService _nativeService = NativeNotificationService();

  // Floating banner status saat deteksi / simulasi
  TransactionModel? _detectedToast;
  String? _toastError;
  Timer? _toastTimer;

  static const List<({String bankKey, String label})> _supportedChannels = [
    (bankKey: 'bca', label: 'BCA'),
    (bankKey: 'mandiri', label: 'Mandiri'),
    (bankKey: 'bri', label: 'BRI'),
    (bankKey: 'bni', label: 'BNI'),
    (bankKey: 'gopay', label: 'GoPay'),
    (bankKey: 'dana', label: 'DANA'),
    (bankKey: 'ovo', label: 'OVO'),
    (bankKey: 'shopeepay', label: 'ShopeePay'),
  ];

  // Preset simulasi berbasis format notifikasi bank & e-wallet Indonesia nyata
  static const List<Map<String, dynamic>> _samplePresets = [
    {
      'source': 'BCA Mobile',
      'bankKey': 'bca',
      'title': 'Transaksi QRIS Berhasil',
      'body': 'Pembayaran QRIS di KOPI KENANGAN sebesar Rp 28.000 berhasil.',
      'merchant': 'Kopi Kenangan',
      'amountFormatted': '- Rp 28.000',
      'subtitle': 'BCA Mobile • QRIS',
      'isIncome': false,
    },
    {
      'source': 'GoPay',
      'bankKey': 'gopay',
      'title': 'Pembayaran Berhasil',
      'body': 'Kamu telah membayar Rp 18.500 ke GoRide.',
      'merchant': 'GoRide',
      'amountFormatted': '- Rp 18.500',
      'subtitle': 'GoPay • Transportasi',
      'isIncome': false,
    },
    {
      'source': 'Livin by Mandiri',
      'bankKey': 'mandiri',
      'title': 'Transfer Masuk',
      'body':
          'Dana Rp 3.500.000 dari PT SOLUSI DIGITAL telah masuk ke rekeningmu.',
      'merchant': 'Transfer dari PT Solusi Digital',
      'amountFormatted': '+ Rp 3.500.000',
      'subtitle': "Livin' Mandiri • Masuk",
      'isIncome': true,
    },
    {
      'source': 'BRImo',
      'bankKey': 'bri',
      'title': 'QRIS BRImo',
      'body':
          'Pembayaran QRIS Rp 120.000 di SPBU PERTAMINA berhasil diproses.',
      'merchant': 'SPBU Pertamina',
      'amountFormatted': '- Rp 120.000',
      'subtitle': 'BRImo • BBM',
      'isIncome': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _nativeService.setForegroundToastObserver(_onForegroundNotification);
    _checkServiceStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkServiceStatus();
    }
  }

  Future<void> _checkServiceStatus() async {
    try {
      final bool isGranted =
          await NotificationListenerService.isPermissionGranted();
      final bool autoEnabled = await PreferencesService.isAutoNotifEnabled();
      final bool shouldListen = isGranted && autoEnabled;

      if (shouldListen && !_nativeService.isListening) {
        await _nativeService.initialize(
          onTransactionDetected: widget.onTransactionDetected,
        );
        _nativeService.startListening();
      } else if (!shouldListen && _nativeService.isListening) {
        _nativeService.stopListening();
      }

      if (mounted) {
        setState(() {
          _isPermissionGranted = isGranted;
          _isServiceEnabled = shouldListen;
        });
      }
    } catch (_) {
      // Tetap aman di lingkungan tanpa channel Android (iOS / widget test)
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nativeService.setForegroundToastObserver(null);
    _toastTimer?.cancel();
    _isInteractingTopBar.dispose();
    _customNotifController.dispose();
    super.dispose();
  }

  void _onForegroundNotification(TransactionModel tx) {
    if (mounted) {
      _triggerSuccessToast(tx);
    }
  }

  Future<void> _toggleNativeService(bool enable) async {
    HapticFeedback.selectionClick();
    if (enable) {
      bool isGranted = false;
      try {
        isGranted = await _nativeService.initialize(
          onTransactionDetected: widget.onTransactionDetected,
        );
      } catch (_) {}

      if (isGranted) {
        await PreferencesService.setAutoNotifEnabled(true);
        _nativeService.startListening();
        if (!mounted) return;
        setState(() {
          _isPermissionGranted = true;
          _isServiceEnabled = true;
        });
        _triggerSuccessToast(
          TransactionModel(
            id: 'system',
            title: 'Auto-Catat Aktif',
            amount: 0,
            type: TransactionType.income,
            category: 'System',
            date: DateTime.now(),
            source: 'SakuAman',
            note: 'Memantau notifikasi m-Banking & e-Wallet',
          ),
        );
      } else {
        if (!mounted) return;
        _triggerErrorToast('Izin Akses Notifikasi belum aktif.');
        setState(() {
          _isPermissionGranted = false;
          _isServiceEnabled = false;
        });
      }
    } else {
      await PreferencesService.setAutoNotifEnabled(false);
      _nativeService.stopListening();
      if (!mounted) return;
      setState(() => _isServiceEnabled = false);
    }
  }

  void _triggerSuccessToast(TransactionModel tx) {
    HapticFeedback.mediumImpact();
    _toastTimer?.cancel();
    setState(() {
      _detectedToast = tx;
      _toastError = null;
    });
    _toastTimer = Timer(const Duration(milliseconds: 3000), () {
      if (mounted) {
        setState(() => _detectedToast = null);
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
    _toastTimer = Timer(const Duration(milliseconds: 3000), () {
      if (mounted) {
        setState(() => _toastError = null);
      }
    });
  }

  void _testPreset(Map<String, dynamic> preset) {
    HapticFeedback.selectionClick();
    if (!_isServiceEnabled) {
      _triggerErrorToast('Aktifkan Listener Notifikasi terlebih dahulu.');
      return;
    }

    final result = NotificationParserEngine.parseNotification(
      appOrSender: preset['source'] as String,
      title: preset['title'] as String,
      body: preset['body'] as String,
    );

    if (result != null) {
      final tx = result.toTransaction();
      widget.onTransactionDetected(tx);
      _triggerSuccessToast(tx);
    }
  }

  void _openCustomNotifSheet(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);
    final activeBlue =
        isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);

    String? inlineError;

    FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Uji Teks Kustom',
      maxHeightFraction: 0.72,
      builder: (sheetCtx, closeSheet) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pasteClipboard() async {
              HapticFeedback.selectionClick();
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final clip = data?.text?.trim() ?? '';
              if (clip.isNotEmpty) {
                _customNotifController.text = clip;
                setSheetState(() => inlineError = null);
              } else {
                setSheetState(() => inlineError = 'Clipboard masih kosong.');
              }
            }

            void submitCustom() {
              HapticFeedback.selectionClick();
              final rawText = _customNotifController.text.trim();
              if (rawText.isEmpty) {
                setSheetState(
                  () => inlineError = 'Tempel atau ketik isi notifikasi dulu.',
                );
                return;
              }
              if (!_isServiceEnabled) {
                setSheetState(
                  () => inlineError =
                      'Aktifkan Listener Notifikasi terlebih dahulu.',
                );
                return;
              }

              final result = NotificationParserEngine.parseNotification(
                appOrSender: 'Manual Simulator',
                title: 'Notifikasi Uji Coba',
                body: rawText,
              );

              if (result != null) {
                final tx = result.toTransaction();
                _customNotifController.clear();
                closeSheet();
                widget.onTransactionDetected(tx);
                _triggerSuccessToast(tx);
              } else {
                HapticFeedback.heavyImpact();
                setSheetState(
                  () => inlineError =
                      'Format belum dikenali. Pastikan ada nominal (mis. Rp 50.000) dan merchant.',
                );
              }
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Uji Teks Notifikasi',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: pasteClipboard,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: activeBlue.withValues(
                              alpha: isDark ? 0.18 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.doc_on_clipboard,
                                color: activeBlue,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Tempel',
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
                  const SizedBox(height: 6),
                  const SizedBox(height: 12),
                  CupertinoTextField(
                    controller: _customNotifController,
                    autofocus: false,
                    placeholder:
                        'Contoh: Pembayaran QRIS Rp 45.000 di Indomaret berhasil.',
                    placeholderStyle: TextStyle(
                      color: secondaryTextColor.withValues(alpha: 0.55),
                      fontSize: 13.5,
                    ),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      height: 1.35,
                    ),
                    maxLines: 3,
                    padding: const EdgeInsets.all(14),
                    onChanged: (_) {
                      if (inlineError != null) {
                        setSheetState(() => inlineError = null);
                      }
                    },
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.34)
                          : const Color(0xFF767680).withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: inlineError != null
                            ? SakuTheme.crimsonRed.withValues(alpha: 0.6)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06)),
                        width: 0.9,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: Align(
                      key: ValueKey<String>(inlineError ?? 'hint'),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        inlineError ??
                            'Tempel notifikasi berisi nominal Rupiah dan nama merchant.',
                        maxLines: 2,
                        style: TextStyle(
                          color: inlineError != null
                              ? SakuTheme.crimsonRed
                              : secondaryTextColor,
                          fontSize: 12,
                          fontWeight: inlineError != null
                              ? FontWeight.w500
                              : FontWeight.w400,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: BouncyTouchWrapper(
                          scaleFactor: 0.96,
                          onTap: () => closeSheet(),
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Center(
                              child: Text(
                                'Batal',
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
                        child: BouncyTouchWrapper(
                          scaleFactor: 0.96,
                          onTap: submitCustom,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: activeBlue,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: activeBlue.withValues(alpha: 0.28),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'Simulasikan Catat',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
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
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final double statusBarHeight = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double topIslandPadding =
        FloatingHeaderPill.resolveTopPadding(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
      child: Theme(
        data: SakuTheme.getTheme(isDark: isDark),
        child: AmbientMeshBackground(
          isDark: isDark,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: false,
            body: Stack(
            fit: StackFit.expand,
            children: [
              // ── KONTEN SCROLLABLE APPLE INSET GROUPED ──
              ValueListenableBuilder<bool>(
                valueListenable: _isInteractingTopBar,
                builder: (context, isInteracting, _) => CustomScrollView(
                  physics: isInteracting
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox(height: topIslandPadding + 46),
                    ),

                    // ── 1. APPLE LARGE TITLE ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auto-Catat',
                              style: TextStyle(
                                color: textColor,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Deteksi transaksi otomatis dari notifikasi m-Banking dan e-Wallet.',
                              style: TextStyle(
                                color: secondaryTextColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                letterSpacing: -0.1,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── 2. KONTROL UTAMA + SYSTEM PERMISSION (IOS INSET GROUP) ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _buildListenerControlGroup(
                          isDark,
                          textColor,
                          secondaryTextColor,
                        ),
                      ),
                    ),

                    // Footer tenang khas iOS Settings (menggantikan badge marketing & box privasi ganda)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Text(
                          'Pembacaan notifikasi berjalan 100% lokal di perangkat tanpa akses login bank atau pengiriman data keluar.',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 12,
                            height: 1.38,
                          ),
                        ),
                      ),
                    ),

                    // ── 3. BANK & E-WALLET DIDUKUNG (GRID VEKTOR BERSIH TANPA CLIP) ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                        child: Text(
                          'DIDUKUNG OTOMATIS',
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
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _buildSupportedChannelsGroup(
                          isDark,
                          textColor,
                        ),
                      ),
                    ),

                    // ── 4. SIMULASI NOTIFIKASI & TESTER KUSTOM ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                        child: Text(
                          'SIMULASI NOTIFIKASI',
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
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _buildSimulationGroup(
                          context,
                          isDark,
                          textColor,
                          secondaryTextColor,
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(20, 8, 20, 38 + bottomInset),
                        child: Text(
                          'Ketuk salah satu contoh di atas untuk mencoba auto-catat langsung ke Beranda dan Riwayat.',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 12,
                            height: 1.38,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── FLOATING TOP VIGNETTE ──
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

              // ── PINNED BACK PILL ALA IOS 26 ──
              FloatingHeaderPill(
                alignment: Alignment.centerLeft,
                onInteractionChanged: (interacting) {
                  if (_isInteractingTopBar.value != interacting) {
                    _isInteractingTopBar.value = interacting;
                  }
                },
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).pop();
                },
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
                      'Kembali',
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

              // ── FLOATING STATUS TOAST ──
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
      ),
    );
  }

  Widget _buildInsetDivider(bool isDark, {double leftInset = 64}) {
    return Padding(
      padding: EdgeInsets.only(left: leftInset, right: 16),
      child: Divider(
        height: 1,
        thickness: 0.5,
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF3C3C43).withValues(alpha: 0.12),
      ),
    );
  }

  // ── GROUP 1: KONTROL LISTENER & IZIN SISTEM ──
  Widget _buildListenerControlGroup(
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
  ) {
    final activeGreen =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
    final activeBlue =
        isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);

    return Container(
      decoration: SakuTheme.groupedCardDecoration(
        isDark: isDark,
        borderRadius: 22,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _isServiceEnabled
                          ? activeGreen
                          : (isDark
                              ? const Color(0xFF2C2C2E)
                              : const Color(0xFFE5E5EA)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(
                        _isServiceEnabled
                            ? CupertinoIcons.bell_fill
                            : CupertinoIcons.bell_slash_fill,
                        color: _isServiceEnabled
                            ? Colors.white
                            : secondaryTextColor,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Listener Notifikasi',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isServiceEnabled
                              ? 'Aktif senyap memantau notifikasi masuk'
                              : (_isPermissionGranted
                                  ? 'Dijeda sementara'
                                  : 'Nonaktif'),
                          style: TextStyle(
                            color: _isServiceEnabled
                                ? activeGreen
                                : secondaryTextColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoSwitch(
                    value: _isServiceEnabled,
                    activeTrackColor: activeGreen,
                    onChanged: _toggleNativeService,
                  ),
                ],
              ),
            ),
            if (!_isPermissionGranted) ...[
              _buildInsetDivider(isDark, leftInset: 62),
              BouncyTouchWrapper(
                scaleFactor: 0.98,
                onTap: () => _toggleNativeService(true),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: activeBlue.withValues(
                              alpha: isDark ? 0.18 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              CupertinoIcons.shield_lefthalf_fill,
                              color: activeBlue,
                              size: 17,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Izin Akses Notifikasi',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Text(
                          'Atur',
                          style: TextStyle(
                            color: activeBlue,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          CupertinoIcons.chevron_forward,
                          color: secondaryTextColor.withValues(alpha: 0.45),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── GROUP 2: BANK & E-WALLET DIDUKUNG (4x2 AUTHENTIC BRAND GRID) ──
  Widget _buildSupportedChannelsGroup(bool isDark, Color textColor) {
    Widget buildRow(List<({String bankKey, String label})> items) {
      return Row(
        children: [
          for (final item in items)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BankLogoBadge(
                    bankKey: item.bankKey,
                    name: item.label,
                    size: 38,
                    borderRadius: 11,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: SakuTheme.groupedCardDecoration(
        isDark: isDark,
        borderRadius: 22,
      ),
      child: Column(
        children: [
          buildRow(_supportedChannels.sublist(0, 4)),
          const SizedBox(height: 14),
          buildRow(_supportedChannels.sublist(4, 8)),
        ],
      ),
    );
  }

  // ── GROUP 3: SIMULASI NOTIFIKASI & TESTER KUSTOM ──
  Widget _buildSimulationGroup(
    BuildContext context,
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
  ) {
    final activeBlue =
        isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);

    return Container(
      decoration: SakuTheme.groupedCardDecoration(
        isDark: isDark,
        borderRadius: 22,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            for (int i = 0; i < _samplePresets.length; i++) ...[
              _buildPresetItem(
                _samplePresets[i],
                isDark,
                textColor,
                secondaryTextColor,
              ),
              _buildInsetDivider(isDark, leftInset: 64),
            ],
            BouncyTouchWrapper(
              scaleFactor: 0.98,
              onTap: () => _openCustomNotifSheet(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: activeBlue.withValues(
                            alpha: isDark ? 0.18 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.text_bubble_fill,
                            color: activeBlue,
                            size: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Uji Teks Kustom...',
                              style: TextStyle(
                                color: activeBlue,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tempel notifikasi bank atau e-wallet lainnya',
                              style: TextStyle(
                                color: secondaryTextColor,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        CupertinoIcons.chevron_forward,
                        color: secondaryTextColor.withValues(alpha: 0.45),
                        size: 14,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
    final bankKey = preset['bankKey'] as String;
    final source = preset['source'] as String;
    final merchant = preset['merchant'] as String;
    final subtitle = preset['subtitle'] as String;
    final amountFormatted = preset['amountFormatted'] as String;
    final isIncome = preset['isIncome'] as bool;
    final incomeColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);

    return BouncyTouchWrapper(
      scaleFactor: 0.98,
      onTap: () => _testPreset(preset),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              BankLogoBadge(
                bankKey: bankKey,
                name: source,
                size: 36,
                borderRadius: 10,
              ),
              const SizedBox(width: 12),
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
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
              Text(
                amountFormatted,
                style: TextStyle(
                  color: isIncome ? incomeColor : textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_forward,
                color: secondaryTextColor.withValues(alpha: 0.42),
                size: 13,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── FLOATING STATUS TOAST ──
  Widget _buildDynamicToast(bool isDark, Color textColor) {
    final bool isError = _toastError != null;
    final tx = _detectedToast;
    final accentColor = isError
        ? SakuTheme.crimsonRed
        : (isDark ? const Color(0xFF30D158) : const Color(0xFF34C759));
    final bool hasBrandSource = !isError &&
        tx != null &&
        tx.source.isNotEmpty &&
        tx.source != 'Saku' &&
        tx.source != 'SakuAman';

    return GestureDetector(
      onTap: () {
        setState(() {
          _detectedToast = null;
          _toastError = null;
        });
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.10),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isDark
                    ? SakuTheme.darkCard.withValues(alpha: 0.92)
                    : Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: accentColor.withValues(alpha: isDark ? 0.38 : 0.42),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  if (hasBrandSource)
                    BankLogoBadge(
                      bankKey: tx.source,
                      name: tx.source,
                      size: 32,
                      borderRadius: 9,
                    )
                  else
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
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isError
                              ? 'Perlu Perhatian'
                              : (tx?.amount == 0
                                  ? 'Status Sistem'
                                  : 'Tercatat Otomatis'),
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
                              : (tx != null && tx.amount > 0
                                  ? '${tx.title} • ${tx.source}'
                                  : (tx?.title ?? '')),
                          style: TextStyle(
                            color: textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!isError && tx != null && tx.amount > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      tx.formattedAmount,
                      style: TextStyle(
                        color: tx.type == TransactionType.income
                            ? accentColor
                            : textColor,
                        fontSize: 13.5,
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
