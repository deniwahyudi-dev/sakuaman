import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../models/wallet_account.dart';
import '../services/receipt_parser.dart';
import '../theme/saku_theme.dart';
import '../utils/rupiah_input_formatter.dart';
import 'bank_logo_badge.dart';
import 'bouncy_touch_wrapper.dart';
import 'floating_glass_sheet.dart';

/// Full-Screen Apple VisionOS Live Camera Scanner untuk Nota Fisik & E-Receipt
class ReceiptScannerSheet extends StatefulWidget {
  final bool isDark;
  final List<WalletAccount> wallets;
  final List<TransactionModel> transactions;
  final Function(ParsedReceiptResult) onReceiptScanned;
  final bool embeddedInMorph;
  final bool isCameraAllowed;
  final VoidCallback? onClose;

  const ReceiptScannerSheet({
    super.key,
    required this.isDark,
    this.wallets = const [],
    this.transactions = const [],
    required this.onReceiptScanned,
    this.embeddedInMorph = false,
    this.isCameraAllowed = true,
    this.onClose,
  });

  @override
  State<ReceiptScannerSheet> createState() => _ReceiptScannerSheetState();
}

class _ReceiptScannerSheetState extends State<ReceiptScannerSheet>
    with SingleTickerProviderStateMixin {
  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  late AnimationController _laserController;
  final ImagePicker _picker = ImagePicker();
  TextRecognizer? _textRecognizer;
  BarcodeScanner? _barcodeScanner;

  final TextEditingController _merchantController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _amountFocusNode = FocusNode();

  CameraController? _cameraController;
  CameraDescription? _activeCamera;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;
  bool _hasStartedHardwareInit = false;
  bool _isFlashOn = false;
  bool _isCapturing = false;
  bool _showShutterFlash = false;
  bool _isScanning = false;
  bool _isProcessingStreamFrame = false;
  bool _isDisposed = false;
  DateTime _lastStreamScanAt = DateTime.fromMillisecondsSinceEpoch(0);

  ParsedReceiptResult? _activeResult;
  WalletAccount? _selectedWallet;
  String? _amountErrorHint;
  String? _scanFeedbackMessage;
  Timer? _feedbackTimer;
  Timer? _deferredInitTimer;
  Offset? _focusPointNormalized;
  Timer? _focusIndicatorTimer;

  List<String> get _knownMerchants {
    if (widget.transactions.isEmpty) return const [];
    final counts = <String, int>{};
    final canonical = <String, String>{};

    for (final tx in widget.transactions) {
      final raw = tx.title.trim();
      final lower = raw.toLowerCase();
      if (raw.length < 3 || raw.length > 42) continue;
      if (RegExp(r'^(?:rp\.?|idr)\s*[0-9.,]*', caseSensitive: false).hasMatch(raw)) {
        continue;
      }
      if (lower == 'belanja toko' ||
          lower == 'merchant qris' ||
          lower == 'transaksi qr' ||
          lower == 'pembayaran qr' ||
          lower == 'tagihan utilitas' ||
          lower.startsWith('pengeluaran ') ||
          lower.startsWith('pemasukan ') ||
          lower.startsWith('pembayaran ')) {
        continue;
      }
      final key = lower.replaceAll(RegExp(r'\s+'), ' ');
      counts[key] = (counts[key] ?? 0) + 1;
      canonical.putIfAbsent(key, () => raw);
    }

    final keys = canonical.keys.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    return keys.take(50).map((k) => canonical[k]!).toList();
  }

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasStartedHardwareInit) return;

    if (widget.embeddedInMorph) {
      if (widget.isCameraAllowed) {
        _hasStartedHardwareInit = true;
        _initVisionAndCamera();
      }
      return;
    }

    _hasStartedHardwareInit = true;

    final anim = ModalRoute.of(context)?.animation;
    if (anim == null || anim.status == AnimationStatus.completed) {
      _initVisionAndCamera();
    } else {
      void onStatus(AnimationStatus status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          anim.removeStatusListener(onStatus);
          _deferredInitTimer?.cancel();
          if (mounted && !_isDisposed && status == AnimationStatus.completed) {
            _initVisionAndCamera();
          }
        }
      }
      anim.addStatusListener(onStatus);
      // Fallback pengaman bila route animation tidak memicu completed event
      _deferredInitTimer = Timer(const Duration(milliseconds: 520), () {
        anim.removeStatusListener(onStatus);
        if (mounted && !_isDisposed && _cameraController == null) {
          _initVisionAndCamera();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant ReceiptScannerSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCameraAllowed && !oldWidget.isCameraAllowed) {
      if (!_hasStartedHardwareInit) {
        _hasStartedHardwareInit = true;
        _initVisionAndCamera();
      } else {
        unawaited(_startQrStreamIfReady());
      }
    } else if (!widget.isCameraAllowed && oldWidget.isCameraAllowed) {
      unawaited(_stopQrStreamSafely());
    }
  }

  void _ensureVisionToolsInitialized() {
    _textRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    _barcodeScanner ??= BarcodeScanner(formats: [BarcodeFormat.qrCode]);
  }

  Future<void> _initVisionAndCamera() async {
    _ensureVisionToolsInitialized();
    await _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras != null && _cameras!.isNotEmpty) {
        final backCamera = _cameras!.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => _cameras!.first,
        );

        final formatGroup = defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888;

        CameraController controller = CameraController(
          backCamera,
          ResolutionPreset.veryHigh,
          enableAudio: false,
          imageFormatGroup: formatGroup,
        );

        try {
          await controller.initialize();
        } catch (_) {
          await controller.dispose();
          controller = CameraController(
            backCamera,
            ResolutionPreset.high,
            enableAudio: false,
            imageFormatGroup: formatGroup,
          );
          await controller.initialize();
        }
        if (!mounted || _isDisposed) {
          await controller.dispose();
          return;
        }

        try {
          await controller.setFocusMode(FocusMode.auto);
        } catch (_) {}
        try {
          await controller.setExposureMode(ExposureMode.auto);
        } catch (_) {}

        setState(() {
          _activeCamera = backCamera;
          _cameraController = controller;
          _isCameraInitialized = true;
        });

        await _startQrStreamIfReady();
      }
    } catch (e) {
      debugPrint("Camera init fallback: $e");
    }
  }

  Future<void> _onTapToFocus(
    TapDownDetails details,
    double boxWidth,
    double boxHeight,
  ) async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || boxWidth <= 0 || boxHeight <= 0) {
      return;
    }

    final nx = (details.localPosition.dx / boxWidth).clamp(0.05, 0.95);
    final ny = (details.localPosition.dy / boxHeight).clamp(0.05, 0.95);

    HapticFeedback.selectionClick();
    _focusIndicatorTimer?.cancel();
    if (mounted) {
      setState(() => _focusPointNormalized = Offset(nx, ny));
    }
    _focusIndicatorTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted && !_isDisposed) {
        setState(() => _focusPointNormalized = null);
      }
    });

    try {
      await ctrl.setFocusMode(FocusMode.auto);
      await ctrl.setFocusPoint(Offset(nx, ny));
    } catch (_) {}
    try {
      await ctrl.setExposurePoint(Offset(nx, ny));
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _feedbackTimer?.cancel();
    _deferredInitTimer?.cancel();
    _focusIndicatorTimer?.cancel();
    _laserController.dispose();
    _merchantController.dispose();
    _amountController.dispose();
    _amountFocusNode.dispose();
    final ctrl = _cameraController;
    _cameraController = null;
    if (ctrl != null) {
      unawaited(_disposeCameraSafely(ctrl));
    }
    if (_textRecognizer != null) {
      unawaited(_textRecognizer!.close());
    }
    if (_barcodeScanner != null) {
      unawaited(_barcodeScanner!.close());
    }
    super.dispose();
  }

  Future<void> _disposeCameraSafely(CameraController ctrl) async {
    try {
      if (ctrl.value.isInitialized && ctrl.value.isStreamingImages) {
        await ctrl.stopImageStream();
      }
    } catch (_) {}
    try {
      await ctrl.dispose();
    } catch (_) {}
  }

  Future<void> _startQrStreamIfReady() async {
    final ctrl = _cameraController;
    if (!mounted ||
        _isDisposed ||
        ctrl == null ||
        !ctrl.value.isInitialized ||
        _activeResult != null ||
        _isCapturing ||
        _isScanning) {
      return;
    }
    if (!ctrl.supportsImageStreaming() || ctrl.value.isStreamingImages) {
      return;
    }

    try {
      await ctrl.startImageStream(_onCameraFrame);
    } catch (e) {
      debugPrint("QR stream unavailable, manual shutter still active: $e");
    }
  }

  Future<void> _stopQrStreamSafely() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (!ctrl.value.isStreamingImages) return;
    try {
      await ctrl.stopImageStream();
    } catch (_) {}
  }

  Future<void> _onCameraFrame(CameraImage image) async {
    if (!mounted ||
        _isDisposed ||
        _isProcessingStreamFrame ||
        _isCapturing ||
        _isScanning ||
        _activeResult != null) {
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastStreamScanAt).inMilliseconds < 360) {
      return;
    }

    _isProcessingStreamFrame = true;
    _lastStreamScanAt = now;

    try {
      final inputImage = _inputImageFromCameraImage(image);
      final scanner = _barcodeScanner;
      if (inputImage == null || scanner == null) return;

      final barcodes = await scanner.processImage(inputImage);
      if (!mounted || _isDisposed || _activeResult != null) return;

      for (final barcode in barcodes) {
        final raw = (barcode.rawValue ?? barcode.displayValue ?? '').trim();
        if (raw.isEmpty) continue;

        // Kunci otomatis hanya untuk QR pembayaran/QRIS agar QR promo struk tidak mengganggu OCR
        if (!ReceiptParserEngine.isPaymentQrPayload(raw)) {
          continue;
        }

        final parsed = ReceiptParserEngine.parseQrPayload(
          raw,
          allowGenericQr: false,
          knownMerchants: _knownMerchants,
        );
        if (parsed != null) {
          await _stopQrStreamSafely();
          if (!mounted || _isDisposed) return;
          HapticFeedback.heavyImpact();
          _presentResult(parsed);
          return;
        }
      }
    } catch (e) {
      debugPrint("Live QR frame skipped: $e");
    } finally {
      _isProcessingStreamFrame = false;
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    final camera = _activeCamera;
    final ctrl = _cameraController;
    if (camera == null || ctrl == null) return null;

    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      var rotationCompensation = _orientations[ctrl.value.deviceOrientation] ?? 0;
      if (camera.lensDirection == CameraLensDirection.front) {
        rotationCompensation = (sensorOrientation + rotationCompensation) % 360;
      } else {
        rotationCompensation = (sensorOrientation - rotationCompensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
    }
    if (rotation == null) return null;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      if (image.planes.length != 1) return null;
      return InputImage.fromBytes(
        bytes: image.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
    }

    // Android: NV21 single-plane (default CameraX request) atau konversi aman 3-plane YUV420
    Uint8List? nv21Bytes;
    if (image.planes.length == 1) {
      nv21Bytes = image.planes.first.bytes;
    } else if (image.planes.length == 3) {
      nv21Bytes = _yuv420ToNv21(image);
    }
    if (nv21Bytes == null) return null;

    return InputImage.fromBytes(
      bytes: nv21Bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );
  }

  Uint8List? _yuv420ToNv21(CameraImage image) {
    try {
      final width = image.width;
      final height = image.height;
      final yPlane = image.planes[0];
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];

      final out = Uint8List(width * height + (width * height) ~/ 2);
      int offset = 0;

      for (int row = 0; row < height; row++) {
        final srcStart = row * yPlane.bytesPerRow;
        if (srcStart + width > yPlane.bytes.length) return null;
        out.setRange(offset, offset + width, yPlane.bytes, srcStart);
        offset += width;
      }

      final uvHeight = height ~/ 2;
      final uvWidth = width ~/ 2;
      final uPixelStride = uPlane.bytesPerPixel ?? 1;
      final vPixelStride = vPlane.bytesPerPixel ?? 1;

      for (int row = 0; row < uvHeight; row++) {
        for (int col = 0; col < uvWidth; col++) {
          final vIdx = row * vPlane.bytesPerRow + col * vPixelStride;
          final uIdx = row * uPlane.bytesPerRow + col * uPixelStride;
          if (vIdx >= vPlane.bytes.length || uIdx >= uPlane.bytes.length) {
            return null;
          }
          out[offset++] = vPlane.bytes[vIdx];
          out[offset++] = uPlane.bytes[uIdx];
        }
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    HapticFeedback.lightImpact();
    try {
      final next = !_isFlashOn;
      await _cameraController!.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _isFlashOn = next);
    } catch (e) {
      debugPrint("Flash error: $e");
    }
  }

  WalletAccount? _resolveWalletForSource(String source) {
    if (widget.wallets.isEmpty) return null;
    final s = source.toLowerCase().trim();
    for (final w in widget.wallets) {
      final k = w.sourceKey.toLowerCase().trim();
      final n = w.name.toLowerCase().trim();
      if (s == k || s.contains(k) || n.contains(s)) return w;
    }
    if (s.contains('qris') ||
        s.contains('gopay') ||
        s.contains('ovo') ||
        s.contains('dana') ||
        s.contains('shopee')) {
      for (final w in widget.wallets) {
        if (w.sourceKey.toLowerCase() == 'gopay' || w.iconKey == 'ewallet') {
          return w;
        }
      }
    }
    if (s.contains('manual') || s.contains('tunai') || s.contains('cash')) {
      for (final w in widget.wallets) {
        if (w.sourceKey.toLowerCase() == 'manual' || w.iconKey == 'cash') {
          return w;
        }
      }
    }
    return widget.wallets.first;
  }

  void _presentResult(ParsedReceiptResult result) {
    _merchantController.text = result.merchant;
    _amountController.text = result.amount > 0
        ? NumberFormat.decimalPattern('id_ID').format(result.amount.round())
        : '';
    _amountErrorHint = null;
    _selectedWallet = _resolveWalletForSource(result.source);

    setState(() {
      _activeResult = result;
      _scanFeedbackMessage = null;
      _isScanning = false;
      _isCapturing = false;
    });

    if (result.needsManualAmount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _activeResult != null) {
          _amountFocusNode.requestFocus();
        }
      });
    }
  }

  // ── 1. AMBIL FOTO LANGSUNG DARI LIVE CAMERA SHUTTER ──
  Future<void> _captureFromLiveCamera() async {
    if (_isCapturing || _isScanning) return;

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      _pickImageAndScan(ImageSource.camera);
      return;
    }

    HapticFeedback.heavyImpact();
    setState(() {
      _isCapturing = true;
      _isScanning = true;
      _showShutterFlash = true;
    });

    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _showShutterFlash = false);
    });

    try {
      await _stopQrStreamSafely();
      final XFile photo = await _cameraController!.takePicture();
      await _processImageFile(photo.path);
    } catch (e) {
      debugPrint("Capture error: $e");
      if (mounted) {
        setState(() {
          _isCapturing = false;
          _isScanning = false;
        });
        await _startQrStreamIfReady();
      }
    }
  }

  void _showInlineFeedback(String message) {
    _feedbackTimer?.cancel();
    if (!mounted) return;
    setState(() => _scanFeedbackMessage = message);
    _feedbackTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _scanFeedbackMessage = null);
      }
    });
  }

  // ── 2. AMBIL FOTO DARI GALERI ATAU KAMERA SYSTEM ──
  Future<void> _pickImageAndScan(ImageSource source) async {
    HapticFeedback.lightImpact();
    await _stopQrStreamSafely();
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2048,
      );
      if (image == null) {
        await _startQrStreamIfReady();
        return;
      }

      setState(() {
        _isScanning = true;
        _scanFeedbackMessage = null;
      });
      HapticFeedback.mediumImpact();

      await _processImageFile(image.path);
    } catch (e) {
      if (!mounted) return;
      _showInlineFeedback("Gagal memproses gambar");
      setState(() => _isScanning = false);
      await _startQrStreamIfReady();
    }
  }

  Future<void> _processImageFile(String filePath) async {
    try {
      _ensureVisionToolsInitialized();
      final inputImage = InputImage.fromFilePath(filePath);

      List<Barcode> barcodes = const [];
      try {
        barcodes = await _barcodeScanner!.processImage(inputImage);
      } catch (e) {
        debugPrint("Barcode scan error: $e");
      }

      String alignedOcrText = '';
      try {
        final RecognizedText recognizedText =
            await _textRecognizer!.processImage(inputImage);
        alignedOcrText = _buildAlignedOcrText(recognizedText);
      } catch (e) {
        debugPrint("Text OCR error: $e");
      }

      ParsedReceiptResult? parsed;

      // Prioritas 1: QR pembayaran / e-receipt bila foto berisi QRIS/e-nota
      final knownMerchants = _knownMerchants;
      for (final barcode in barcodes) {
        final raw = (barcode.rawValue ?? barcode.displayValue ?? '').trim();
        if (raw.isEmpty) continue;
        if (ReceiptParserEngine.isPaymentQrPayload(raw)) {
          parsed = ReceiptParserEngine.parseQrPayload(
            raw,
            fallbackOcrText: alignedOcrText,
            allowGenericQr: true,
            knownMerchants: knownMerchants,
          );
          if (parsed != null) break;
        }
      }

      // Prioritas 2: OCR Struk fisik / digital
      if (parsed == null && alignedOcrText.trim().isNotEmpty) {
        parsed = ReceiptParserEngine.parseReceiptText(
          alignedOcrText,
          knownMerchants: knownMerchants,
        );
      }

      if (!mounted) return;
      if (parsed == null) {
        _showInlineFeedback("Nota belum terbaca. Pastikan terang & fokus.");
        setState(() {
          _isScanning = false;
          _isCapturing = false;
        });
        await _startQrStreamIfReady();
        return;
      }

      HapticFeedback.selectionClick();
      _presentResult(parsed);
    } catch (e) {
      if (!mounted) return;
      _showInlineFeedback("Gagal memindai. Coba ulangi.");
      setState(() {
        _isScanning = false;
        _isCapturing = false;
      });
      await _startQrStreamIfReady();
    }
  }

  String _buildAlignedOcrText(RecognizedText recognizedText) {
    final ocrLines = <ReceiptOcrLine>[];
    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        ocrLines.add(
          ReceiptOcrLine(
            text: line.text,
            top: line.boundingBox.top,
            bottom: line.boundingBox.bottom,
            left: line.boundingBox.left,
            right: line.boundingBox.right,
          ),
        );
      }
    }
    final aligned = ReceiptParserEngine.reconstructTextRows(ocrLines);
    return aligned.isNotEmpty ? aligned : recognizedText.text;
  }

  String _formatRp(double amount) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  double _parseEditedAmount() {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0.0;
    return double.tryParse(digits) ?? 0.0;
  }

  void _closeSheet() {
    FocusScope.of(context).unfocus();
    unawaited(_stopQrStreamSafely());
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _confirmAndUseResult() {
    final active = _activeResult;
    if (active == null) return;

    final finalAmount = _parseEditedAmount();
    if (finalAmount <= 0) {
      HapticFeedback.heavyImpact();
      setState(() {
        _amountErrorHint = "Masukkan nominal transaksi terlebih dahulu";
      });
      _amountFocusNode.requestFocus();
      return;
    }

    final merchantText = _merchantController.text.trim();
    final updated = active.copyWith(
      merchant: merchantText.isNotEmpty ? merchantText : active.merchant,
      amount: finalAmount,
      source: _selectedWallet?.sourceKey ?? active.source,
    );

    HapticFeedback.heavyImpact();
    widget.onReceiptScanned(updated);
    _closeSheet();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final double maxCardHeight =
        (size.height - viewInsetsBottom - 40).clamp(300.0, 660.0);

    final bool isDark = widget.isDark;
    final Color primaryText =
        isDark ? SakuTheme.darkTextPrimary : SakuTheme.lightTextPrimary;
    final Color secondaryText =
        isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;
    final Color pillBg = widget.embeddedInMorph
        ? (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.48))
        : SakuTheme.lightBg;
    final Color pillBorder = widget.embeddedInMorph
        ? Colors.white.withValues(alpha: isDark ? 0.18 : 0.72)
        : SakuTheme.lightCardBorder;

    final Widget contentColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
            SheetDragHandle(
              color: primaryText.withValues(alpha: isDark ? 0.34 : 0.32),
              margin: const EdgeInsets.only(top: 10, bottom: 2),
            ),

            // ── 1. HEADER BERSIH ALA APPLE ──
            Padding(
              padding: widget.embeddedInMorph
                  ? const EdgeInsets.fromLTRB(16, 4, 16, 8)
                  : const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: SakuTheme.neonGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Scan Nota",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: primaryText,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_activeResult == null) ...[
              // ── 2. KOTAK KAMERA BERSIH ──
              Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: widget.embeddedInMorph ? 14 : 16),
                child: _buildCompactCameraWindow(size),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 9, left: 16, right: 16),
                child: Text(
                  _isScanning
                      ? "Membaca struk..."
                      : "Posisikan struk di dalam kotak",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                  ),
                ),
              ),

              // ── 3. DOCK KONTROL SIMETRIS (GALERI • SHUTTER • FLASH) ──
              Padding(
                padding: widget.embeddedInMorph
                    ? const EdgeInsets.fromLTRB(22, 12, 22, 14)
                    : const EdgeInsets.fromLTRB(24, 14, 24, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    BouncyTouchWrapper(
                      scaleFactor: 0.90,
                      onTap: () => _pickImageAndScan(ImageSource.gallery),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: pillBorder,
                            width: 0.9,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.photo_on_rectangle,
                            color: primaryText,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    BouncyTouchWrapper(
                      scaleFactor: 0.92,
                      onTap: _captureFromLiveCamera,
                      child: Container(
                        width: widget.embeddedInMorph ? 62 : 68,
                        height: widget.embeddedInMorph ? 62 : 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(
                            alpha: widget.embeddedInMorph ? 0.85 : 1.0,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.90),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: SakuTheme.lightTextPrimary
                                  .withValues(alpha: 0.12),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(
                              alpha: widget.embeddedInMorph ? 0.90 : 1.0,
                            ),
                            border: Border.all(
                              color: SakuTheme.electricBlue,
                              width: 3.0,
                            ),
                          ),
                          child: Center(
                            child: _isScanning
                                ? const CupertinoActivityIndicator(
                                    radius: 12,
                                    color: SakuTheme.electricBlue,
                                  )
                                : Container(
                                    width: widget.embeddedInMorph ? 44 : 48,
                                    height: widget.embeddedInMorph ? 44 : 48,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: SakuTheme.electricBlue
                                          .withValues(alpha: 0.08),
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.camera_fill,
                                      color: SakuTheme.electricBlue,
                                      size: 21,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    BouncyTouchWrapper(
                      scaleFactor: 0.90,
                      onTap: _toggleFlash,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _isFlashOn
                              ? SakuTheme.radiantAmber.withValues(alpha: 0.18)
                              : pillBg,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: _isFlashOn
                                ? SakuTheme.radiantAmber
                                : pillBorder,
                            width: 0.9,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            _isFlashOn
                                ? CupertinoIcons.bolt_fill
                                : CupertinoIcons.bolt,
                            color: _isFlashOn
                                ? SakuTheme.radiantAmber
                                : primaryText,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Padding(
                padding: widget.embeddedInMorph
                    ? const EdgeInsets.fromLTRB(14, 2, 14, 14)
                    : const EdgeInsets.fromLTRB(18, 4, 18, 18),
                child: _buildVisionResultTicket(context),
              ),
            ],
      ],
    );

    final Widget sheetBody = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: widget.embeddedInMorph
          ? contentColumn
          : AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: contentColumn,
            ),
    );

    if (widget.embeddedInMorph) {
      return Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: sheetBody,
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(18, 10, 18, 10 + viewInsetsBottom),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight: maxCardHeight,
              ),
              child: GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.97),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: Colors.white,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            SakuTheme.lightTextPrimary.withValues(alpha: 0.16),
                        blurRadius: 36,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: sheetBody,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCameraWindow(Size screenSize) {
    final bool isDark = widget.isDark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final double boxWidth = constraints.maxWidth;
        final double maxReceiptH = widget.embeddedInMorph
            ? (screenSize.height * 0.39).clamp(228.0, 298.0)
            : (screenSize.height * 0.44).clamp(250.0, 340.0);
        final double targetHeight = widget.embeddedInMorph
            ? (boxWidth * 0.94).clamp(228.0, maxReceiptH)
            : (boxWidth * 1.06).clamp(240.0, maxReceiptH);

        return Container(
          width: boxWidth,
          height: targetHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: isDark ? const Color(0xFF0F172A) : SakuTheme.lightBg,
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.16 : 0.65),
              width: 1.0,
            ),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_isCameraInitialized && _cameraController != null)
                ? (details) => _onTapToFocus(details, boxWidth, targetHeight)
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_isCameraInitialized && _cameraController != null)
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _cameraController!.value.previewSize?.height ?? boxWidth,
                        height: _cameraController!.value.previewSize?.width ?? targetHeight,
                        child: CameraPreview(_cameraController!),
                      ),
                    )
                else
                  Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.1,
                        colors: isDark
                            ? const [
                                Color(0xFF1E293B),
                                Color(0xFF0F172A),
                              ]
                            : (widget.embeddedInMorph
                                ? [
                                    Colors.white.withValues(alpha: 0.60),
                                    Colors.white.withValues(alpha: 0.42),
                                  ]
                                : const [
                                    Color(0xFFFFFFFF),
                                    Color(0xFFF1F5F9),
                                  ]),
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CupertinoActivityIndicator(
                            radius: 12,
                            color: SakuTheme.electricBlue,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "Menyiapkan Kamera...",
                            style: TextStyle(
                              color: (isDark
                                      ? SakuTheme.darkTextPrimary
                                      : SakuTheme.lightTextPrimary)
                                  .withValues(alpha: 0.72),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 4 Minimalist Corner Guides
                const Positioned(
                  top: 14,
                  left: 14,
                  child: _CornerBracket(isTop: true, isLeft: true),
                ),
                const Positioned(
                  top: 14,
                  right: 14,
                  child: _CornerBracket(isTop: true, isLeft: false),
                ),
                const Positioned(
                  bottom: 14,
                  left: 14,
                  child: _CornerBracket(isTop: false, isLeft: true),
                ),
                const Positioned(
                  bottom: 14,
                  right: 14,
                  child: _CornerBracket(isTop: false, isLeft: false),
                ),

                // Subtle Scan Sweep
                AnimatedBuilder(
                  animation: _laserController,
                  builder: (context, child) {
                    final double travel = (targetHeight - 36).clamp(80.0, 400.0);
                    return Positioned(
                      top: 16 + _laserController.value * travel,
                      left: 22,
                      right: 22,
                      child: Container(
                        height: 1.6,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.65),
                              SakuTheme.cyberCyan.withValues(alpha: 0.85),
                              Colors.white.withValues(alpha: 0.65),
                              Colors.transparent,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: SakuTheme.cyberCyan.withValues(alpha: 0.30),
                              blurRadius: 6,
                              spreadRadius: 0.5,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Inline Feedback Pill (hanya muncul jika gagal membaca gambar)
                if (_scanFeedbackMessage != null)
                  Positioned(
                    bottom: 14,
                    left: 14,
                    right: 14,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED).withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SakuTheme.radiantAmber.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _scanFeedbackMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF9A3412),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),

                if (_focusPointNormalized != null)
                  Positioned(
                    left: (_focusPointNormalized!.dx * boxWidth - 24)
                        .clamp(12.0, (boxWidth - 60.0).clamp(12.0, boxWidth)),
                    top: (_focusPointNormalized!.dy * targetHeight - 24)
                        .clamp(12.0, (targetHeight - 60.0).clamp(12.0, targetHeight)),
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SakuTheme.cyberCyan.withValues(alpha: 0.92),
                            width: 1.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: SakuTheme.cyberCyan.withValues(alpha: 0.28),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (_showShutterFlash)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  // ── RESULT TICKET PLATTER (APPLE WHITE CERAMIC + EDITABLE NOMINAL + RINCIAN NOTA) ──
  Widget _buildVisionResultTicket(BuildContext context) {
    final res = _activeResult!;
    final currentAmount = _parseEditedAmount();
    final needsNominal = currentAmount <= 0;
    final activeSourceLabel = _selectedWallet != null
        ? _selectedWallet!.name.split('(').first.trim()
        : res.source;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header Row: Merchant (Editable) & Badge
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: needsNominal
                            ? SakuTheme.radiantAmber
                            : SakuTheme.neonGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        needsNominal
                            ? CupertinoIcons.pencil
                            : (res.isQrScan
                                ? CupertinoIcons.qrcode
                                : CupertinoIcons.checkmark_alt),
                        color: Colors.white,
                        size: 13,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CupertinoTextField(
                        controller: _merchantController,
                        textCapitalization: TextCapitalization.words,
                        clearButtonMode: OverlayVisibilityMode.editing,
                        placeholder: "Nama toko / merchant",
                        placeholderStyle: TextStyle(
                          color: SakuTheme.lightTextSecondary.withValues(alpha: 0.50),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        style: const TextStyle(
                          color: SakuTheme.lightTextPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                        decoration: null,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 145),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: SakuTheme.electricBlue.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "${res.category} • $activeSourceLabel",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuTheme.electricBlue,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Big Nominal Input (Auto-terisi bila terbaca, editable bila statis/kurang pas)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: widget.embeddedInMorph
                        ? Colors.white.withValues(alpha: 0.44)
                        : SakuTheme.lightBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _amountErrorHint != null
                          ? SakuTheme.crimsonRed
                          : (needsNominal
                              ? SakuTheme.electricBlue
                              : (widget.embeddedInMorph
                                  ? Colors.white.withValues(alpha: 0.60)
                                  : SakuTheme.lightCardBorder)),
                      width: needsNominal ? 1.4 : 0.9,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        "Rp ",
                        style: TextStyle(
                          color: needsNominal
                              ? SakuTheme.lightTextSecondary
                              : SakuTheme.lightTextPrimary,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                      Expanded(
                        child: CupertinoTextField(
                          controller: _amountController,
                          focusNode: _amountFocusNode,
                          keyboardType: TextInputType.number,
                          inputFormatters: [RupiahInputFormatter()],
                          onChanged: (_) {
                            setState(() {
                              _amountErrorHint = null;
                            });
                          },
                          placeholder: "0",
                          placeholderStyle: TextStyle(
                            color: SakuTheme.lightTextSecondary.withValues(alpha: 0.40),
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                          ),
                          style: const TextStyle(
                            color: SakuTheme.lightTextPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          decoration: null,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      if (_amountController.text.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            _amountController.clear();
                            setState(() => _amountErrorHint = null);
                            _amountFocusNode.requestFocus();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              CupertinoIcons.clear_circled_solid,
                              color: SakuTheme.lightTextSecondary.withValues(alpha: 0.55),
                              size: 18,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _amountErrorHint ??
                      (needsNominal
                          ? "Nominal belum ada di QR/struk — ketik nominal atau koreksi nama"
                          : (res.isQrScan
                              ? "Nominal dari QRIS • Tap angka/nama bila ingin ubah"
                              : "Total Terdeteksi ${_formatRp(res.amount)} • Tap bila ingin koreksi")),
                  style: TextStyle(
                    color: _amountErrorHint != null
                        ? SakuTheme.crimsonRed
                        : (needsNominal
                            ? const Color(0xFFB45309)
                            : SakuTheme.lightTextSecondary),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                if (widget.wallets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildWalletQuickSelector(),
                ],

                if (_selectedWallet != null ||
                    (res.paidAmount != null && res.paidAmount! > 0)) ...[
                  const SizedBox(height: 10),
                  _buildReceiptNotaBreakdown(res, currentAmount),
                ],

                if (res.detectedItems.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: res.detectedItems.take(3).map((item) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: widget.embeddedInMorph
                              ? Colors.white.withValues(alpha: 0.36)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 16),

                // Dual Action: Pindai Ulang & Gunakan Transaksi
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: BouncyTouchWrapper(
                        scaleFactor: 0.94,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          HapticFeedback.selectionClick();
                          setState(() {
                            _activeResult = null;
                            _selectedWallet = null;
                            _amountErrorHint = null;
                          });
                          unawaited(_startQrStreamIfReady());
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: widget.embeddedInMorph
                                ? Colors.white.withValues(alpha: 0.40)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(16),
                            border: widget.embeddedInMorph
                                ? Border.all(
                                    color: Colors.white.withValues(alpha: 0.58),
                                    width: 0.8,
                                  )
                                : null,
                          ),
                          child: const Center(
                            child: Text(
                              "Pindai Ulang",
                              style: TextStyle(
                                color: Color(0xFF334155),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: BouncyTouchWrapper(
                        scaleFactor: 0.96,
                        onTap: _confirmAndUseResult,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: needsNominal
                                  ? [const Color(0xFF0A84FF), const Color(0xFF0062E3)]
                                  : [const Color(0xFF34C759), const Color(0xFF248A3D)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: (needsNominal
                                        ? SakuTheme.electricBlue
                                        : SakuTheme.neonGreen)
                                    .withValues(alpha: 0.30),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  needsNominal
                                      ? CupertinoIcons.pencil_circle
                                      : CupertinoIcons.checkmark_alt,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  needsNominal ? "Isi Nominal" : "Gunakan Transaksi",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
  }

  Widget _buildWalletQuickSelector() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {},
      onHorizontalDragUpdate: (_) {},
      onHorizontalDragEnd: (_) {},
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          itemCount: widget.wallets.length,
          separatorBuilder: (_, _) => const SizedBox(width: 7),
          itemBuilder: (context, index) {
          final w = widget.wallets[index];
          final isSelected = _selectedWallet?.id == w.id;
          final baseName = w.name.split('(').first.trim();
          final hasSameName = widget.wallets.where((x) => x.name == w.name).length > 1;
          final cleanAcc = w.maskedAccountNo.replaceAll('•', '').trim();
          final shortName = hasSameName && cleanAcc.isNotEmpty
              ? '$baseName · $cleanAcc'
              : baseName;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedWallet = w);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? w.color.withValues(alpha: 0.14)
                    : (widget.embeddedInMorph
                        ? Colors.white.withValues(alpha: 0.36)
                        : const Color(0xFFF1F5F9)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? w.color
                      : (widget.embeddedInMorph
                          ? Colors.white.withValues(alpha: 0.56)
                          : SakuTheme.lightCardBorder),
                  width: isSelected ? 1.2 : 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BankLogoBadge(
                    bankKey: w.sourceKey,
                    name: w.name,
                    color: w.color,
                    size: 18,
                    borderRadius: 5,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    shortName,
                    style: TextStyle(
                      color: isSelected ? w.color : const Color(0xFF334155),
                      fontSize: 11.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      ),
    );
  }

  /// Keterangan Khas Nota: Uang Awal -> (- Keluar) -> Sisa
  Widget _buildReceiptNotaBreakdown(ParsedReceiptResult res, double currentAmount) {
    final wallet = _selectedWallet;
    final hasWallet = wallet != null;
    final hasPaperTender = res.paidAmount != null && res.paidAmount! > 0;

    final double baseMoney = hasWallet
        ? wallet.calculateBalance(
            widget.transactions,
            allWallets: widget.wallets,
          )
        : (res.paidAmount ?? 0.0);
    final double remainingMoney = baseMoney - currentAmount;
    final bool isDeficit = remainingMoney < 0;

    final String baseLabel = hasWallet
        ? "Uang ${wallet.name.split('(').first.trim()}"
        : "Uang Bayar (Nota)";
    final String remainingLabel = hasWallet ? "Sisa Uang" : "Sisa / Kembali";

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: widget.embeddedInMorph
            ? Colors.white.withValues(alpha: 0.44)
            : SakuTheme.lightBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.embeddedInMorph
              ? Colors.white.withValues(alpha: 0.58)
              : SakuTheme.lightCardBorder,
          width: 0.9,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildNotaRow(
            label: baseLabel,
            value: _formatRp(baseMoney),
            valueColor: SakuTheme.lightTextPrimary,
          ),
          const SizedBox(height: 4),
          _buildNotaRow(
            label: "Potongan Nota",
            value: currentAmount > 0 ? "- ${_formatRp(currentAmount)}" : "- Rp 0",
            valueColor: SakuTheme.crimsonRed,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 7),
            child: _DashedReceiptDivider(),
          ),
          _buildNotaRow(
            label: remainingLabel,
            value: isDeficit
                ? "- ${_formatRp(remainingMoney.abs())}"
                : _formatRp(remainingMoney),
            labelColor: SakuTheme.lightTextPrimary,
            valueColor: isDeficit
                ? SakuTheme.crimsonRed
                : const Color(0xFF248A3D),
            isBold: true,
          ),
          if (hasWallet && hasPaperTender) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                res.changeAmount != null && res.changeAmount! > 0
                    ? "Di struk: Bayar ${_formatRp(res.paidAmount!)} • Kembali ${_formatRp(res.changeAmount!)}"
                    : "Di struk: Bayar ${_formatRp(res.paidAmount!)}",
                style: const TextStyle(
                  color: SakuTheme.lightTextSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNotaRow({
    required String label,
    required String value,
    Color? labelColor,
    required Color valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: labelColor ?? SakuTheme.lightTextSecondary,
              fontSize: isBold ? 12.5 : 11.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: isBold ? 13 : 12,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Hairline corner guide ala iOS camera viewfinder
class _CornerBracket extends StatelessWidget {
  final bool isTop;
  final bool isLeft;

  const _CornerBracket({
    required this.isTop,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    const double length = 20.0;
    const double thickness = 2.2;
    final Color color = Colors.white.withValues(alpha: 0.80);

    return SizedBox(
      width: length,
      height: length,
      child: Stack(
        children: [
          Positioned(
            top: isTop ? 0 : null,
            bottom: !isTop ? 0 : null,
            left: 0,
            right: 0,
            child: Container(
              height: thickness,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(thickness / 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: isLeft ? 0 : null,
            right: !isLeft ? 0 : null,
            top: 0,
            bottom: 0,
            child: Container(
              width: thickness,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(thickness / 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Garis putus-putus tipis ala struk kasir
class _DashedReceiptDivider extends StatelessWidget {
  const _DashedReceiptDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 4.0;
        const dashSpace = 4.0;
        final dashCount = (constraints.constrainWidth() / (dashWidth + dashSpace)).floor().clamp(1, 200);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(dashCount, (_) {
            return const SizedBox(
              width: dashWidth,
              height: 0.9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFCBD5E1),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
