import 'package:flutter/foundation.dart';

/// Singleton ValueNotifier global untuk visibilitas saldo di seluruh app.
/// true  = saldo terlihat (default)
/// false = saldo tersembunyi (Samarkan Saldo aktif)
class BalanceVisibility {
  BalanceVisibility._();

  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(true);

  /// Inisialisasi state awal dari SharedPreferences (dipanggil di main()).
  static void init(bool visible) => notifier.value = visible;

  static bool get isVisible => notifier.value;

  static void setVisible(bool visible) => notifier.value = visible;
}
