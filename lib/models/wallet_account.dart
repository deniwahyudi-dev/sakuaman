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

  const WalletAccount({
    required this.id,
    required this.name,
    required this.sourceKey,
    required this.accountNo,
    required this.role,
    this.initialBalance = 0.0,
    required this.colorValue,
    required this.iconKey,
  });

  Color get color => Color(colorValue);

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

  double calculateBalance(List<TransactionModel> transactions) {
    double balance = initialBalance;
    for (final tx in transactions) {
      if (_matches(tx.source)) {
        if (tx.type == TransactionType.income) {
          balance += tx.amount;
        } else {
          balance -= tx.amount;
        }
      }
    }
    return balance;
  }

  List<TransactionModel> getTransactions(List<TransactionModel> transactions) {
    return transactions.where((tx) => _matches(tx.source)).toList();
  }

  bool _matches(String source) {
    final s = source.toLowerCase().trim();
    final key = sourceKey.toLowerCase().trim();
    if (s == key || s.contains(key) || key.contains(s)) return true;

    // Kelompokkan e-wallet populer jika akun bertipe e-wallet
    if (key == 'gopay' || key.contains('wallet')) {
      return s.contains('gopay') ||
          s.contains('shopee') ||
          s.contains('dana') ||
          s.contains('ovo');
    }
    return false;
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
      };

  factory WalletAccount.fromJson(Map<String, dynamic> json) => WalletAccount(
        id: json['id'] as String,
        name: json['name'] as String,
        sourceKey: json['sourceKey'] as String,
        accountNo: json['accountNo'] as String,
        role: json['role'] as String,
        initialBalance: (json['initialBalance'] as num?)?.toDouble() ?? 0.0,
        colorValue: json['colorValue'] as int? ?? 0xFF007AFF,
        iconKey: json['iconKey'] as String? ?? 'creditcard',
      );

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
