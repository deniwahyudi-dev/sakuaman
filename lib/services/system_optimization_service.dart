import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SystemOptimizationStatus {
  final String manufacturer;
  final String brand;
  final String model;
  final int sdkInt;
  final bool isIgnoringBatteryOptimizations;
  final bool isScreenPrivacyEnabled;
  final bool isAndroidNative;

  const SystemOptimizationStatus({
    required this.manufacturer,
    required this.brand,
    required this.model,
    required this.sdkInt,
    required this.isIgnoringBatteryOptimizations,
    required this.isScreenPrivacyEnabled,
    required this.isAndroidNative,
  });

  static const SystemOptimizationStatus fallback = SystemOptimizationStatus(
    manufacturer: '',
    brand: '',
    model: '',
    sdkInt: 0,
    isIgnoringBatteryOptimizations: false,
    isScreenPrivacyEnabled: false,
    isAndroidNative: false,
  );

  String get normalizedBrandKey {
    final combined = '$manufacturer $brand'.toLowerCase();
    if (combined.contains('xiaomi') ||
        combined.contains('redmi') ||
        combined.contains('poco')) {
      return 'xiaomi';
    }
    if (combined.contains('samsung')) return 'samsung';
    if (combined.contains('oppo') ||
        combined.contains('realme') ||
        combined.contains('oneplus')) {
      return 'oppo';
    }
    if (combined.contains('vivo') || combined.contains('iqoo')) return 'vivo';
    return 'other';
  }

  String get displayDeviceLabel {
    final parts = <String>[
      if (manufacturer.trim().isNotEmpty) manufacturer.trim(),
      if (model.trim().isNotEmpty) model.trim(),
    ];
    return parts.isEmpty ? 'Perangkat Android' : parts.join(' ');
  }
}

/// Bridge native Android untuk status penghemat daya, autostart OEM, dan FLAG_SECURE.
class SystemOptimizationService {
  SystemOptimizationService._();
  static const MethodChannel _channel =
      MethodChannel('com.sakuaman/system_optimization');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<SystemOptimizationStatus> getStatus() async {
    if (!_isAndroid) return SystemOptimizationStatus.fallback;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getSystemOptimizationStatus',
      );
      if (raw == null) return SystemOptimizationStatus.fallback;
      return SystemOptimizationStatus(
        manufacturer: (raw['manufacturer'] as String?) ?? '',
        brand: (raw['brand'] as String?) ?? '',
        model: (raw['model'] as String?) ?? '',
        sdkInt: (raw['sdkInt'] as int?) ?? 0,
        isIgnoringBatteryOptimizations:
            (raw['isIgnoringBatteryOptimizations'] as bool?) ?? false,
        isScreenPrivacyEnabled:
            (raw['isScreenPrivacyEnabled'] as bool?) ?? false,
        isAndroidNative: true,
      );
    } catch (_) {
      return SystemOptimizationStatus.fallback;
    }
  }

  static Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!_isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>(
            'requestIgnoreBatteryOptimizations',
          )) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Mengembalikan `'autostart'`, `'app_info'`, atau `null` jika gagal membuka.
  static Future<String?> openAutoStartSettings() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('openAutoStartSettings');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> openAppInfoSettings() async {
    if (!_isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('openAppInfoSettings')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setScreenPrivacy(bool enabled) async {
    if (!_isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>(
            'setScreenPrivacy',
            <String, dynamic>{'enabled': enabled},
          )) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
