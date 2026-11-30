import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wallet_account.dart';

class WalletStorage {
  static const _baseKey = 'user_wallets';

  static String _getKey(String? userId) =>
      userId != null && userId.isNotEmpty ? '${_baseKey}_$userId' : _baseKey;

  static Future<List<WalletAccount>> load([String? userId]) async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_getKey(userId));

    if (data == null) {
      return WalletAccount.defaultWallets;
    }

    try {
      final List<dynamic> jsonList = json.decode(data) as List<dynamic>;
      final list = jsonList
          .map((json) => WalletAccount.fromJson(json as Map<String, dynamic>))
          .toList();

      // Bersihkan angka dummy template lama (34jt, 12jt, dll) ke 0.0
      bool hasDummy = false;
      final cleaned = list.map((w) {
        if (w.initialBalance == 34250000.0 ||
            w.initialBalance == 12800000.0 ||
            w.initialBalance == 1450000.0 ||
            w.initialBalance == 500000.0) {
          hasDummy = true;
          return w.copyWith(initialBalance: 0.0);
        }
        return w;
      }).toList();

      if (hasDummy) {
        await save(cleaned, userId);
        return cleaned;
      }
      return list;
    } catch (_) {
      return WalletAccount.defaultWallets;
    }
  }

  static Future<void> save(List<WalletAccount> wallets, [String? userId]) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = wallets.map((w) => w.toJson()).toList();
    await prefs.setString(_getKey(userId), json.encode(jsonList));
  }

  static Future<void> updateInitialBalance(
    String walletId,
    double newInitialBalance, [
    String? userId,
  ]) async {
    final wallets = await load(userId);
    final updated = wallets.map((w) {
      if (w.id == walletId) {
        return w.copyWith(initialBalance: newInitialBalance);
      }
      return w;
    }).toList();
    await save(updated, userId);
  }

  static Future<void> addWallet(WalletAccount wallet, [String? userId]) async {
    final wallets = await load(userId);
    wallets.add(wallet);
    await save(wallets, userId);
  }

  static Future<void> deleteWallet(String walletId, [String? userId]) async {
    final wallets = await load(userId);
    wallets.removeWhere((w) => w.id == walletId);
    await save(wallets, userId);
  }
}
