import 'package:flutter/cupertino.dart';
import '../models/transaction.dart';

class WalletAccount {
  final String id;
  final String name;
  final String sourceKey;
  final String accountNo;
  final String role;
  final double initialBalance;
  final int colorValue;
  final String iconKey;
  final int? createdAtMs;

  const WalletAccount({
    required this.id,
    required this.name,
    required this.sourceKey,
    required this.accountNo,
    required this.role,
    this.initialBalance = 0.0,
    required this.colorValue,
    required this.iconKey,
    this.createdAtMs,
  });

  Color get color => Color(colorValue);

  bool get isCashWallet {
    final key = sourceKey.toLowerCase().trim();
    return id == 'cash' || iconKey == 'cash' || key == 'manual' || key == 'cash';
  }

  /// True jika `accountNo` berisi nomor rekening / nomor HP e-wallet asli (>= 6 digit)
  /// yang layak disalin — bukan teks placeholder `•••• xxxx`, label teks, atau Tunai.
  bool get hasRealAccountNumber {
    if (isCashWallet) return false;
    final trimmed = accountNo.trim();
    if (trimmed.isEmpty || trimmed.contains('•')) return false;
    if (!RegExp(r'^[\d\s\-+]+$').hasMatch(trimmed)) return false;
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    return digitsOnly.length >= 6;
  }

  /// Nomor asli bersih tanpa spasi/strip untuk disalin ke clipboard saat transfer.
  String get copyableAccountNumber =>
      accountNo.replaceAll(RegExp(r'[\s\-]'), '').trim();

  /// Tampilan aman di kartu/daftar (`•••• 4 digit terakhir` jika nomor panjang asli).
  String get maskedAccountNo {
    if (!hasRealAccountNumber) return accountNo;
    final digitsOnly = accountNo.replaceAll(RegExp(r'\D'), '');
    return '•••• ${digitsOnly.substring(digitsOnly.length - 4)}';
  }

  IconData get icon {
    switch (iconKey) {
      case 'building':
        return CupertinoIcons.building_2_fill;
      case 'creditcard':
        return CupertinoIcons.creditcard_fill;
      case 'ewallet':
        return CupertinoIcons.money_dollar_circle_fill;
      case 'cash':
      default:
        return CupertinoIcons.money_dollar;
    }
  }

  double calculateBalance(
    List<TransactionModel> transactions, {
    List<WalletAccount>? allWallets,
  }) {
    double balance = initialBalance;
    for (final tx in transactions) {
      if (_includesTransaction(tx, allWallets: allWallets)) {
        if (tx.type == TransactionType.income) {
          balance += tx.amount;
        } else {
          balance -= tx.amount;
        }
      }
    }
    return balance;
  }

  List<TransactionModel> getTransactions(
    List<TransactionModel> transactions, {
    List<WalletAccount>? allWallets,
  }) {
    return transactions
        .where((tx) => _includesTransaction(tx, allWallets: allWallets))
        .toList();
  }

  bool _includesTransaction(
    TransactionModel tx, {
    List<WalletAccount>? allWallets,
  }) {
    if (createdAtMs != null && tx.date.millisecondsSinceEpoch < createdAtMs!) {
      return false;
    }
    if (!_matches(tx.source)) return false;

    // Jika dompet gabungan bawaan GoPay & E-Wallet ("ewallet") hidup berdampingan
    // dengan dompet khusus (mis. ShopeePay / DANA / OVO / LinkAja), jangan ikut
    // memotong saldo ganda atas transaksi yang sudah dimiliki dompet khusus tersebut.
    if (id == 'ewallet' && allWallets != null) {
      final claimedByDedicatedWallet = allWallets.any(
        (other) =>
            other.id != id &&
            !other.isCashWallet &&
            other._includesTransaction(tx),
      );
      if (claimedByDedicatedWallet) return false;
    }
    return true;
  }

  static bool _hasWordToken(String text, String token) {
    if (token.isEmpty) return false;
    return RegExp(
      '(?:^|[^a-z0-9])${RegExp.escape(token)}(?:\$|[^a-z0-9])',
    ).hasMatch(text);
  }

  static const Map<String, List<String>> _providerAliases = {
    'manual': ['manual', 'cash', 'tunai'],
    'bca': ['bca', 'mybca', 'flazz'],
    'mandiri': ['mandiri', 'livin'],
    'bri': ['bri', 'brimo', 'brizzi'],
    'bni': ['bni', 'wondr'],
    'cimb': ['cimb', 'octo'],
    'permata': ['permata', 'permatamobile', 'permatame'],
    'danamon': ['danamon', 'dbank'],
    'btn': ['btn'],
    'jago': ['jago'],
    'seabank': ['seabank'],
    'blu': ['blu', 'bcadigital'],
    'jenius': ['jenius', 'btpn'],
    'allo': ['allo'],
    'bsi': ['bsi', 'byond'],
    'muamalat': ['muamalat', 'mdin'],
    'gopay': ['gopay', 'gojek'],
    'dana': ['dana'],
    'ovo': ['ovo'],
    'shopeepay': ['shopeepay', 'shopee', 'spay'],
    'shopee': ['shopeepay', 'shopee', 'spay'],
    'linkaja': ['linkaja'],
  };

  static bool _matchesProviderKey(String sourceText, String rawKey) {
    final s = sourceText.toLowerCase().trim();
    final key = rawKey.toLowerCase().trim();
    if (s.isEmpty || key.isEmpty) return false;
    if (s == key) return true;
    final aliases = _providerAliases[key];
    if (aliases != null) {
      return aliases.any((alias) => _hasWordToken(s, alias));
    }
    return _hasWordToken(s, key);
  }

  /// Memetakan `detectedSource` (mis. `'SeaBank'`, `'DANA'`, `'BCA'`) dari notifikasi
  /// ke `sourceKey` dompet paling spesifik tanpa merusak isolasi multi-kartu (`· xxxx`).
  static String resolveMatchingWalletSource(
    String detectedSource,
    List<WalletAccount> wallets,
  ) {
    final detected = detectedSource.trim();
    if (detected.isEmpty || detected == 'Bank / E-Wallet') {
      return detectedSource;
    }

    final untaggedCandidates = <WalletAccount>[];
    final taggedCandidates = <WalletAccount>[];

    for (final w in wallets) {
      if (w.isCashWallet || w.id == 'ewallet') continue;
      final rawKey = w.sourceKey.trim();
      final baseKey = rawKey.split(' · ').first.trim();
      if (!_matchesProviderKey(detected, baseKey)) continue;
      if (rawKey.toLowerCase().contains(' · ')) {
        taggedCandidates.add(w);
      } else {
        untaggedCandidates.add(w);
      }
    }

    if (untaggedCandidates.isNotEmpty) {
      return untaggedCandidates.first.sourceKey;
    }
    if (taggedCandidates.length == 1) {
      return taggedCandidates.single.sourceKey;
    }
    return detectedSource;
  }

  bool _matches(String source) {
    final s = source.toLowerCase().trim();
    final key = sourceKey.toLowerCase().trim();
    if (s.isEmpty || key.isEmpty) return false;
    if (s == key) return true;

    // Kartu tambahan bertag spesifik (mis. "bca · 4512") hanya cocok sumber identik
    if (key.contains(' · ')) {
      return s == key;
    }
    // Transaksi milik sub-kartu bertag tidak boleh ikut memotong kartu utama
    if (s.contains(' · ')) {
      return false;
    }

    // Dompet "GoPay & E-Wallet" bawaan menampung varian e-wallet umum
    if (id == 'ewallet') {
      return _hasWordToken(s, 'gopay') ||
          _hasWordToken(s, 'shopee') ||
          _hasWordToken(s, 'shopeepay') ||
          _hasWordToken(s, 'spay') ||
          _hasWordToken(s, 'dana') ||
          _hasWordToken(s, 'ovo') ||
          _hasWordToken(s, 'linkaja');
    }

    return _matchesProviderKey(s, key);
  }

  WalletAccount copyWith({
    String? id,
    String? name,
    String? sourceKey,
    String? accountNo,
    String? role,
    double? initialBalance,
    int? colorValue,
    String? iconKey,
    int? createdAtMs,
  }) {
    return WalletAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      sourceKey: sourceKey ?? this.sourceKey,
      accountNo: accountNo ?? this.accountNo,
      role: role ?? this.role,
      initialBalance: initialBalance ?? this.initialBalance,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sourceKey': sourceKey,
        'accountNo': accountNo,
        'role': role,
        'initialBalance': initialBalance,
        'colorValue': colorValue,
        'iconKey': iconKey,
        if (createdAtMs != null) 'createdAtMs': createdAtMs,
      };

  static int? _inferCreatedAtMs(String id) {
    final m = RegExp(r'_(\d{13})$').firstMatch(id);
    return m != null ? int.tryParse(m.group(1)!) : null;
  }

  factory WalletAccount.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    return WalletAccount(
      id: id,
      name: json['name'] as String,
      sourceKey: json['sourceKey'] as String,
      accountNo: json['accountNo'] as String,
      role: json['role'] as String,
      initialBalance: (json['initialBalance'] as num?)?.toDouble() ?? 0.0,
      colorValue: json['colorValue'] as int? ?? 0xFF007AFF,
      iconKey: json['iconKey'] as String? ?? 'creditcard',
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ??
          _inferCreatedAtMs(id),
    );
  }

  static List<WalletAccount> get defaultWallets => [
        const WalletAccount(
          id: 'bca',
          name: 'Bank Central Asia (BCA)',
          sourceKey: 'BCA',
          accountNo: '•••• 8821',
          role: 'Prioritas • Saldo Utama',
          initialBalance: 0.0,
          colorValue: 0xFF007AFF,
          iconKey: 'building',
        ),
        const WalletAccount(
          id: 'mandiri',
          name: 'Bank Mandiri',
          sourceKey: 'Mandiri',
          accountNo: '•••• 3491',
          role: 'Tabungan Payroll',
          initialBalance: 0.0,
          colorValue: 0xFFFF9500,
          iconKey: 'creditcard',
        ),
        const WalletAccount(
          id: 'ewallet',
          name: 'GoPay & E-Wallet',
          sourceKey: 'GoPay',
          accountNo: '•••• 0812',
          role: 'E-Wallet Transaksi Harian',
          initialBalance: 0.0,
          colorValue: 0xFF34C759,
          iconKey: 'ewallet',
        ),
        const WalletAccount(
          id: 'cash',
          name: 'Uang Tunai / Cash',
          sourceKey: 'Manual',
          accountNo: 'Dompet Fisik',
          role: 'Kas Tunai Pribadi',
          initialBalance: 0.0,
          colorValue: 0xFF5856D6,
          iconKey: 'cash',
        ),
      ];
}
