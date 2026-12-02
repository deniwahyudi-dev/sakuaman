import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wallet_account.dart';

class WalletStorage {
  static const _baseKey = 'user_wallets';
  static const _dummyMigratedPrefix = 'user_wallets_dummy_migrated_v2';

  static String _getKey(String? userId) =>
      userId != null && userId.isNotEmpty ? '${_baseKey}_$userId' : _baseKey;

  static String _getMigrationKey(String? userId) =>
      userId != null && userId.isNotEmpty
          ? '${_dummyMigratedPrefix}_$userId'
          : _dummyMigratedPrefix;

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

      // Migrasi satu kali untuk membersihkan saldo dummy template lama (bukan saldo input user seperti Rp 500.000)
      final migKey = _getMigrationKey(userId);
      if (prefs.getBool(migKey) != true) {
        const legacyDefaultIds = {'bca', 'mandiri', 'ewallet', 'cash'};
        bool hasDummy = false;
        final cleaned = list.map((w) {
          if (legacyDefaultIds.contains(w.id) &&
              (w.initialBalance == 34250000.0 ||
                  w.initialBalance == 12800000.0 ||
                  w.initialBalance == 1450000.0)) {
            hasDummy = true;
            return w.copyWith(initialBalance: 0.0);
          }
          return w;
        }).toList();

        if (hasDummy) {
          await save(cleaned, userId);
        }
        await prefs.setBool(migKey, true);
        if (hasDummy) return cleaned;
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

  static Future<void> updateAccountNo(
    String walletId,
    String newAccountNo, [
    String? userId,
  ]) async {
    final wallets = await load(userId);
    final cleaned = newAccountNo.trim();
    final updated = wallets.map((w) {
      if (w.id == walletId) {
        String resolved = cleaned;
        if (resolved.isEmpty) {
          if (w.isCashWallet) {
            resolved = 'Dompet Fisik';
          } else {
            final msMatch = RegExp(r'(\d{4})$').firstMatch(w.id);
            final fallback = msMatch != null
                ? msMatch.group(1)!
                : (DateTime.now().millisecondsSinceEpoch % 10000)
                    .toString()
                    .padLeft(4, '0');
            resolved = '•••• $fallback';
          }
        }
        return w.copyWith(accountNo: resolved);
      }
      return w;
    }).toList();
    await save(updated, userId);
  }

  static Future<void> addWallet(WalletAccount wallet, [String? userId]) async {
    final wallets = await load(userId);
    var resolvedWallet = wallet;

    // Jika bank/e-wallet dengan sourceKey yang sama sudah ada, pisahkan tag sumbernya
    // agar mutasi baru antara kartu ke-1 dan ke-2 tidak saling memotong saldo.
    final normalizedKey = wallet.sourceKey.toLowerCase().trim();
    final hasDuplicateSource = !normalizedKey.contains(' · ') &&
        wallets.any((w) => w.sourceKey.toLowerCase().trim() == normalizedKey);
    if (hasDuplicateSource) {
      final cleanedTag = wallet.maskedAccountNo
          .replaceAll('•', '')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ');
      final baseSuffix = cleanedTag.isNotEmpty
          ? (cleanedTag.length > 12 ? cleanedTag.substring(0, 12).trim() : cleanedTag)
          : '${wallets.length + 1}';
      var candidateKey = '${wallet.sourceKey} · $baseSuffix';
      if (wallets.any((w) =>
          w.sourceKey.toLowerCase().trim() == candidateKey.toLowerCase())) {
        candidateKey = '${wallet.sourceKey} · ${wallets.length + 1}';
      }
      resolvedWallet = wallet.copyWith(sourceKey: candidateKey);
    }

    wallets.add(resolvedWallet);
    await save(wallets, userId);
  }

  static Future<void> deleteWallet(String walletId, [String? userId]) async {
    final wallets = await load(userId);
    wallets.removeWhere((w) => w.id == walletId);
    await save(wallets, userId);
  }
}
