import 'package:local_auth/local_auth.dart';

/// Wrapper singleton untuk biometrik nyata via local_auth.
/// Support sidik jari, Face ID, dan PIN fallback.
class BiometricService {
  static final BiometricService instance = BiometricService._();
  BiometricService._();

  final LocalAuthentication _auth = LocalAuthentication();

  /// Cek apakah perangkat mendukung biometrik / PIN device.
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      return canCheck || supported;
    } catch (_) {
      return false;
    }
  }

  /// Picu dialog biometrik. Fallback ke PIN device jika biometrik tidak tersedia.
  /// Mengembalikan true jika berhasil diautentikasi.
  Future<bool> authenticate({
    String reason = 'Verifikasi identitas Anda untuk membuka Saku',
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false, // Izinkan fallback ke PIN device
          stickyAuth: true,     // Jangan batalkan saat app minimized
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
