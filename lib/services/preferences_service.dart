import 'package:shared_preferences/shared_preferences.dart';

/// Service Cache & Preferensi Lokal Saku
/// Menyimpan status tema (Dark / Light) dan riwayat onboarding tanpa overengineering.
class PreferencesService {
  static const String _keyHasSeenOnboarding = 'saku_has_seen_onboarding';
  static const String _keyIsMigrated = 'saku_is_migrated_to_sql';
  static const String _keyBiometricEnabled = 'saku_biometric_enabled';
  static const String _keyHideBalance = 'saku_hide_balance';
  static const String _keyScreenPrivacy = 'saku_screen_privacy_enabled';
  static const String _keyAutoNotifEnabled = 'saku_auto_notif_enabled';
  static const String _keyDisplayName = 'saku_profile_display_name';

  /// Ambil status Tema (Light Mode Only)
  static Future<bool> isDarkMode() async => false;

  /// Simpan status Tema (Light Mode Only)
  static Future<void> setDarkMode(bool isDark) async {}

  /// Cek apakah data sudah dimigrasi ke SQLite
  static Future<bool> isMigrated() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyIsMigrated) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Tandai migrasi selesai
  static Future<void> setMigrated(bool migrated) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsMigrated, migrated);
    } catch (_) {}
  }

  /// Cek apakah pengguna sudah pernah melihat layar sambutan/onboarding
  static Future<bool> hasSeenOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyHasSeenOnboarding) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Tandai onboarding telah selesai
  static Future<void> setOnboardingSeen(bool seen) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyHasSeenOnboarding, seen);
    } catch (_) {}
  }

  // ── BIOMETRIK ──

  static Future<bool> isBiometricEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyBiometricEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyBiometricEnabled, enabled);
    } catch (_) {}
  }

  // ── SAMARKAN SALDO ──

  static Future<bool> isBalanceHidden() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyHideBalance) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBalanceHidden(bool hidden) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyHideBalance, hidden);
    } catch (_) {}
  }

  // ── PRIVASI LAYAR (ANTI-SCREENSHOT / RECENTS) ──

  static Future<bool> isScreenPrivacyEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyScreenPrivacy) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setScreenPrivacyEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyScreenPrivacy, enabled);
    } catch (_) {}
  }

  // ── AUTO-DETECT NOTIFIKASI ──

  static Future<bool> isAutoNotifEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyAutoNotifEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setAutoNotifEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyAutoNotifEnabled, enabled);
    } catch (_) {}
  }

  // ── NAMA PROFIL LOKAL (TANPA LOGIN) ──

  static Future<String?> getDisplayName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_keyDisplayName)?.trim();
      return (val != null && val.isNotEmpty) ? val : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setDisplayName(String name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = name.trim();
      if (trimmed.isEmpty) {
        await prefs.remove(_keyDisplayName);
      } else {
        await prefs.setString(_keyDisplayName, trimmed);
      }
    } catch (_) {}
  }
}
