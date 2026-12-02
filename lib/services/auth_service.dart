import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/user.dart';
import 'database_service.dart';
import 'preferences_service.dart';

class AuthService {
  static final AuthService instance = AuthService._init();
  AuthService._init();

  static const String _keyUserId = 'logged_in_user_id';

  // Trivial hash because "crypto gak usah" was requested
  String _hashPassword(String password) {
    return base64Encode(utf8.encode(password.split('').reversed.join('')));
  }

  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    if (name.isEmpty) return 'Nama tidak boleh kosong';
    if (email.isEmpty || !email.contains('@')) return 'Email tidak valid';
    if (password.length < 8) return 'Password minimal 8 karakter';

    final existingUser = await DatabaseService.instance.getUserByEmail(email);
    if (existingUser != null) return 'Email sudah terdaftar';

    final id = const Uuid().v4();
    final user = UserModel(
      id: id,
      name: name,
      email: email,
      password: _hashPassword(password),
      createdAt: DateTime.now().toIso8601String(),
    );

    await DatabaseService.instance.insertUser(user.toJson());
    
    // Migrate old local data to first user
    await DatabaseService.instance.migrateTransactionsToUser(id);

    return null; // Success
  }

  Future<String?> login({
    required String email,
    required String password,
  }) async {
    final userData = await DatabaseService.instance.getUserByEmail(email);
    if (userData == null) return 'Email tidak ditemukan';

    final user = UserModel.fromJson(userData);
    if (user.password != _hashPassword(password)) return 'Password salah';

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserId, user.id);
    
    return null; // Success
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserId);
  }

  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString(_keyUserId);
    if (userId == null) return null;

    final userData = await DatabaseService.instance.getUserById(userId);
    if (userData == null) return null;

    return UserModel.fromJson(userData);
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyUserId);
  }

  /// Memastikan profil lokal 100% offline selalu tersedia tanpa layar login.
  /// Tetap menjaga ID & data akun lama bila user sebelumnya sudah pernah masuk.
  Future<UserModel> ensureLocalUser() async {
    final savedDisplayName = await PreferencesService.getDisplayName();
    const localId = 'local_user';
    final prefs = await SharedPreferences.getInstance();

    try {
      final existing = await getCurrentUser();
      if (existing != null) {
        if (savedDisplayName != null && savedDisplayName != existing.name) {
          return UserModel(
            id: existing.id,
            name: savedDisplayName,
            email: existing.email,
            password: existing.password,
            createdAt: existing.createdAt,
          );
        }
        return existing;
      }

      final existingLocal = await DatabaseService.instance.getUserById(localId);
      final name = savedDisplayName ??
          (existingLocal?['name'] as String?)?.trim() ??
          'Pengguna Saku';

      if (existingLocal == null) {
        final user = UserModel(
          id: localId,
          name: name,
          email: 'local@sakuaman.app',
          password: '',
          createdAt: DateTime.now().toIso8601String(),
        );
        try {
          await DatabaseService.instance.insertUser(user.toJson());
        } on DatabaseException catch (_) {
          // Abaikan jika local_user baru dibuat bersamaan
        }
        await DatabaseService.instance.migrateTransactionsToUser(localId);
      }

      await prefs.setString(_keyUserId, localId);
      final resolved = await DatabaseService.instance.getUserById(localId);
      if (resolved != null) {
        return UserModel.fromJson(resolved);
      }
      return UserModel(
        id: localId,
        name: name,
        email: 'local@sakuaman.app',
        password: '',
        createdAt: DateTime.now().toIso8601String(),
      );
    } on StateError catch (_) {
      // Fallback bersih saat sqflite databaseFactory belum diinisialisasi (widget test)
      await prefs.setString(_keyUserId, localId);
      return UserModel(
        id: localId,
        name: savedDisplayName ?? 'Pengguna Saku',
        email: 'local@sakuaman.app',
        password: '',
        createdAt: DateTime.now().toIso8601String(),
      );
    }
  }

  /// Memperbarui nama tampilan lokal (dipakai Beranda "Halo, ..." & kartu Pengaturan).
  Future<void> updateLocalDisplayName(String newName, {String? userId}) async {
    final trimmed = newName.trim();
    await PreferencesService.setDisplayName(trimmed);
    final effectiveName = trimmed.isNotEmpty ? trimmed : 'Pengguna Saku';
    try {
      final prefs = await SharedPreferences.getInstance();
      final targetId = userId ?? prefs.getString(_keyUserId);
      if (targetId != null && targetId.isNotEmpty) {
        await DatabaseService.instance.updateUserName(targetId, effectiveName);
      }
    } catch (_) {}
  }
}
