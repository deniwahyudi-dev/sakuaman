import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:notification_listener_service/notification_event.dart';
import '../models/transaction.dart';
import 'notification_parser.dart';

class NativeNotificationService {
  static final NativeNotificationService _instance = NativeNotificationService._internal();
  factory NativeNotificationService() => _instance;
  NativeNotificationService._internal();

  StreamSubscription<ServiceNotificationEvent>? _subscription;
  Function(TransactionModel)? _onTransactionDetected;
  Function(TransactionModel)? _onForegroundToast;
  final Map<String, DateTime> _recentSignatures = <String, DateTime>{};
  static const Duration _dedupWindow = Duration(seconds: 12);

  bool _isListening = false;
  bool get isListening => _isListening;

  void setTransactionCallback(Function(TransactionModel) callback) {
    _onTransactionDetected = callback;
  }

  void setForegroundToastObserver(Function(TransactionModel)? observer) {
    _onForegroundToast = observer;
  }

  /// Inisialisasi Service. Meminta izin jika belum diberikan.
  Future<bool> initialize({required Function(TransactionModel) onTransactionDetected}) async {
    _onTransactionDetected = onTransactionDetected;

    // Cek apakah permission sudah diberikan
    bool isGranted = await NotificationListenerService.isPermissionGranted();

    if (!isGranted) {
      // Buka halaman pengaturan Android
      isGranted = await NotificationListenerService.requestPermission();
    }

    return isGranted;
  }

  /// Mulai mendengarkan notifikasi secara real-time dari OS
  void startListening() {
    if (_isListening) return;

    _subscription = NotificationListenerService.notificationsStream.listen((event) {
      if (event.hasRemoved == true) return;
      _processNotification(
        packageName: event.packageName,
        title: event.title,
        body: event.content,
      );
    });

    _isListening = true;
    debugPrint("NativeNotificationService: Memulai pendengaran notifikasi sistem.");
  }

  /// Hentikan pendengaran notifikasi
  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    _isListening = false;
    debugPrint("NativeNotificationService: Berhenti mendengarkan.");
  }

  @visibleForTesting
  void resetDeduplicationCache() => _recentSignatures.clear();

  @visibleForTesting
  TransactionModel? processIncomingRaw({
    required String packageName,
    required String title,
    required String body,
    DateTime? now,
  }) {
    return _processNotification(
      packageName: packageName,
      title: title,
      body: body,
      now: now,
      emitCallback: false,
    );
  }

  static bool _shouldIgnorePackage(String packageName) {
    final lower = packageName.trim().toLowerCase();
    if (lower.isEmpty) return true;
    // Abaikan notifikasi OS inti dan aplikasi sendiri,
    // namun tetap izinkan paket SMS sistem (mis. com.android.mms) untuk SMS Bank.
    if (lower == 'android' ||
        lower == 'com.android.systemui' ||
        lower == 'com.android.settings' ||
        lower.startsWith('com.example.finances')) {
      return true;
    }
    return false;
  }

  TransactionModel? _processNotification({
    required String packageName,
    required String title,
    required String body,
    DateTime? now,
    bool emitCallback = true,
  }) {
    if (_shouldIgnorePackage(packageName)) return null;
    if (title.trim().isEmpty && body.trim().isEmpty) return null;

    debugPrint("Notifikasi Masuk: [$packageName] $title");

    final result = NotificationParserEngine.parseNotification(
      appOrSender: packageName,
      title: title,
      body: body,
    );
    if (result == null) return null;

    final current = now ?? DateTime.now();
    _recentSignatures.removeWhere(
      (_, seenAt) => current.difference(seenAt) > _dedupWindow,
    );
    final signature =
        '${packageName.toLowerCase()}|${result.source}|${result.type.name}|${result.amount.toStringAsFixed(0)}|${title.trim().toLowerCase()}|${body.trim().toLowerCase()}';
    if (_recentSignatures.containsKey(signature)) {
      debugPrint("Notifikasi duplikat diabaikan: $signature");
      return null;
    }
    _recentSignatures[signature] = current;

    final tx = result.toTransaction();
    debugPrint("Transaksi Ditemukan: ${tx.title} - ${tx.formattedAmount}");
    if (emitCallback) {
      _onTransactionDetected?.call(tx);
      _onForegroundToast?.call(tx);
    }
    return tx;
  }
}
