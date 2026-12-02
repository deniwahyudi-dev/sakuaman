import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import '../models/transaction.dart';
import '../services/promotion_manager.dart';
import '../services/preferences_service.dart';
import '../services/native_notification_service.dart';
import '../services/database_service.dart';
import '../services/transaction_storage.dart';
import '../services/auth_service.dart';
import '../services/wallet_storage.dart';
import '../services/biometric_service.dart';
import '../services/system_optimization_service.dart';
import '../models/wallet_account.dart';
import '../theme/saku_theme.dart';
import '../models/user.dart';
import '../widgets/ambient_mesh_background.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/receipt_scanner_sheet.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/saku_logo.dart';
import '../widgets/transaction_detail_sheet.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'ai_insights_screen.dart';
import 'profile_screen.dart';
import 'notification_listener_screen.dart';

enum _PlusMorphStage { idle, dock, income, expense, scanner }

class MainTabScreen extends StatefulWidget {
  final bool initialIsDark;
  final List<TransactionModel>? initialTransactions;
  final bool initialBiometricLocked;

  const MainTabScreen({
    super.key,
    this.initialIsDark = false,
    this.initialTransactions,
    this.initialBiometricLocked = false,
  });

  @override
  State<MainTabScreen> createState() => _MainTabScreenState();
}

class _MainTabScreenState extends State<MainTabScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _currentIndex = 0;
  late bool _isDark;
  _PlusMorphStage _plusStage = _PlusMorphStage.idle;
  bool get _isMorphOpen => _plusStage != _PlusMorphStage.idle;
  bool get _isMorphFormStage =>
      _plusStage == _PlusMorphStage.income ||
      _plusStage == _PlusMorphStage.expense ||
      _plusStage == _PlusMorphStage.scanner;
  bool _wideMorph = false;
  bool _tallMorph = false;
  bool _isClosingPlus = false;
  bool _closingFromForm = false;
  bool _dockOpenSettled = false;
  int _plusMorphToken = 0;
  int _orbResetEpoch = 0;
  DateTime _lastOrbGlyphSwapAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _scannerMorphSettled = false;
  bool get _isCollapsingPlus => _isClosingPlus && _wideMorph;

  // Hold-drag rubber-band & spring bounce state untuk panel '+' (selaras dengan Struk Singkat)
  Ticker? _plusDragTicker;
  Duration? _plusDragLastTick;
  double _plusDragOffsetX = 0.0;
  double _plusDragVelX = 0.0;
  double _plusRawPullX = 0.0;
  double _plusDragOffsetY = 0.0;
  double _plusDragVel = 0.0;
  double _plusRawPullY = 0.0;
  double _plusBloomProgress = 1.0;
  double _plusBloomVel = 0.0;
  bool _isPlusDragging = false;
  double _navExpandProgress = 0.0;
  double _navExpandVel = 0.0;
  double _navExpandTarget = 0.0;
  int _lastOrbTabIndex = 0;
  int? _tabFromIndex;
  double _pageAnimProgress = 1.0;
  double _pageAnimVel = 0.0;
  final ValueNotifier<int> _aiScanSignal = ValueNotifier<int>(0);
  double _aiSpinTurns = 0.0;
  static const double _undoSeconds = 4.0;
  TransactionModel? _pendingDeleteTx;
  String _lastUndoTitle = '';
  double _undoCountdown = 0.0;
  double _undoProgress = 0.0;
  double _undoVel = 0.0;
  double _undoTarget = 0.0;
  double _undoDragOffsetY = 0.0;
  double _undoDragVelY = 0.0;
  double _undoRawPullY = 0.0;
  double _undoBloomProgress = 1.0;
  double _undoBloomVel = 0.0;
  bool _isUndoInteracting = false;
  bool _undoDismissedByUndo = false;
  bool _isSearchOpen = false;
  bool _seedLeftSplit = false;
  bool _wideSearch = false;
  bool _hideRestTabBar = false;
  bool _leftMorphBusy = false;
  bool _rightMorphBusy = false;
  int _searchAnimToken = 0;
  String _historySearchQuery = '';
  final TextEditingController _historySearchController = TextEditingController();
  final FocusNode _historySearchFocusNode = FocusNode();
  bool _isBiometricLocked = false;
  bool _biometricOverlayMounted = false;
  bool _isBiometricChecking = false;
  bool _shouldRelockOnResume = false;
  DateTime? _lastBiometricUnlockedAt;

  void _ensurePlusDragTicking() {
    final ticker = _plusDragTicker ??= createTicker(_onPlusDragTick);
    if (!ticker.isActive) {
      _plusDragLastTick = null;
      ticker.start();
    }
  }

  void _onPlusDragTick(Duration elapsed) {
    final Duration prev = _plusDragLastTick ?? elapsed;
    final double dt =
        ((elapsed - prev).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _plusDragLastTick = elapsed;
    if (dt <= 0) return;

    bool busy = false;

    if (!_isPlusDragging &&
        (_plusDragOffsetX.abs() > 0.1 || _plusDragVelX.abs() > 0.5)) {
      final (double dx, double dvx) = liquidGlassSpringStep(
        x: _plusDragOffsetX,
        vel: _plusDragVelX,
        target: 0.0,
        dt: dt,
        stiffness: _isClosingPlus ? 240.0 : 220.0,
        damping: _isClosingPlus ? 28.0 : 14.5,
      );
      _plusDragOffsetX = dx;
      _plusDragVelX = dvx;
      busy = true;
    } else if (!_isPlusDragging) {
      _plusDragOffsetX = 0.0;
      _plusDragVelX = 0.0;
    }

    if (!_isPlusDragging &&
        (_plusDragOffsetY.abs() > 0.1 || _plusDragVel.abs() > 0.5)) {
      final (double dy, double dv) = liquidGlassSpringStep(
        x: _plusDragOffsetY,
        vel: _plusDragVel,
        target: 0.0,
        dt: dt,
        stiffness: _isClosingPlus ? 240.0 : 155.0,
        damping: _isClosingPlus ? 28.0 : 14.5,
      );
      _plusDragOffsetY = dy;
      _plusDragVel = dv;
      busy = true;
    } else if (!_isPlusDragging) {
      _plusDragOffsetY = 0.0;
      _plusDragVel = 0.0;
    }

    if ((_plusBloomProgress - 1.0).abs() > 0.0008 ||
        _plusBloomVel.abs() > 0.005) {
      final (double bw, double bwv) = liquidGlassSpringStep(
        x: _plusBloomProgress,
        vel: _plusBloomVel,
        target: 1.0,
        dt: dt,
        stiffness: 115.0,
        damping: 8.3,
      );
      _plusBloomProgress = bw;
      _plusBloomVel = bwv;
      busy = true;
    } else {
      _plusBloomProgress = 1.0;
      _plusBloomVel = 0.0;
    }

    if ((_navExpandProgress - _navExpandTarget).abs() > 0.001 ||
        _navExpandVel.abs() > 0.004) {
      final (double nx, double nv) = liquidGlassSpringStep(
        x: _navExpandProgress,
        vel: _navExpandVel,
        target: _navExpandTarget,
        dt: dt,
        stiffness: 108.0,
        damping: 14.2,
      );
      _navExpandProgress = nx;
      _navExpandVel = nv;
      busy = true;
    } else {
      _navExpandProgress = _navExpandTarget;
      _navExpandVel = 0.0;
    }

    if (_pendingDeleteTx != null && _undoTarget > 0.5 && !_isUndoInteracting) {
      _undoCountdown = (_undoCountdown - dt / _undoSeconds).clamp(0.0, 1.0);
      busy = true;
      if (_undoCountdown <= 0.0) {
        _commitPendingDelete();
      }
    }

    if ((_undoProgress - _undoTarget).abs() > 0.002 ||
        _undoVel.abs() > 0.005) {
      final double springStiffness = _undoTarget > 0.5
          ? 185.0
          : (_undoDismissedByUndo ? 340.0 : 220.0);
      final double springDamping = _undoTarget > 0.5
          ? 14.5
          : (_undoDismissedByUndo ? 26.0 : 23.0);
      final (double ux, double uv) = liquidGlassSpringStep(
        x: _undoProgress,
        vel: _undoVel,
        target: _undoTarget,
        dt: dt,
        stiffness: springStiffness,
        damping: springDamping,
      );
      _undoProgress = ux;
      _undoVel = uv;
      busy = true;
    } else {
      _undoProgress = _undoTarget;
      _undoVel = 0.0;
      if (_undoTarget == 0.0) {
        _undoDragOffsetY = 0.0;
        _undoDragVelY = 0.0;
        _undoRawPullY = 0.0;
        _undoDismissedByUndo = false;
      }
    }

    if ((_undoBloomProgress - 1.0).abs() > 0.002 ||
        _undoBloomVel.abs() > 0.005) {
      final (double bx, double bv) = liquidGlassSpringStep(
        x: _undoBloomProgress,
        vel: _undoBloomVel,
        target: 1.0,
        dt: dt,
        stiffness: 155.0,
        damping: 12.2,
      );
      _undoBloomProgress = bx;
      _undoBloomVel = bv;
      busy = true;
    } else {
      _undoBloomProgress = 1.0;
      _undoBloomVel = 0.0;
    }

    if (!_isUndoInteracting &&
        (_undoDragOffsetY.abs() > 0.1 || _undoDragVelY.abs() > 0.5)) {
      if (_undoTarget > 0.5) {
        // Kembali ke posisi diam dengan pegas lembut jika tarikan dilepas sebelum batas tutup
        final (double dy, double dvy) = liquidGlassSpringStep(
          x: _undoDragOffsetY,
          vel: _undoDragVelY,
          target: 0.0,
          dt: dt,
          stiffness: 250.0,
          damping: 17.5,
        );
        _undoDragOffsetY = dy;
        _undoDragVelY = dvy;
        busy = true;
      } else if (!_undoDismissedByUndo && _undoDragVelY.abs() > 0.5) {
        // Saat swipe-to-dismiss, biarkan inersia lanjut turun mulus tanpa lompat balik ke atas
        _undoDragOffsetY =
            (_undoDragOffsetY + _undoDragVelY * dt).clamp(-24.0, 96.0);
        _undoDragVelY *= math.exp(-8.0 * dt);
        busy = true;
      }
    } else if (!_isUndoInteracting && _undoTarget > 0.5) {
      _undoDragOffsetY = 0.0;
      _undoDragVelY = 0.0;
      _undoRawPullY = 0.0;
    }

    if (_tabFromIndex != null &&
        ((1.0 - _pageAnimProgress).abs() > 0.002 ||
            _pageAnimVel.abs() > 0.005)) {
      final (double px, double pv) = liquidGlassSpringStep(
        x: _pageAnimProgress,
        vel: _pageAnimVel,
        target: 1.0,
        dt: dt,
        stiffness: 230.0,
        damping: 31.0,
      );
      _pageAnimProgress = px;
      _pageAnimVel = pv;
      busy = true;
    } else {
      _pageAnimProgress = 1.0;
      _pageAnimVel = 0.0;
      _tabFromIndex = null;
    }

    if (!busy) {
      _plusDragTicker?.stop();
    }
    if (mounted) setState(() {});
  }

  void _applyTabSwitch(int index) {
    if (_currentIndex == index) return;
    _tabFromIndex = _currentIndex;
    _currentIndex = index;
    _pageAnimProgress = 0.0;
    _pageAnimVel = 0.0;
    _lastOrbGlyphSwapAt = DateTime.now();
    _syncNavExpandTarget(index);
    _ensurePlusDragTicking();
  }

  void _syncNavExpandTarget([int? targetIndex]) {
    final int resolved = targetIndex ?? _currentIndex;
    if (resolved != 3) {
      _lastOrbTabIndex = resolved;
    }
    final double nextTarget = resolved == 3 ? 1.0 : 0.0;
    _navExpandTarget = nextTarget;
    if ((_navExpandProgress - nextTarget).abs() > 0.001 ||
        _navExpandVel.abs() > 0.004) {
      _ensurePlusDragTicking();
    }
  }

  void _triggerAiOrbScan() {
    if (_currentIndex != 2) return;
    _plusBloomVel += 0.42;
    _ensurePlusDragTicking();
    setState(() {
      _aiSpinTurns += 1.0;
    });
    _aiScanSignal.value++;
  }

  void _resetPlusDragState() {
    _plusDragTicker?.stop();
    _plusDragOffsetX = 0.0;
    _plusDragVelX = 0.0;
    _plusRawPullX = 0.0;
    _plusDragOffsetY = 0.0;
    _plusDragVel = 0.0;
    _plusRawPullY = 0.0;
    _plusBloomProgress = 1.0;
    _plusBloomVel = 0.0;
    _isPlusDragging = false;
  }

  void _dismissAllPopovers() {
    HapticFeedback.selectionClick();
    if (_isMorphOpen || _wideMorph) {
      _setPlusStage(_PlusMorphStage.idle);
    }
    if (_isSearchOpen || _seedLeftSplit) {
      _toggleSearchMorph(false);
    }
  }

  void _togglePlusMorph([bool? open]) {
    final targetStage =
        (open ?? !_isMorphOpen) ? _PlusMorphStage.dock : _PlusMorphStage.idle;
    _setPlusStage(targetStage);
  }

  void _resetPlusMorphImmediately({bool bumpEpochIfActive = true}) {
    final bool hadActiveMorph =
        _isMorphOpen || _wideMorph || _tallMorph || _isClosingPlus;
    ++_plusMorphToken;
    _plusStage = _PlusMorphStage.idle;
    _wideMorph = false;
    _tallMorph = false;
    _isClosingPlus = false;
    _closingFromForm = false;
    _dockOpenSettled = false;
    _scannerMorphSettled = false;
    _resetPlusDragState();
    if (bumpEpochIfActive && hadActiveMorph) {
      ++_orbResetEpoch;
    }
  }

  void _setPlusStage(_PlusMorphStage stage) {
    if (_plusStage == stage &&
        (stage != _PlusMorphStage.idle ||
            (!_wideMorph && !_tallMorph && !_isClosingPlus))) {
      return;
    }

    final token = ++_plusMorphToken;
    if (stage == _PlusMorphStage.idle) {
      FocusScope.of(context).unfocus();
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.mediumImpact();
    }

    // Membuka dari tombol '+' idle: pakai 1-frame seed lebar (dan tinggi sesuai stage)
    // sebelum child berganti agar _srcPin terkunci di pojok kanan bawah.
    if (_plusStage == _PlusMorphStage.idle && stage != _PlusMorphStage.idle) {
      _commitPendingDelete(snapImmediately: true);
      final bool needTall = stage != _PlusMorphStage.dock;
      final bool glyphSwapActive =
          DateTime.now().difference(_lastOrbGlyphSwapAt).inMilliseconds < 650;
      final bool wasMidMorph =
          _wideMorph || _tallMorph || _isClosingPlus || glyphSwapActive;
      setState(() {
        if (_isSearchOpen || _seedLeftSplit) {
          ++_searchAnimToken;
          _isSearchOpen = false;
          _seedLeftSplit = false;
          _wideSearch = false;
          _hideRestTabBar = false;
          _leftMorphBusy = false;
          _rightMorphBusy = false;
          _historySearchFocusNode.unfocus();
        }
        _isClosingPlus = false;
        _closingFromForm = false;
        _dockOpenSettled = false;
        _scannerMorphSettled = false;
        _wideMorph = true;
        _tallMorph = needTall;
        if (wasMidMorph) {
          ++_orbResetEpoch;
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _plusMorphToken != token || !_wideMorph) return;
        setState(() {
          _plusStage = stage;
        });
      });
      return;
    }

    // Pembatalan di tengah 1-frame seed saat masih idle.
    if (_plusStage == _PlusMorphStage.idle && stage == _PlusMorphStage.idle) {
      setState(() {
        _isClosingPlus = false;
        _closingFromForm = false;
        _dockOpenSettled = false;
        _scannerMorphSettled = false;
        _wideMorph = false;
        _tallMorph = false;
      });
      return;
    }

    // Transisi Dock (164px) -> Form/Scanner (maxExpandedHeight):
    // 1-frame seed meninggikan slot dulu sementara child tetap Dock agar tidak melompat ke atas.
    if (_plusStage == _PlusMorphStage.dock &&
        stage != _PlusMorphStage.idle &&
        stage != _PlusMorphStage.dock &&
        !_tallMorph) {
      setState(() {
        _isClosingPlus = false;
        _closingFromForm = false;
        if (!_dockOpenSettled) {
          ++_orbResetEpoch;
        }
        _tallMorph = true;
        _scannerMorphSettled = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _plusMorphToken != token || !_tallMorph) return;
        setState(() {
          _plusStage = stage;
        });
      });
      return;
    }

    final bool wasFormStage = _isMorphFormStage;
    setState(() {
      _isClosingPlus = stage == _PlusMorphStage.idle;
      _closingFromForm = stage == _PlusMorphStage.idle && wasFormStage;
      _dockOpenSettled = false;
      _plusStage = stage;
      if (stage != _PlusMorphStage.scanner) {
        _scannerMorphSettled = false;
      }
      if (stage != _PlusMorphStage.idle) {
        _wideMorph = true;
        if (stage != _PlusMorphStage.dock) {
          _tallMorph = true;
        }
      }
    });
  }

  LiquidGlassMorphMotion _buildPlusMorphMotion() {
    if (_isCollapsingPlus) {
      final bool fromForm = _closingFromForm;
      return LiquidGlassMorphMotion.spring(
        duration: Duration(milliseconds: fromForm ? 700 : 580),
        bounce: fromForm ? 0.22 : 0.24,
        stretch: fromForm ? 0.14 : 0.18,
        anchor: Alignment.center,
        blended: true,
        advanced: LiquidGlassMorphAdvanced(
          leadBounce: 0.06,
          followDelay: fromForm ? 0.08 : 0.06,
          linger: 0.0,
          drainSpeed: 1.45,
          drainInward: 0.35,
          sourceFollows: true,
          neckRamp: 24,
          contentOutEnd: fromForm ? 0.30 : 0.32,
          contentInStart: fromForm ? 0.48 : 0.42,
          contentInEnd: fromForm ? 0.94 : 0.90,
          newScaleFrom: fromForm ? 0.78 : 0.82,
          oldScaleTo: fromForm ? 0.90 : 0.92,
          contentBlur: 0.0,
          thickenBlur: 0.0,
          thickenRefraction: 0.0,
        ),
      );
    }

    return LiquidGlassMorphMotion.fluid.copyWith(
      stiffness: _isMorphFormStage ? 165 : 150,
      damping: _isMorphFormStage ? 18.2 : 17.5,
      stretch: _isMorphFormStage ? 0.24 : 0.30,
      advanced: LiquidGlassMorphAdvanced(
        leadBounce: _isMorphFormStage ? 0.08 : 0.10,
        followDelay: 0.02,
        linger: _isMorphOpen ? 0.12 : 0.0,
        drainSpeed: 1.45,
        drainInward: 0.35,
        sourceFollows: !_isMorphOpen,
        neckRamp: 24,
        contentOutEnd: 0.38,
        contentInStart: 0.30,
        contentInEnd: 0.80,
        newScaleFrom: 0.90,
        oldScaleTo: 0.92,
        contentBlur: 0.0,
        thickenBlur: 0.0,
        thickenRefraction: 0.0,
      ),
    );
  }

  LiquidGlassMorphMotion _buildAppleSplitMotion({
    required bool growing,
    required bool opening,
  }) {
    final int ms = opening ? 400 : 340;
    final double bounce = opening ? 0.10 : 0.06;
    final double delay = growing ? (opening ? 0.015 : 0.012) : 0.0;
    return LiquidGlassMorphMotion.spring(
      duration: Duration(milliseconds: ms),
      bounce: bounce,
      stretch: growing ? (opening ? 0.28 : 0.26) : 0.22,
      anchor: Alignment.center,
      blended: true,
      advanced: LiquidGlassMorphAdvanced(
        leadBounce: 0.0,
        followDelay: delay,
        seedScale: growing ? 0.92 : 0.96,
        linger: 0.0,
        drainSpeed: growing ? 1.90 : 2.30,
        drainInward: 0.40,
        // sourceFollows: true agar blob asal mengalir menyatu ke tujuan tanpa menyisakan ekor lambat >1 detik
        sourceFollows: true,
        neckRamp: 24,
        contentOutEnd: opening ? 0.26 : 0.22,
        contentInStart: opening ? 0.18 : 0.14,
        contentInEnd: opening ? 0.66 : 0.58,
        newScaleFrom: 0.92,
        oldScaleTo: 0.92,
        contentBlur: 0.0,
        thickenBlur: 0.0,
        thickenRefraction: 0.0,
      ),
    );
  }

  void _handleLeftSearchMorphEnd() {
    if (!_leftMorphBusy && (_isSearchOpen || !_seedLeftSplit)) return;
    _leftMorphBusy = false;
    _maybeFinishSearchClose();
  }

  void _handleRightSearchMorphEnd() {
    final bool shouldResetSlot = !_isMorphOpen &&
        (_wideMorph || _tallMorph || _isClosingPlus || _closingFromForm);
    final bool clearWideSearch =
        !_isSearchOpen && !_isMorphOpen && _wideSearch;
    final bool settleDock =
        _plusStage == _PlusMorphStage.dock && !_dockOpenSettled;
    final bool settleScanner =
        _plusStage == _PlusMorphStage.scanner && !_scannerMorphSettled;
    if (shouldResetSlot || clearWideSearch || settleDock || settleScanner) {
      setState(() {
        if (shouldResetSlot) {
          _wideMorph = false;
          _tallMorph = false;
          _isClosingPlus = false;
          _closingFromForm = false;
          _dockOpenSettled = false;
        }
        if (clearWideSearch) _wideSearch = false;
        if (settleDock) _dockOpenSettled = true;
        if (settleScanner) _scannerMorphSettled = true;
      });
    }
    if (!_rightMorphBusy && (_isSearchOpen || !_seedLeftSplit)) return;
    _rightMorphBusy = false;
    _maybeFinishSearchClose();
  }

  void _maybeFinishSearchClose() {
    if (!_isSearchOpen &&
        (_seedLeftSplit || _wideSearch) &&
        !_leftMorphBusy &&
        !_rightMorphBusy) {
      // Swap atomik 1 frame: matikan Left LiquidGlassMorph & nyalakan
      // LiquidGlassTabBar bersamaan agar tidak ada double-refraction glitch.
      setState(() {
        _hideRestTabBar = false;
        _seedLeftSplit = false;
        _wideSearch = false;
      });
    }
  }

  void _handleExpandedSplitTabTap(int index) {
    if (_isSearchOpen || !_seedLeftSplit) return;
    HapticFeedback.lightImpact();
    ++_searchAnimToken;
    setState(() {
      _applyTabSwitch(index);
      _isSearchOpen = false;
      _seedLeftSplit = false;
      _wideSearch = false;
      _hideRestTabBar = false;
      _leftMorphBusy = false;
      _rightMorphBusy = false;
    });
  }

  void _toggleSearchMorph([bool? open]) {
    final target = open ?? !_isSearchOpen;
    if (target && _isSearchOpen) return;
    if (!target && !_isSearchOpen && !_seedLeftSplit) return;
    final token = ++_searchAnimToken;
    if (target) {
      HapticFeedback.mediumImpact();
      if (!_seedLeftSplit) {
        // Frame 0: seed Left LiquidGlassMorph (Opacity=0) dan geser box kanan ke
        // searchPillWidth sambil diam agar _srcPin tepat saat frame berikutnya mulai.
        setState(() {
          if (_isMorphOpen || _wideMorph || _tallMorph || _isClosingPlus) {
            _resetPlusMorphImmediately();
          }
          _seedLeftSplit = true;
          _wideSearch = true;
          _isSearchOpen = false;
          _hideRestTabBar = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _searchAnimToken != token || !_seedLeftSplit) return;
          setState(() {
            _isSearchOpen = true;
            _hideRestTabBar = true;
            _leftMorphBusy = true;
            _rightMorphBusy = true;
          });
        });
      } else {
        setState(() {
          if (_isMorphOpen || _wideMorph || _tallMorph || _isClosingPlus) {
            _resetPlusMorphImmediately();
          }
          _isSearchOpen = true;
          _wideSearch = true;
          _hideRestTabBar = true;
          _leftMorphBusy = true;
          _rightMorphBusy = true;
        });
      }
    } else if (!_isSearchOpen && _seedLeftSplit) {
      // Batal di tengah 1-frame seed
      HapticFeedback.lightImpact();
      setState(() {
        _seedLeftSplit = false;
        _wideSearch = false;
        _hideRestTabBar = false;
        _leftMorphBusy = false;
        _rightMorphBusy = false;
      });
    } else {
      HapticFeedback.lightImpact();
      _historySearchFocusNode.unfocus();
      setState(() {
        _isSearchOpen = false;
        _leftMorphBusy = true;
        _rightMorphBusy = true;
        _historySearchController.clear();
        _historySearchQuery = '';
      });
    }
  }

  // Transactions from Database
  List<TransactionModel> _transactions = [];
  List<WalletAccount> _wallets = WalletAccount.defaultWallets;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _isDark = false;
    ProMotionManager.instance.initialize();
    if (widget.initialTransactions != null) {
      _transactions = List<TransactionModel>.from(widget.initialTransactions!);
      if (widget.initialBiometricLocked) {
        _isBiometricLocked = true;
        _biometricOverlayMounted = true;
      }
    } else {
      if (widget.initialBiometricLocked) {
        // Kunci buram langsung di frame-0 setelah Splash agar saldo tidak sempat berkedip
        _isBiometricLocked = true;
        _biometricOverlayMounted = true;
      }
      WidgetsBinding.instance.addObserver(this);
      _initSystemPrivacy();
      _loadTransactions();
      _initGlobalNotificationListener();
      if (widget.initialBiometricLocked) {
        Future.delayed(const Duration(milliseconds: 420), () {
          if (mounted) {
            _checkBiometricLock();
          }
        });
      } else {
        _checkBiometricLock();
      }
    }
  }

  Future<void> _initSystemPrivacy() async {
    final screenPrivacy = await PreferencesService.isScreenPrivacyEnabled();
    await SystemOptimizationService.setScreenPrivacy(screenPrivacy);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.initialTransactions != null) return;
    if (state == AppLifecycleState.paused) {
      _lockOnBackgroundIfEnabled();
    } else if (state == AppLifecycleState.resumed) {
      _initGlobalNotificationListener();
      if (_shouldRelockOnResume && !_isBiometricChecking) {
        final recentlyUnlocked = _lastBiometricUnlockedAt != null &&
            DateTime.now().difference(_lastBiometricUnlockedAt!) <
                const Duration(milliseconds: 1200);
        _shouldRelockOnResume = false;
        if (!recentlyUnlocked) {
          _checkBiometricLock();
        }
      }
    }
  }

  Future<void> _lockOnBackgroundIfEnabled() async {
    if (_isBiometricChecking) return;
    final enabled = await PreferencesService.isBiometricEnabled();
    if (enabled && mounted) {
      _shouldRelockOnResume = true;
      setState(() {
        _isBiometricLocked = true;
        _biometricOverlayMounted = true;
      });
    }
  }

  Future<void> _checkBiometricLock() async {
    if (_isBiometricChecking) return;
    final enabled = await PreferencesService.isBiometricEnabled();
    if (!mounted) return;
    if (!enabled) {
      if (_isBiometricLocked) {
        setState(() => _isBiometricLocked = false);
      }
      return;
    }

    _isBiometricChecking = true;
    setState(() {
      _isBiometricLocked = true;
      _biometricOverlayMounted = true;
    });

    final authenticated = await BiometricService.instance.authenticate(
      reason: 'Buka SakuAman — verifikasi identitas Anda',
    );
    _isBiometricChecking = false;

    if (!mounted) return;
    if (authenticated) {
      _shouldRelockOnResume = false;
      _lastBiometricUnlockedAt = DateTime.now();
      setState(() => _isBiometricLocked = false);
    } else {
      // Tetap kunci overlay agar saldo terlindungi; user bisa ketuk Buka Kunci lagi
      setState(() {
        _isBiometricLocked = true;
        _biometricOverlayMounted = true;
      });
    }
  }

  Future<void> _loadTransactions() async {
    final user = await AuthService.instance.ensureLocalUser();
    if (!mounted) return;
    setState(() => _currentUser = user);
    List<TransactionModel> txs = const [];
    try {
      await _migrateIfNeeded(user.id);
      txs = await DatabaseService.instance.getAllTransactions(user.id);
    } on StateError catch (_) {
      // Abaikan jika sqflite databaseFactory belum aktif di lingkungan widget test
    }
    final wallets = await WalletStorage.load(user.id);
    if (mounted) {
      setState(() {
        _transactions = txs;
        _wallets = wallets;
      });
    }
  }

  Future<void> _refreshWallets() async {
    final loaded = await WalletStorage.load(_currentUser?.id);
    if (mounted) {
      setState(() => _wallets = loaded);
    }
  }

  Future<void> _migrateIfNeeded(String userId) async {
    final migrated = await PreferencesService.isMigrated();
    if (!migrated) {
      final oldTxs = await TransactionStorage.loadTransactions();
      if (oldTxs.isNotEmpty) {
        // Assign user_id to transactions before inserting
        final txsToMigrate = oldTxs.map((tx) => TransactionModel(
          id: tx.id,
          title: tx.title,
          amount: tx.amount,
          type: tx.type,
          category: tx.category,
          date: tx.date,
          source: tx.source,
          note: tx.note,
          userId: userId,
        )).toList();
        await DatabaseService.instance.insertAll(txsToMigrate);
      }
      await PreferencesService.setMigrated(true);
    }
  }

  void _initGlobalNotificationListener() async {
    try {
      final autoEnabled = await PreferencesService.isAutoNotifEnabled();
      final isGranted = await NotificationListenerService.isPermissionGranted();
      if (autoEnabled && isGranted) {
        await NativeNotificationService().initialize(
          onTransactionDetected: (tx) {
            if (mounted) {
              final resolvedSource = WalletAccount.resolveMatchingWalletSource(
                tx.source,
                _wallets,
              );
              final routedTx = resolvedSource == tx.source
                  ? tx
                  : TransactionModel(
                      id: tx.id,
                      title: tx.title,
                      amount: tx.amount,
                      type: tx.type,
                      category: tx.category,
                      date: tx.date,
                      source: resolvedSource,
                      note: tx.note,
                      userId: tx.userId,
                    );
              _addTransaction(routedTx);
            }
          },
        );
        NativeNotificationService().startListening();
      } else {
        NativeNotificationService().stopListening();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    if (widget.initialTransactions == null) {
      WidgetsBinding.instance.removeObserver(this);
    }
    final pending = _pendingDeleteTx;
    _pendingDeleteTx = null;
    if (pending != null && widget.initialTransactions == null) {
      DatabaseService.instance
          .deleteTransaction(pending.id)
          .then<void>((_) {}, onError: (_) {});
    }
    _plusDragTicker?.dispose();
    _aiScanSignal.dispose();
    _historySearchController.dispose();
    _historySearchFocusNode.dispose();
    ProMotionManager.instance.dispose();
    super.dispose();
  }

  List<TransactionModel> get _visibleTransactions {
    final pending = _pendingDeleteTx;
    if (pending == null) return _transactions;
    return _transactions.where((tx) => tx.id != pending.id).toList();
  }

  void _commitPendingDelete({
    bool snapImmediately = false,
    double exitDragVelY = 0.0,
  }) {
    final txToCommit = _pendingDeleteTx;
    if (txToCommit == null) {
      if (snapImmediately) {
        _undoTarget = 0.0;
        _undoProgress = 0.0;
        _undoVel = 0.0;
        _undoDragOffsetY = 0.0;
        _undoDragVelY = 0.0;
        _undoRawPullY = 0.0;
        _undoBloomProgress = 1.0;
        _undoBloomVel = 0.0;
        _undoDismissedByUndo = false;
      }
      return;
    }
    _pendingDeleteTx = null;
    _transactions.removeWhere((tx) => tx.id == txToCommit.id);
    _undoTarget = 0.0;
    _undoCountdown = 0.0;
    _undoDismissedByUndo = false;
    _undoRawPullY = 0.0;
    if (snapImmediately) {
      _undoProgress = 0.0;
      _undoVel = 0.0;
      _undoDragOffsetY = 0.0;
      _undoDragVelY = 0.0;
      _undoBloomProgress = 1.0;
      _undoBloomVel = 0.0;
    } else {
      _undoDragVelY = exitDragVelY;
      _ensurePlusDragTicking();
    }
    if (widget.initialTransactions == null) {
      DatabaseService.instance
          .deleteTransaction(txToCommit.id)
          .then<void>((_) {}, onError: (_) {});
    }
  }

  void _undoDelete() {
    if (_pendingDeleteTx == null) return;
    HapticFeedback.lightImpact();
    setState(() {
      _pendingDeleteTx = null;
      _undoTarget = 0.0;
      _undoCountdown = 0.0;
      _undoDismissedByUndo = true;
      _isUndoInteracting = false;
      _undoDragVelY = 0.0;
      _undoRawPullY = 0.0;
      _undoBloomVel = 0.55;
    });
    _ensurePlusDragTicking();
  }

  void _addTransaction(TransactionModel tx) async {
    final newTx = TransactionModel(
      id: tx.id,
      title: tx.title,
      amount: tx.amount,
      type: tx.type,
      category: tx.category,
      date: tx.date,
      source: tx.source,
      note: tx.note,
      userId: _currentUser?.id ?? 'local_user',
    );
    if (widget.initialTransactions != null) {
      if (mounted) {
        setState(() {
          _transactions.insert(0, newTx);
        });
      }
      return;
    }
    await DatabaseService.instance.insertTransaction(newTx);
    await _loadTransactions();
  }

  void _deleteTransaction(String id) {
    final idx = _transactions.indexWhere((tx) => tx.id == id);
    if (idx == -1) return;
    final targetTx = _transactions[idx];
    setState(() {
      _commitPendingDelete(snapImmediately: true);
      _pendingDeleteTx = targetTx;
      _lastUndoTitle = targetTx.title.trim().isEmpty
          ? 'Transaksi'
          : targetTx.title.trim();
      _undoCountdown = 1.0;
      _undoTarget = 1.0;
      _undoProgress = 0.0;
      _undoVel = 0.0;
      _undoDragOffsetY = 0.0;
      _undoDragVelY = 0.0;
      _undoRawPullY = 0.0;
      _undoBloomProgress = 0.80;
      _undoBloomVel = 0.0;
      _isUndoInteracting = false;
      _undoDismissedByUndo = false;
    });
    _ensurePlusDragTicking();
  }

  void _toggleTheme() {
    // Light Mode Only: pastikan selalu kembali ke clean terang
    if (_isDark) {
      setState(() => _isDark = false);
      PreferencesService.setDarkMode(false);
    }
  }

  void _openAddSheet({TransactionType initialType = TransactionType.expense}) {
    _setPlusStage(
      initialType == TransactionType.income
          ? _PlusMorphStage.income
          : _PlusMorphStage.expense,
    );
  }

  void _openReceiptScanner() {
    _setPlusStage(_PlusMorphStage.scanner);
  }

  void _openAutoNotif() {
    _dismissAllPopovers();
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (ctx) => NotificationListenerScreen(
          onTransactionDetected: _addTransaction,
          isDark: _isDark,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleTransactions = _visibleTransactions;
    final screens = [
      DashboardScreen(
        key: const PageStorageKey('dashboard_screen'),
        transactions: visibleTransactions,
        wallets: _wallets,
        userId: _currentUser?.id,
        userName: _currentUser?.name,
        onWalletsChanged: _refreshWallets,
        onAddTransaction: _addTransaction,
        onDeleteTransaction: _deleteTransaction,
        isDark: _isDark,
        onToggleTheme: _toggleTheme,
        onOpenAutoNotif: _openAutoNotif,
        onNavigateToHistory: () {
          setState(() {
            _resetPlusMorphImmediately();
            _applyTabSwitch(1);
          });
        },
      ),
      HistoryScreen(
        key: const PageStorageKey('history_screen'),
        transactions: visibleTransactions,
        onDeleteTransaction: _deleteTransaction,
        isDark: _isDark,
        searchQuery: _historySearchQuery,
      ),
      AIInsightsScreen(
        key: const PageStorageKey('insights_screen'),
        transactions: visibleTransactions,
        isDark: _isDark,
        scanSignal: _aiScanSignal,
      ),
      ProfileScreen(
        key: const PageStorageKey('profile_screen'),
        isDark: _isDark,
        transactions: visibleTransactions,
        wallets: _wallets,
        userId: _currentUser?.id,
        userName: _currentUser?.name,
        userEmail: _currentUser?.email,
        onUserNameChanged: (newName) {
          final existing = _currentUser;
          if (existing != null && mounted) {
            setState(() {
              _currentUser = UserModel(
                id: existing.id,
                name: newName,
                email: existing.email,
                password: existing.password,
                createdAt: existing.createdAt,
              );
            });
          }
        },
        onWalletsChanged: _refreshWallets,
        onToggleTheme: _toggleTheme,
        onOpenAutoNotif: _openAutoNotif,
      ),
    ];

    // Preset kaca Apple iOS 26 Light Mode (blur seragam 2.5 & refraksi ringan agar bebas smear tepi gelap di LiquidGlassBlender)
    const LiquidGlassStyle cleanMorphBarStyle = LiquidGlassStyle(
      shape: LiquidGlassShape(
        cornerStyle: LiquidGlassCornerStyle.continuousRoundedRectangle,
        cornerRadius: 100,
      ),
      specular: LiquidGlassLight.specular(
        thickness: 3.5,
        sharpness: 0.55,
        intensity: 1.15,
        color: Colors.white,
      ),
      glow: LiquidGlassLight.glow(
        thickness: 1.6,
        spread: 0.7,
        intensity: 0.35,
        color: Color(0xFFCBD5E1),
      ),
      color: Color(0xCCFFFFFF),
      saturation: 1.25,
      blur: 2.5,
      refractionIndex: 1.05,
      refractionWidth: 8.0,
      dispersion: 0.0,
    );
    final LiquidGlassStyle cleanTabBarStyle = cleanMorphBarStyle.copyWith(
      color: const Color(0xBAFFFFFF),
      blur: 2.5,
      shadow: const LiquidGlassShadow(
        blur: 14.0,
        opacity: 0.08,
        color: Color(0xFF334155),
        offset: Offset(0, 4),
        insideGlass: false,
      ),
    );

    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    const double sideMargin = 16.0;
    final double bottomMargin = bottomInset > 0 ? 4.0 : sideMargin;
    final double bottomOffset = bottomMargin + bottomInset;
    const double plusSize = 66.0;
    const double gap = 12.0;
    final double navBarWidth = (screenWidth - (sideMargin * 2) - plusSize - gap)
        .clamp(248.0, 360.0);
    final double dockFullWidth = screenWidth - (sideMargin * 2);
    final double animatedNavBarWidth =
        (navBarWidth + (dockFullWidth - navBarWidth) * _navExpandProgress)
            .clamp(navBarWidth * 0.90, dockFullWidth + 6.0);
    final double searchPillWidth = dockFullWidth - plusSize - gap;
    const double dockHeight = 172.0;
    final bool showSplitSearchChrome = _isSearchOpen || _wideSearch;
    final bool keepSplitKeyboardLift = showSplitSearchChrome || _seedLeftSplit;
    final bool anyOverlayOpen = _isMorphOpen || _isSearchOpen;
    final double rawOrbPresence = 1.0 - (_navExpandProgress / 0.62);
    final double orbAlpha =
        (showSplitSearchChrome || _isMorphOpen || _wideMorph)
            ? 1.0
            : rawOrbPresence.clamp(0.0, 1.0);
    final double orbScale =
        (showSplitSearchChrome || _isMorphOpen || _wideMorph)
            ? 1.0
            : (rawOrbPresence <= 1.0
                ? (0.58 + 0.42 * Curves.easeOut.transform(orbAlpha))
                : (1.0 + (rawOrbPresence - 1.0) * 0.38).clamp(1.0, 1.05));
    final double orbSlideX = (1.0 - orbAlpha) * 18.0;
    final bool showRightOrb =
        orbAlpha > 0.002 || _isMorphOpen || _wideMorph || showSplitSearchChrome;
    final bool showRestingNavShadows = !anyOverlayOpen &&
        !_wideMorph &&
        !_wideSearch &&
        !_seedLeftSplit &&
        !_hideRestTabBar;
    final textColor = _isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor = _isDark
        ? Colors.white.withValues(alpha: 0.68)
        : const Color(0xFF475569);

    final bool isPageTransitioning = _tabFromIndex != null &&
        _tabFromIndex != _currentIndex &&
        ((1.0 - _pageAnimProgress).abs() > 0.002 ||
            _pageAnimVel.abs() > 0.005);

    final Widget scaffoldBody = Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => ProMotionManager.instance.reportInteraction(),
          onPointerMove: (_) => ProMotionManager.instance.reportInteraction(),
          child: AmbientMeshBackground(
            isDark: _isDark,
            paused: anyOverlayOpen,
            child: RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (int i = 0; i < screens.length; i++)
                    () {
                      final bool isCurrent = i == _currentIndex;
                      final bool isOutgoing =
                          isPageTransitioning && i == _tabFromIndex;
                      final bool visible = isCurrent || isOutgoing;

                      double pageOpacity = 1.0;
                      double pageScale = 1.0;
                      double blurSigma = 0.0;

                      if (isPageTransitioning && visible) {
                        final double t = _pageAnimProgress.clamp(0.0, 1.0);
                        if (isCurrent) {
                          final double enterT =
                              ((t - 0.10) / 0.90).clamp(0.0, 1.0);
                          final double eased =
                              Curves.easeOutCubic.transform(enterT);
                          pageScale = 0.972 + 0.028 * eased;
                          pageOpacity = Curves.easeOutCubic.transform(
                            (t / 0.62).clamp(0.0, 1.0),
                          );
                          blurSigma = (1.0 - eased) * 10.0;
                        } else {
                          final double exitT = (t / 0.42).clamp(0.0, 1.0);
                          final double eased =
                              Curves.easeOutCubic.transform(exitT);
                          pageScale = 1.0 - 0.018 * eased;
                          pageOpacity = (1.0 - eased).clamp(0.0, 1.0);
                          blurSigma =
                              Curves.easeInQuad.transform(exitT) * 7.5;
                        }
                      }

                      Widget pageContent = KeyedSubtree(
                        key: ValueKey<int>(i),
                        child: screens[i],
                      );
                      if (isPageTransitioning && visible && blurSigma > 0.25) {
                        pageContent = ImageFiltered(
                          key: ValueKey<String>('tab_focus_blur_$i'),
                          imageFilter: ui.ImageFilter.blur(
                            sigmaX: blurSigma,
                            sigmaY: blurSigma,
                            tileMode: ui.TileMode.clamp,
                          ),
                          child: pageContent,
                        );
                      }

                      return Offstage(
                        offstage: !visible,
                        child: TickerMode(
                          enabled: visible,
                          child: IgnorePointer(
                            ignoring: !isCurrent,
                            child: Opacity(
                              opacity: pageOpacity,
                              child: Transform.scale(
                                scale: pageScale,
                                alignment: Alignment.center,
                                child: pageContent,
                              ),
                            ),
                          ),
                        ),
                      );
                    }(),
                ],
              ),
            ),
          ),
        ),
        // ── BOTTOM SCROLL EDGE (blur: 0 = murni gradasi tint sejuk tanpa BackdropFilter/dstIn hitam agar navbar & Search pop bersih) ──
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: bottomOffset + plusSize + 10.0,
          child: IgnorePointer(
            child: LiquidGlassScrollEdge(
              edge: LiquidGlassEdge.bottom,
              style: LiquidGlassScrollEdgeStyle.soft,
              blur: 0.0,
              curve: Curves.easeOutCubic,
              color: _isDark
                  ? const Color(0xFF03050D).withValues(alpha: 0.55)
                  : const Color(0xFFE7EDF7).withValues(alpha: 0.78),
            ),
          ),
        ),
      ],
    );

    return PopScope(
      canPop: !anyOverlayOpen && !_seedLeftSplit && !_isBiometricLocked,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isSearchOpen || _seedLeftSplit) {
          _toggleSearchMorph(false);
        } else if (_isMorphOpen) {
          _togglePlusMorph(false);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: _isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: _isDark ? Brightness.dark : Brightness.light,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: _isDark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
          systemNavigationBarDividerColor: Colors.transparent,
        ),
        child: Theme(
          data: SakuTheme.getTheme(isDark: _isDark),
          child: Stack(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 1.0,
                  end: _isMorphOpen ? 0.0 : 1.0,
                ),
                duration: Duration(
                  milliseconds: _isMorphOpen
                      ? 180
                      : (_closingFromForm ? 460 : 360),
                ),
                curve: _isMorphOpen ? Curves.easeOutCubic : Curves.easeInCubic,
                child: scaffoldBody,
                builder: (context, barAlpha, bodyChild) {
                  final double effectiveAlpha =
                      _hideRestTabBar ? 0.0 : barAlpha;

                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 1.0,
                      end: showRestingNavShadows ? 1.0 : 0.0,
                    ),
                    duration: Duration(
                      milliseconds: showRestingNavShadows ? 220 : 0,
                    ),
                    curve: Curves.easeOutCubic,
                    child: bodyChild,
                    builder: (context, shadowAlpha, stableBody) {
                      final bool atRest = effectiveAlpha >= 0.999;
                      final bool atFullRest = atRest && shadowAlpha >= 0.999;

                      return LiquidGlassScaffold(
                        backgroundColor: Colors.transparent,
                        body: stableBody!,

                    // NAVBAR UTAMA: Preset resmi API liquid_glass_easy 5.2.0 (melebar pegas saat di tab Akun)
                    bottomNavigationBar: LiquidGlassTabBar(
                      width: animatedNavBarWidth,
                      height: 66,
                      alignment: Alignment.bottomLeft,
                      margin: EdgeInsets.only(left: sideMargin, bottom: bottomMargin),
                      itemPadding: 2,
                      selectedIndex: _currentIndex,
                      onChanged: (index) {
                        if (anyOverlayOpen || _wideSearch || _seedLeftSplit) {
                          _dismissAllPopovers();
                          return;
                        }
                        if (_currentIndex != index) {
                          setState(() {
                            _resetPlusMorphImmediately();
                            _applyTabSwitch(index);
                            _isSearchOpen = false;
                            _seedLeftSplit = false;
                            _wideSearch = false;
                            _hideRestTabBar = false;
                            _leftMorphBusy = false;
                            _rightMorphBusy = false;
                          });
                        }
                      },
                      items: const [
                        LiquidGlassTabBarItem(
                          icon: CupertinoIcons.house_fill,
                          label: 'Beranda',
                        ),
                        LiquidGlassTabBarItem(
                          icon: CupertinoIcons.chart_bar_alt_fill,
                          label: 'Riwayat',
                        ),
                        LiquidGlassTabBarItem(
                          icon: CupertinoIcons.chart_pie_fill,
                          label: 'Analisa',
                        ),
                        LiquidGlassTabBarItem(
                          icon: CupertinoIcons.person_crop_circle_fill,
                          label: 'Akun',
                        ),
                      ],
                      itemStyle: atRest
                          ? const LiquidGlassTabItemStyle(
                              iconSize: 22,
                              underGlassIconSize: 24,
                              labelFontSize: 10.5,
                              underGlassLabelFontSize: 10.5,
                              iconLabelGap: 2,
                              selectedFontWeight: FontWeight.w600,
                              unselectedFontWeight: FontWeight.w500,
                            )
                          : LiquidGlassTabItemStyle(
                              selectedColor: LiquidGlassTabItemStyle
                                  .defaultSelectedLight
                                  .withValues(alpha: effectiveAlpha),
                              unselectedColor:
                                  Colors.black.withValues(alpha: effectiveAlpha),
                              iconSize: 22,
                              underGlassIconSize: 24,
                              labelFontSize: 10.5,
                              underGlassLabelFontSize: 10.5,
                              iconLabelGap: 2,
                              selectedFontWeight: FontWeight.w600,
                              unselectedFontWeight: FontWeight.w500,
                            ),
                      pillStyle: LiquidGlassTabPillStyle(
                        color: const Color(0x46AEAEB2).withValues(
                          alpha: (0x46 / 255.0) * effectiveAlpha,
                        ),
                        glassStyle: LiquidGlassStyle(
                          blur: 0,
                          color: Colors.transparent,
                          refractionIndex: 1.0 + 0.015 * effectiveAlpha,
                          refractionWidth: 24.0 * effectiveAlpha,
                          specular: LiquidGlassLight.specular(
                            intensity: effectiveAlpha,
                            color: Colors.white,
                          ),
                          shadow: LiquidGlassShadow(
                            blur: 8,
                            opacity: 0.12 * effectiveAlpha,
                            color: const Color(0xFF334155),
                            offset: const Offset(0, 2),
                            inset: 0,
                            insideGlass: false,
                          ),
                        ),
                      ),
                      style: atFullRest
                          ? cleanTabBarStyle
                          : cleanTabBarStyle.copyWith(
                              color: cleanTabBarStyle.color.withValues(
                                alpha:
                                    cleanTabBarStyle.color.a * effectiveAlpha,
                              ),
                              saturation: 1.0 +
                                  (cleanTabBarStyle.saturation - 1.0) *
                                      effectiveAlpha,
                              blur: cleanTabBarStyle.blur * effectiveAlpha,
                              refractionIndex: 1.0 +
                                  (cleanTabBarStyle.refractionIndex - 1.0) *
                                      effectiveAlpha,
                              refractionWidth:
                                  cleanTabBarStyle.refractionWidth *
                                      effectiveAlpha,
                              specular: cleanTabBarStyle.specular!.copyWith(
                                intensity:
                                    cleanTabBarStyle.specular!.intensity *
                                        effectiveAlpha,
                              ),
                              glow: cleanTabBarStyle.glow!.copyWith(
                                intensity: cleanTabBarStyle.glow!.intensity *
                                    effectiveAlpha,
                              ),
                              shadow: LiquidGlassShadow(
                                blur: 14.0,
                                opacity: 0.08 * effectiveAlpha * shadowAlpha,
                                color: const Color(0xFF334155),
                                offset: const Offset(0, 4),
                                insideGlass: false,
                              ),
                            ),
                    ),

                    // Spacer agar TabBar tetap sejajar saat action button berada di stack overlay
                    bottomNavigationBarAction: const SizedBox(
                      width: plusSize,
                      height: plusSize,
                    ),
                    bottomNavigationBarActionMargin: sideMargin,
                  );
                    },
                  );
                },
              ),

              // ── AMBIENT SCRIM & TAP-OUTSIDE BARRIER (KHUSUS DOCK '+', LIST RIWAYAT TETAP BISA DISCROll SAAT SEARCH) ──
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !_isMorphOpen,
                  child: AnimatedContainer(
                    duration: Duration(
                      milliseconds: _isMorphOpen
                          ? 320
                          : (_closingFromForm ? 480 : 380),
                    ),
                    curve: Curves.easeOutCubic,
                    color: _isMorphOpen
                        ? Colors.black.withValues(
                            alpha: _isDark ? 0.32 : 0.14,
                          )
                        : Colors.transparent,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _togglePlusMorph(false),
                    ),
                  ),
                ),
              ),

              // ── APPLE SPLIT SEARCH & ORB MORPH (TERISOLASI DARI FULL-TREE KEYBOARD REBUILD) ──
              Positioned.fill(
                child: Builder(
                  builder: (insetCtx) {
                    final double screenHeight =
                        MediaQuery.sizeOf(insetCtx).height;
                    final double topPadding =
                        MediaQuery.paddingOf(insetCtx).top;
                    final double rawKeyboardInset =
                        MediaQuery.viewInsetsOf(insetCtx).bottom;
                    final bool wantKeyboardLift = keepSplitKeyboardLift ||
                        _isMorphFormStage ||
                        (_isCollapsingPlus && _closingFromForm);
                    final double keyboardInset =
                        wantKeyboardLift ? rawKeyboardInset : 0.0;
                    final double searchLift = keyboardInset + 12.0;
                    final double activeSearchBottom =
                        keepSplitKeyboardLift && searchLift > bottomOffset
                            ? searchLift
                            : bottomOffset;
                    final double activeRightBottom =
                        wantKeyboardLift && searchLift > bottomOffset
                            ? searchLift
                            : bottomOffset;
                    final double maxExpandedHeight =
                        (screenHeight - activeRightBottom - topPadding - 14.0)
                            .clamp(280.0, 640.0);

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // ── APPLE SPLIT KIRI (MODE SEARCH RIWAYAT): SAME API LIQUIDGLASSMORPH (4 TAB <-> 1 LINGKARAN) ──
                        if (_seedLeftSplit)
                          Positioned(
                            key: const ValueKey<String>('left_split_morph_slot'),
                            left: sideMargin,
                            bottom: activeSearchBottom,
                            width: navBarWidth,
                            height: plusSize,
                            child: LiquidGlassMorph(
                              alignment: Alignment.centerLeft,
                              motion: _buildAppleSplitMotion(
                                growing: !_isSearchOpen,
                                opening: _isSearchOpen,
                              ),
                              smoothness: 24,
                              style: cleanMorphBarStyle,
                              touch: _isSearchOpen
                                  ? const LiquidGlassTouch(
                                      flex: LiquidGlassFlex(
                                        stretch: 5.0,
                                        squeeze: 0.20,
                                        lean: 0.12,
                                        grip: 0.50,
                                        compressInward: true,
                                        holdScale: 0.025,
                                        tapScale: 0.015,
                                      ),
                                    )
                                  : null,
                              onEnd: _handleLeftSearchMorphEnd,
                              child: _isSearchOpen
                                  ? _buildLeftNavCollapsedContent(plusSize)
                                  : _buildLeftNavExpandedContent(
                                      navBarWidth,
                                      plusSize,
                                    ),
                            ),
                          ),

                        // ── POJOK KANAN BAWAH: ORB KONTEKSTUAL ('+' / '🔍' / '✨') FLUID METABALL MORPH ──
                        if (showRightOrb)
                        Positioned(
                          key: const ValueKey<String>('right_orb_morph_slot'),
                          bottom: activeRightBottom,
                          right: sideMargin,
                          width: _wideMorph
                              ? dockFullWidth
                              : (_wideSearch ? searchPillWidth : plusSize),
                          height: _tallMorph
                              ? maxExpandedHeight
                              : (_wideMorph ? dockHeight : plusSize),
                          child: () {
                            final double pullStretchY = _plusDragOffsetY < 0
                                ? ((-_plusDragOffsetY) / 42.0 * 0.036)
                                    .clamp(0.0, 0.04)
                                : 0.0;
                            final double pullStretchX = _isMorphFormStage
                                ? (_plusDragOffsetX.abs() / 4.5 * 0.036)
                                    .clamp(0.0, 0.038)
                                : 0.0;
                            final double bloomDelta = _plusBloomProgress - 1.0;
                            final double plusScaleX = ((_plusBloomProgress -
                                        pullStretchY * 0.45 +
                                        pullStretchX)
                                    .clamp(0.94, 1.07)) *
                                orbScale;
                            final double plusScaleY = ((1.0 -
                                        bloomDelta * 0.48 +
                                        pullStretchY -
                                        pullStretchX * 0.34)
                                    .clamp(0.94, 1.07)) *
                                orbScale;
                            final AlignmentGeometry plusScaleAlignment =
                                _isMorphOpen
                                    ? (_isMorphFormStage
                                        ? Alignment(
                                            (-_plusDragOffsetX / 1.5)
                                                .clamp(-1.0, 1.0),
                                            1.0,
                                          )
                                        : Alignment.bottomCenter)
                                    : Alignment.center;
                            final LiquidGlassStyle restingOrbStyle =
                                orbAlpha >= 0.999
                                    ? cleanMorphBarStyle
                                    : _scaleGlassStyle(
                                        cleanMorphBarStyle,
                                        orbAlpha,
                                      );

                            return IgnorePointer(
                              ignoring: !_isMorphOpen &&
                                  !_isSearchOpen &&
                                  (_currentIndex == 3 ||
                                      _navExpandProgress > 0.25),
                              child: Transform.translate(
                                offset: Offset(
                                  orbSlideX + _plusDragOffsetX,
                                  _plusDragOffsetY,
                                ),
                                child: Transform(
                                  alignment: plusScaleAlignment,
                                  transform: Matrix4.diagonal3Values(
                                    plusScaleX,
                                    plusScaleY,
                                    1.0,
                                  ),
                                  child: LiquidGlassMorph(
                                      key: ValueKey<String>(
                                          'right_orb_morph_$_orbResetEpoch'),
                                      alignment: Alignment.bottomRight,
                                      motion: showSplitSearchChrome
                                          ? _buildAppleSplitMotion(
                                              growing: _isSearchOpen,
                                              opening: _isSearchOpen,
                                            )
                                          : _buildPlusMorphMotion(),
                                      smoothness: 24,
                                      style: _isMorphOpen
                                          ? LiquidGlassStyle(
                                              shape: LiquidGlassShape
                                                  .continuousRoundedRectangle(
                                                cornerRadius:
                                                    _isMorphFormStage ? 28 : 26,
                                                clipQuality:
                                                    LiquidGlassClipQuality
                                                        .exact,
                                              ),
                                              color: _isDark
                                                  ? const Color(0xFF0E1322)
                                                      .withValues(
                                                      alpha: _isMorphFormStage
                                                          ? 0.80
                                                          : 0.42,
                                                    )
                                                  : Colors.white.withValues(
                                                      alpha: _isMorphFormStage
                                                          ? 0.80
                                                          : 0.28,
                                                    ),
                                              saturation: _isDark
                                                  ? 1.15
                                                  : (_isMorphFormStage
                                                      ? 1.22
                                                      : 1.32),
                                              blur: _isMorphFormStage
                                                  ? 3.8
                                                  : 3.0,
                                              refractionIndex:
                                                  _isDark ? 1.12 : 1.16,
                                              refractionWidth: 18.0,
                                              magnification: 1.03,
                                              dispersion: 0.0,
                                              specular:
                                                  LiquidGlassLight.specular(
                                                thickness: _isDark ? 1.2 : 2.8,
                                                sharpness:
                                                    _isDark ? 0.38 : 0.65,
                                                spread: 0.78,
                                                intensity: _isDark ? 0.72 : 1.25,
                                                color: _isDark
                                                    ? const Color(0x32FFFFFF)
                                                    : Colors.white,
                                              ),
                                              glow: LiquidGlassLight.glow(
                                                thickness: 1.4,
                                                spread: 0.65,
                                                intensity: _isDark ? 0.18 : 0.30,
                                                color: _isDark
                                                    ? const Color(0x40FFFFFF)
                                                    : const Color(0xFFCBD5E1),
                                              ),
                                            )
                                          : _isSearchOpen
                                              ? cleanMorphBarStyle.copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.88),
                                                )
                                              : (_isCollapsingPlus &&
                                                      _closingFromForm)
                                                  ? cleanMorphBarStyle.copyWith(
                                                      color: _isDark
                                                          ? const Color(
                                                                  0xFF0E1322)
                                                              .withValues(
                                                                  alpha: 0.42)
                                                          : Colors.white
                                                              .withValues(
                                                                  alpha: 0.32),
                                                      blur: 3.0,
                                                      refractionIndex: _isDark
                                                          ? 1.12
                                                          : 1.14,
                                                      refractionWidth: 16.0,
                                                    )
                                                  : restingOrbStyle,
                                      touch: (showSplitSearchChrome ||
                                              _isMorphFormStage)
                                          ? null
                                          : LiquidGlassTouch(
                                              flex: _isMorphOpen
                                                  ? receiptSheetTouchFlex
                                                  : const LiquidGlassFlex(
                                                      stretch: 11.0,
                                                      squeeze: 0.38,
                                                      lean: 0.25,
                                                      grip: 0.65,
                                                      compressInward: true,
                                                      holdScale: 0.030,
                                                      tapScale: 0.018,
                                                      maxPull: 34.0,
                                                      advanced:
                                                          LiquidGlassFlexAdvanced(
                                                        refractionBoost: 0.18,
                                                        stiffness: 260.0,
                                                        damping: 20.0,
                                                        releaseDamping: 12.0,
                                                      ),
                                                    ),
                                            ),
                                      onEnd: _handleRightSearchMorphEnd,
                                      child: _isMorphOpen
                                          ? GestureDetector(
                                              behavior:
                                                  HitTestBehavior.translucent,
                                              onPanStart: (_) {
                                                _isPlusDragging = true;
                                                _plusRawPullX =
                                                    _plusDragOffsetX;
                                                _plusRawPullY =
                                                    _plusDragOffsetY;
                                                _plusDragVelX = 0.0;
                                                _plusDragVel = 0.0;
                                              },
                                              onPanUpdate: (details) {
                                                if (_isClosingPlus) return;
                                                _plusRawPullY +=
                                                    details.delta.dy;
                                                final double nextOffsetY =
                                                    _plusRawPullY >= 0
                                                        ? _plusRawPullY.clamp(
                                                            0.0, 260.0)
                                                        : -42.0 *
                                                            rubberBandTanh(
                                                                (-_plusRawPullY) /
                                                                    76.0);
                                                double nextOffsetX =
                                                    _plusDragOffsetX;
                                                if (_isMorphFormStage) {
                                                  _plusRawPullX +=
                                                      details.delta.dx;
                                                  final double signX =
                                                      _plusRawPullX >= 0
                                                          ? 1.0
                                                          : -1.0;
                                                  nextOffsetX = signX *
                                                      4.5 *
                                                      rubberBandTanh(
                                                          _plusRawPullX.abs() /
                                                              64.0);
                                                }
                                                setState(() {
                                                  _plusDragOffsetX =
                                                      nextOffsetX;
                                                  _plusDragOffsetY =
                                                      nextOffsetY;
                                                });
                                              },
                                              onPanEnd: (details) {
                                                _isPlusDragging = false;
                                                if (_isClosingPlus) return;
                                                final double vx = details
                                                    .velocity
                                                    .pixelsPerSecond
                                                    .dx;
                                                final double vy = details
                                                    .velocity
                                                    .pixelsPerSecond
                                                    .dy;
                                                if ((vy > 360 &&
                                                        vy.abs() > vx.abs()) ||
                                                    _plusDragOffsetY > 78) {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  _togglePlusMorph(false);
                                                  _ensurePlusDragTicking();
                                                } else {
                                                  _plusDragVelX =
                                                      _isMorphFormStage
                                                          ? (vx * 0.12).clamp(
                                                              -85.0, 85.0)
                                                          : 0.0;
                                                  _plusDragVel =
                                                      vy.clamp(-600.0, 600.0);
                                                  if (!_isMorphFormStage) {
                                                    _plusBloomVel += 0.56;
                                                  }
                                                  _ensurePlusDragTicking();
                                                }
                                              },
                                              onPanCancel: () {
                                                _isPlusDragging = false;
                                                _ensurePlusDragTicking();
                                              },
                                              child:
                                                  _buildPlusMorphStageContent(
                                                textColor: textColor,
                                                secondaryTextColor:
                                                    secondaryTextColor,
                                                fullWidth: dockFullWidth,
                                                dockHeight: dockHeight,
                                                maxExpandedHeight:
                                                    maxExpandedHeight,
                                              ),
                                            )
                                          : _isSearchOpen
                                              ? _buildSearchBarContent(
                                                  textColor,
                                                  secondaryTextColor,
                                                  searchPillWidth,
                                                  plusSize,
                                                )
                                              : Opacity(
                                                  opacity: orbAlpha,
                                                  child: AnimatedSwitcher(
                                                    duration: const Duration(
                                                        milliseconds: 220),
                                                    switchInCurve:
                                                        Curves.easeOutBack,
                                                    switchOutCurve:
                                                        Curves.easeIn,
                                                    transitionBuilder: (
                                                      Widget child,
                                                      Animation<double> anim,
                                                    ) =>
                                                        FadeTransition(
                                                      opacity: anim,
                                                      child: ScaleTransition(
                                                        scale: Tween<double>(
                                                          begin: 0.76,
                                                          end: 1.0,
                                                        ).animate(anim),
                                                        child: child,
                                                      ),
                                                    ),
                                                    child:
                                                        _buildContextualRightOrb(),
                                                  ),
                                                ),
                                    ),
                                ),
                              ),
                            );
                          }(),
                        ),
                        // ── BAYANGAN STATIS ORB KANAN SAAT DIAM (SELARAS DENGAN NAVBAR, ANIMASI METABALL TETAP UTUH) ──
                        if (showRightOrb)
                        Positioned(
                          key: const ValueKey<String>('right_orb_resting_shadow'),
                          bottom: bottomOffset,
                          right: sideMargin,
                          width: plusSize,
                          height: plusSize,
                          child: IgnorePointer(
                            child: Transform.translate(
                              offset: Offset(orbSlideX, 0),
                              child: Transform.scale(
                                scale: orbScale,
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: 1.0,
                                    end: showRestingNavShadows ? 1.0 : 0.0,
                                  ),
                                  duration: Duration(
                                    milliseconds: showRestingNavShadows ? 220 : 60,
                                  ),
                                  curve: Curves.easeOutCubic,
                                  child: const SizedBox(
                                    width: plusSize,
                                    height: plusSize,
                                  ),
                                  builder: (context, orbShadowAlpha, orbBox) {
                                    return LiquidGlassShadow(
                                      blur: 14.0,
                                      opacity:
                                          0.08 * orbShadowAlpha * orbAlpha,
                                      color: const Color(0xFF334155),
                                      offset: const Offset(0, 4),
                                      cornerRadius: 100,
                                      insideGlass: false,
                                      child: orbBox,
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                        // ── KAPSUL URUNGKAN KACA CAIR APPLE iOS 26 (TEPAT DI ATAS NAVBAR) ──
                        if ((_undoProgress > 0.005 || _pendingDeleteTx != null) &&
                            !_isMorphOpen)
                          _buildUndoDeletePill(
                            bottom: keepSplitKeyboardLift
                                ? activeSearchBottom + plusSize + 10.0
                                : bottomOffset + plusSize + 12.0,
                            sideMargin: sideMargin,
                            width: dockFullWidth,
                            baseStyle: cleanTabBarStyle,
                            textColor: textColor,
                          ),
                      ],
                    );
                  },
                ),
              ),

            // ── APPLE PRIVACY GLASS BIOMETRIC LOCK OVERLAY ──
            if (_biometricOverlayMounted || _isBiometricLocked)
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !_isBiometricLocked,
                  child: AnimatedOpacity(
                    opacity: _isBiometricLocked ? 1.0 : 0.0,
                    duration:
                        Duration(milliseconds: _isBiometricLocked ? 1 : 240),
                    curve: Curves.easeOutCubic,
                    onEnd: () {
                      if (!_isBiometricLocked &&
                          _biometricOverlayMounted &&
                          mounted) {
                        setState(() => _biometricOverlayMounted = false);
                      }
                    },
                    child: _buildBiometricLockOverlay(),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildBiometricLockOverlay() {
    final Color primaryText =
        _isDark ? SakuTheme.darkTextPrimary : SakuTheme.lightTextPrimary;
    final Color secondaryText =
        _isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;
    final Color ctaFill = _isDark ? Colors.white : SakuTheme.lightPillBgActive;
    final Color ctaForeground =
        _isDark ? SakuTheme.lightTextPrimary : Colors.white;

    return BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34),
      child: Container(
        color: _isDark
            ? const Color(0xFF060913).withValues(alpha: 0.72)
            : SakuTheme.lightBg.withValues(alpha: 0.66),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: AnimatedScale(
              scale: _isBiometricLocked ? 1.0 : 0.96,
              duration: Duration(milliseconds: _isBiometricLocked ? 1 : 240),
              curve: Curves.easeOutCubic,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        SakuLogo(size: 58, isDark: _isDark),
                        Positioned(
                          right: -5,
                          bottom: -5,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isDark
                                  ? SakuTheme.darkCardElevated
                                  : Colors.white,
                              border: Border.all(
                                color: _isDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : SakuTheme.lightCardBorder,
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                      alpha: _isDark ? 0.35 : 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              CupertinoIcons.lock_fill,
                              size: 12,
                              color: primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'SakuAman Terkunci',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: primaryText,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isBiometricChecking
                          ? 'Menunggu verifikasi perangkat…'
                          : 'Gunakan sidik jari atau PIN perangkat',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: secondaryText,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(flex: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: BouncyTouchWrapper(
                        scaleFactor: 0.97,
                        onTap: _isBiometricChecking ? null : _checkBiometricLock,
                        child: AnimatedOpacity(
                          opacity: _isBiometricChecking ? 0.65 : 1.0,
                          duration: const Duration(milliseconds: 180),
                          child: Container(
                            height: 54,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: ctaFill,
                              borderRadius: BorderRadius.circular(100),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0F172A).withValues(
                                      alpha: _isDark ? 0.32 : 0.16),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.lock_open_fill,
                                    color: ctaForeground,
                                    size: 17,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Buka Kunci',
                                    style: TextStyle(
                                      color: ctaForeground,
                                      fontSize: 15.5,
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
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── APPLE SPLIT KIRI (MODE SEARCH): MORPH DARI 4 TAB KE 1 LINGKARAN RIWAYAT & BALIK LAGI ──
  Widget _buildLeftNavExpandedContent(double width, double height) {
    const items = <(IconData, String)>[
      (CupertinoIcons.house_fill, 'Beranda'),
      (CupertinoIcons.chart_bar_alt_fill, 'Riwayat'),
      (CupertinoIcons.chart_pie_fill, 'Analisa'),
      (CupertinoIcons.person_crop_circle_fill, 'Akun'),
    ];
    final double innerWidth = width - 4.0;
    final double share = innerWidth / items.length;
    final double pillWidth = 94.0.clamp(share, share * 1.175);
    final double itemStep = (innerWidth - pillWidth) / (items.length - 1);
    final double cellHeight = height - 4.0;

    return Material(
      key: const ValueKey<String>('left_nav_expanded'),
      type: MaterialType.transparency,
      child: SizedBox(
        width: width,
        height: height,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Stack(
            children: [
              Positioned(
                left: 1 * itemStep,
                top: 0,
                bottom: 0,
                width: pillWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x46AEAEB2),
                    borderRadius: BorderRadius.circular(cellHeight / 2),
                  ),
                ),
              ),
              for (int i = 0; i < items.length; i++)
                Positioned(
                  left: i * itemStep,
                  top: 0,
                  bottom: 0,
                  width: pillWidth,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _handleExpandedSplitTabTap(i),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            items[i].$1,
                            size: 22,
                            color: i == 1
                                ? LiquidGlassTabItemStyle.defaultSelectedLight
                                : Colors.black,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].$2,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  i == 1 ? FontWeight.w600 : FontWeight.w500,
                              color: i == 1
                                  ? LiquidGlassTabItemStyle.defaultSelectedLight
                                  : Colors.black,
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
    );
  }

  Widget _buildLeftNavCollapsedContent(double orbSize) {
    return GestureDetector(
      key: const ValueKey<String>('left_nav_collapsed'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleSearchMorph(false),
      child: SizedBox(
        width: orbSize,
        height: orbSize,
        child: Center(
          child: Icon(
            CupertinoIcons.chart_bar_alt_fill,
            color: LiquidGlassTabItemStyle.defaultSelectedLight,
            size: 24,
          ),
        ),
      ),
    );
  }

  LiquidGlassStyle _scaleGlassStyle(LiquidGlassStyle base, double alpha) {
    final double t = alpha.clamp(0.0, 1.0);
    return base.copyWith(
      color: base.color.withValues(alpha: base.color.a * t),
      saturation: 1.0 + (base.saturation - 1.0) * t,
      blur: base.blur * t,
      refractionIndex: 1.0 + (base.refractionIndex - 1.0) * t,
      refractionWidth: base.refractionWidth * t,
      specular: base.specular?.copyWith(
        intensity: base.specular!.intensity * t,
      ),
      glow: base.glow?.copyWith(
        intensity: base.glow!.intensity * t,
      ),
    );
  }

  Widget _buildContextualRightOrb() {
    final int activeOrbTab =
        _currentIndex == 3 ? _lastOrbTabIndex : _currentIndex;
    switch (activeOrbTab) {
      case 1:
        return _buildSearchGlyph();
      case 2:
        return _buildAiGlyph();
      case 0:
      default:
        return _buildPlusGlyph();
    }
  }

  // ── TOMBOL '+' LINGKARAN KACA CAIR (SAAT DOCK TERTUTUP) ──
  Widget _buildPlusGlyph() {
    return GestureDetector(
      key: const ValueKey<String>('plus_glyph'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _togglePlusMorph(true),
      child: SizedBox(
        width: 66,
        height: 66,
        child: Center(
          child: Icon(
            CupertinoIcons.plus,
            color: _isDark
                ? Colors.white
                : LiquidGlassTabItemStyle.defaultSelectedLight,
            size: 28,
          ),
        ),
      ),
    );
  }

  // ── TOMBOL '🔍' LINGKARAN KACA CAIR (KHUSUS TAB RIWAYAT) ──
  Widget _buildSearchGlyph() {
    return GestureDetector(
      key: const ValueKey<String>('search_glyph'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleSearchMorph(true),
      child: SizedBox(
        width: 66,
        height: 66,
        child: Center(
          child: Icon(
            CupertinoIcons.search,
            color: _isDark
                ? Colors.white
                : LiquidGlassTabItemStyle.defaultSelectedLight,
            size: 25,
          ),
        ),
      ),
    );
  }

  // ── TOMBOL '↻' LINGKARAN KACA CAIR (KHUSUS TAB ANALISA) ──
  Widget _buildAiGlyph() {
    return GestureDetector(
      key: const ValueKey<String>('ai_scan_glyph'),
      behavior: HitTestBehavior.opaque,
      onTap: _triggerAiOrbScan,
      child: SizedBox(
        width: 66,
        height: 66,
        child: Center(
          child: AnimatedRotation(
            turns: _aiSpinTurns,
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            child: Icon(
              CupertinoIcons.arrow_clockwise,
              color: _isDark
                  ? Colors.white
                  : LiquidGlassTabItemStyle.defaultSelectedLight,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }

  // ── KAPSUL SEARCH BAR MEKAR MENEMPATI 4 RUANG NAVBAR (TAP ULANG UNTUK MUNCULKAN KEYBOARD) ──
  Widget _buildSearchBarContent(
    Color textColor,
    Color secondaryTextColor,
    double fullWidth,
    double fullHeight,
  ) {
    return Material(
      key: const ValueKey<String>('search_bar_content'),
      type: MaterialType.transparency,
      child: SizedBox(
        width: fullWidth,
        height: fullHeight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            _historySearchFocusNode.requestFocus();
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: CupertinoTextField(
                    controller: _historySearchController,
                    focusNode: _historySearchFocusNode,
                    autofocus: false,
                    placeholder: 'Cari transaksi...',
                    placeholderStyle: TextStyle(
                      color: secondaryTextColor.withValues(alpha: 0.72),
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                    ),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                    ),
                    cursorColor: LiquidGlassTabItemStyle.defaultSelectedLight,
                    decoration: null,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _historySearchFocusNode.unfocus(),
                    onChanged: (value) {
                      setState(() {
                        _historySearchQuery = value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 6),
                BouncyTouchWrapper(
                  scaleFactor: 0.86,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (_historySearchFocusNode.hasFocus) {
                      _historySearchFocusNode.unfocus();
                    } else {
                      _historySearchFocusNode.requestFocus();
                      SystemChannels.textInput.invokeMethod<void>(
                        'TextInput.show',
                      );
                    }
                  },
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        CupertinoIcons.search,
                        color: LiquidGlassTabItemStyle.defaultSelectedLight,
                        size: 22,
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

  // ── MULTI-STAGE INLINE MORPH CONTENT (DOCK / PEMASUKAN / PENGELUARAN / SCANNER) ──
  Widget _buildPlusMorphStageContent({
    required Color textColor,
    required Color secondaryTextColor,
    required double fullWidth,
    required double dockHeight,
    required double maxExpandedHeight,
  }) {
    switch (_plusStage) {
      case _PlusMorphStage.income:
      case _PlusMorphStage.expense:
        final isIncome = _plusStage == _PlusMorphStage.income;
        return SizedBox(
          key: ValueKey<String>(
            isIncome ? 'inline_tx_income' : 'inline_tx_expense',
          ),
          width: fullWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxExpandedHeight),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: AddTransactionSheet(
                onAdd: _addTransaction,
                isDark: _isDark,
                initialType: isIncome
                    ? TransactionType.income
                    : TransactionType.expense,
                wallets: _wallets,
                transactions: _transactions,
                userId: _currentUser?.id,
                onWalletAdded: _refreshWallets,
                embeddedInMorph: true,
                onClose: () => _setPlusStage(_PlusMorphStage.idle),
              ),
            ),
          ),
        );
      case _PlusMorphStage.scanner:
        return SizedBox(
          key: const ValueKey<String>('inline_scanner'),
          width: fullWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxExpandedHeight),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: ReceiptScannerSheet(
                isDark: _isDark,
                wallets: _wallets,
                transactions: _transactions,
                embeddedInMorph: true,
                isCameraAllowed: _scannerMorphSettled,
                onClose: () => _setPlusStage(_PlusMorphStage.idle),
                onReceiptScanned: (result) {
                  _addTransaction(result.toTransaction());
                },
              ),
            ),
          ),
        );
      case _PlusMorphStage.dock:
      case _PlusMorphStage.idle:
        return _buildDynamicDockContent(
          textColor,
          secondaryTextColor,
          fullWidth,
          dockHeight,
        );
    }
  }

  Widget _buildUndoDeletePill({
    required double bottom,
    required double sideMargin,
    required double width,
    required LiquidGlassStyle baseStyle,
    required Color textColor,
  }) {
    final double t = _undoProgress.clamp(0.0, 1.0);
    final double bloomDelta = _undoBloomProgress - 1.0;
    final double dragScale = _undoDragOffsetY > 0
        ? 1.0 - (_undoDragOffsetY / 380.0).clamp(0.0, 0.08)
        : 1.0;
    final double baseScale = (_undoDismissedByUndo
            ? (0.90 + 0.10 * _undoProgress)
            : (0.86 + 0.14 * _undoProgress))
        .clamp(0.84, 1.03);
    final double scaleX =
        (baseScale * (1.0 + bloomDelta * 0.42) * dragScale).clamp(0.78, 1.06);
    final double scaleY =
        (baseScale * (1.0 - bloomDelta * 0.32) * dragScale).clamp(0.82, 1.06);
    final double directionalSlide = _undoDismissedByUndo
        ? (1.0 - _undoProgress) * -14.0
        : (1.0 - _undoProgress) * 34.0;
    final double slideY = directionalSlide + _undoDragOffsetY;
    final LiquidGlassStyle frostBase = baseStyle.copyWith(
      color: _isDark
          ? const Color(0xFF161C2E).withValues(alpha: 0.72)
          : baseStyle.color,
      blur: baseStyle.blur,
      refractionIndex: 1.06,
      refractionWidth: 10.0,
      shadow: LiquidGlassShadow(
        blur: 14.0,
        opacity: (_isDark ? 0.30 : 0.08) * t,
        color: const Color(0xFF334155),
        offset: const Offset(0, 4),
        insideGlass: false,
      ),
    );
    final LiquidGlassStyle pillStyle = _scaleGlassStyle(frostBase, t);

    return Positioned(
      key: const ValueKey<String>('undo_delete_pill'),
      bottom: bottom,
      left: sideMargin,
      width: width,
      height: 54,
      child: IgnorePointer(
        ignoring: _pendingDeleteTx == null && _undoTarget == 0.0,
        child: Transform.translate(
          offset: Offset(0, slideY),
          child: Transform.scale(
            scaleX: scaleX,
            scaleY: scaleY,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) {
                if (_pendingDeleteTx == null) return;
                _isUndoInteracting = true;
              },
              onPointerUp: (_) {
                _isUndoInteracting = false;
                _ensurePlusDragTicking();
              },
              onPointerCancel: (_) {
                _isUndoInteracting = false;
                _ensurePlusDragTicking();
              },
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragStart: (_) {
                  if (_pendingDeleteTx == null) return;
                  _isUndoInteracting = true;
                  _undoRawPullY = _undoDragOffsetY;
                  _undoDragVelY = 0.0;
                },
                onVerticalDragUpdate: (details) {
                  if (_pendingDeleteTx == null) return;
                  _undoRawPullY += details.delta.dy;
                  final double nextOffsetY = _undoRawPullY >= 0
                      ? _undoRawPullY.clamp(0.0, 76.0)
                      : -18.0 * rubberBandTanh((-_undoRawPullY) / 48.0);
                  setState(() {
                    _undoDragOffsetY = nextOffsetY;
                  });
                },
                onVerticalDragEnd: (details) {
                  if (_pendingDeleteTx == null) return;
                  _isUndoInteracting = false;
                  final double v = details.primaryVelocity ?? 0.0;
                  if (v > 340 || _undoDragOffsetY > 28) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _commitPendingDelete(
                        exitDragVelY: (v * 0.35).clamp(110.0, 480.0),
                      );
                    });
                  } else {
                    _undoDragVelY = v.clamp(-420.0, 420.0);
                    _undoBloomVel += 0.38;
                    _ensurePlusDragTicking();
                  }
                },
                onVerticalDragCancel: () {
                  _isUndoInteracting = false;
                  _ensurePlusDragTicking();
                },
                child: LiquidGlassLens(
                style: pillStyle,
                touch: const LiquidGlassTouch.flexing(
                  LiquidGlassFlex(
                    stretch: 8.0,
                    squeeze: 0.24,
                    lean: 0.14,
                    grip: 0.65,
                    compressInward: true,
                    holdScale: 0.018,
                    tapScale: 0.012,
                    maxPull: 22.0,
                  ),
                ),
                  child: Material(
                  type: MaterialType.transparency,
                  child: Opacity(
                    opacity: t,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 5, 7, 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CustomPaint(
                              painter: _UndoRingPainter(
                                progress: _undoCountdown,
                                ringColor: const Color(0xFFFF3B30),
                                trackColor: const Color(0xFFFF3B30)
                                    .withValues(alpha: 0.14),
                              ),
                              child: const Center(
                                child: Icon(
                                  CupertinoIcons.trash_fill,
                                  color: Color(0xFFFF3B30),
                                  size: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '$_lastUndoTitle dihapus',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          BouncyTouchWrapper(
                            scaleFactor: 0.92,
                            onTap: _undoDelete,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF007AFF)
                                    .withValues(alpha: _isDark ? 0.22 : 0.12),
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.arrow_uturn_left,
                                    color: Color(0xFF007AFF),
                                    size: 13.5,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Urungkan',
                                    style: TextStyle(
                                      color: Color(0xFF007AFF),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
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
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }

  // ── DOCK PANEL KACA CAIR SAAT MEKAR PENUH (MENUTUPI 100% NAVBAR) ──
  Widget _buildDynamicDockContent(
    Color textColor,
    Color secondaryTextColor,
    double fullWidth,
    double fullHeight,
  ) {
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        key: const ValueKey<String>('dock_content'),
        width: fullWidth,
        height: fullHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetDragHandle(
                  color: textColor.withValues(alpha: _isDark ? 0.34 : 0.32),
                  margin: const EdgeInsets.only(bottom: 6),
                ),
                // Header: Judul bersih ala Apple (tutup via tarik turun, tap luar, atau back)
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 2),
                  child: Text(
                    "Catat Transaksi",
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                // 2 Tinted Glass Wells: Scan Nota & Catat Manual (Thumb Zone di kanan dekat '+')
                Row(
                  children: [
                    // 1. Scan Nota
                    Expanded(
                      child: _buildDockActionCard(
                        icon: CupertinoIcons.viewfinder,
                        gradientColors: const [Color(0xFF0A84FF), Color(0xFF0062E3)],
                        glowColor: const Color(0xFF007AFF),
                        title: "Scan Nota",
                        subtitle: "Foto struk",
                        onTap: _openReceiptScanner,
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                    ),
                    const SizedBox(width: 10),

                    // 2. Catat Manual (Masuk & Keluar dalam 1 form ber-toggle)
                    Expanded(
                      child: _buildDockActionCard(
                        icon: CupertinoIcons.square_pencil,
                        gradientColors: const [Color(0xFF34C759), Color(0xFF248A3D)],
                        glowColor: const Color(0xFF34C759),
                        title: "Catat Manual",
                        subtitle: "Masuk & keluar",
                        onTap: () =>
                            _openAddSheet(initialType: TransactionType.expense),
                        textColor: textColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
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

  Widget _buildDockActionCard({
    required IconData icon,
    required List<Color> gradientColors,
    required Color glowColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return _VisionDockActionCard(
      icon: icon,
      gradientColors: gradientColors,
      glowColor: glowColor,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      textColor: textColor,
      secondaryTextColor: secondaryTextColor,
      isDark: _isDark,
    );
  }
}

// ── APPLE VISIONOS LIQUID GLASS ACTION CARD (3D TINTED PLATTER + DYNAMIC PRESS SHEEN) ──
class _VisionDockActionCard extends StatefulWidget {
  final IconData icon;
  final List<Color> gradientColors;
  final Color glowColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color textColor;
  final Color secondaryTextColor;
  final bool isDark;

  const _VisionDockActionCard({
    required this.icon,
    required this.gradientColors,
    required this.glowColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.textColor,
    required this.secondaryTextColor,
    required this.isDark,
  });

  @override
  State<_VisionDockActionCard> createState() => _VisionDockActionCardState();
}

class _VisionDockActionCardState extends State<_VisionDockActionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.91).animate(
      CurvedAnimation(
        parent: _pressController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    setState(() => _isPressed = true);
    HapticFeedback.lightImpact();
    _pressController.forward();
  }

  void _handleTapUp(TapUpDetails _) {
    _finishTap();
  }

  void _handleTapCancel() {
    setState(() => _isPressed = false);
    _pressController.reverse();
  }

  void _finishTap() {
    setState(() => _isPressed = false);
    _pressController.reverse();
    HapticFeedback.mediumImpact();
    Future.delayed(const Duration(milliseconds: 80), widget.onTap);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final Color tintColor = widget.glowColor;

    // Tinted recessed glass well (ringan & tembus pandang tanpa menutup efek Liquid Glass di belakangnya)
    final Color platterBg = isDark
        ? (_isPressed
            ? tintColor.withValues(alpha: 0.24)
            : tintColor.withValues(alpha: 0.12))
        : (_isPressed
            ? tintColor.withValues(alpha: 0.18)
            : tintColor.withValues(alpha: 0.07));

    final Color platterBorder = isDark
        ? (_isPressed
            ? tintColor.withValues(alpha: 0.45)
            : Colors.white.withValues(alpha: 0.12))
        : (_isPressed
            ? tintColor.withValues(alpha: 0.35)
            : Colors.white.withValues(alpha: 0.42));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) => Transform.scale(
          scale: _scaleAnimation.value,
          child: child,
        ),
        child: Container(
          height: 104,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: platterBg,
            border: Border.all(
              color: platterBorder,
              width: 0.9,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Apple Jewel Squircle Icon with Subtle Ambient Glow
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tintColor.withValues(
                            alpha: _isPressed ? 0.42 : (isDark ? 0.24 : 0.18),
                          ),
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: widget.gradientColors,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: isDark ? 0.22 : 0.40,
                            ),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: tintColor.withValues(alpha: 0.32),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 16,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(12),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white.withValues(alpha: 0.38),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Icon(
                                widget.icon,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Title
                  Text(
                    widget.title,
                    style: TextStyle(
                      color: widget.textColor,
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      decoration: TextDecoration.none,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),

                  // Subtitle
                  Text(
                    widget.subtitle,
                    style: TextStyle(
                      color: widget.secondaryTextColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                      decoration: TextDecoration.none,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UndoRingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;
  final Color trackColor;

  const _UndoRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 1.5;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, radius, trackPaint);

    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweep <= 0.001) return;

    final arcPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _UndoRingPainter oldDelegate) {
    return (oldDelegate.progress - progress).abs() > 0.002 ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.trackColor != trackColor;
  }
}
