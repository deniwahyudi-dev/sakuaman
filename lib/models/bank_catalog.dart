import 'package:flutter/cupertino.dart';
import 'wallet_account.dart';

/// Template Preset Katalog Bank & E-Wallet Resmi Indonesia
class BankTemplate {
  final String id;
  final String name;
  final String shortName;
  final String sourceKey;
  final int colorValue;
  final String iconKey; // 'building', 'creditcard', 'ewallet', 'cash'
  final String defaultRole;
  final String category; // 'Bank Konvensional', 'Bank Digital', 'Bank Syariah', 'E-Wallet', 'Tunai'

  const BankTemplate({
    required this.id,
    required this.name,
    required this.shortName,
    required this.sourceKey,
    required this.colorValue,
    required this.iconKey,
    required this.defaultRole,
    required this.category,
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

  WalletAccount toWalletAccount({
    required String accountNo,
    String? role,
    double initialBalance = 0.0,
    int? createdAtMs,
  }) {
    final nowMs = createdAtMs ?? DateTime.now().millisecondsSinceEpoch;
    final uniqueId = '${id}_$nowMs';
    final msStr = nowMs.toString();
    final fallbackDigits =
        msStr.length >= 4 ? msStr.substring(msStr.length - 4) : msStr.padLeft(4, '0');
    final isCash = iconKey == 'cash' || id == 'cash';
    final defaultAccountNo = isCash ? 'Dompet Fisik' : '•••• $fallbackDigits';
    return WalletAccount(
      id: uniqueId,
      name: name,
      sourceKey: sourceKey,
      accountNo: accountNo.trim().isEmpty ? defaultAccountNo : accountNo.trim(),
      role: (role != null && role.trim().isNotEmpty) ? role.trim() : defaultRole,
      initialBalance: initialBalance,
      colorValue: colorValue,
      iconKey: iconKey,
      createdAtMs: nowMs,
    );
  }

  static const List<BankTemplate> catalog = [
    // ── Bank Konvensional & BUMN ──
    BankTemplate(
      id: 'bca',
      name: 'Bank Central Asia (BCA)',
      shortName: 'BCA',
      sourceKey: 'BCA',
      colorValue: 0xFF005BAC,
      iconKey: 'building',
      defaultRole: 'Prioritas • Saldo Utama',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'mandiri',
      name: 'Bank Mandiri',
      shortName: 'Mandiri',
      sourceKey: 'Mandiri',
      colorValue: 0xFF0A3977,
      iconKey: 'creditcard',
      defaultRole: 'Tabungan Payroll',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'bri',
      name: 'Bank Rakyat Indonesia (BRI)',
      shortName: 'BRI',
      sourceKey: 'BRI',
      colorValue: 0xFF00529C,
      iconKey: 'building',
      defaultRole: 'Tabungan & Operasional',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'bni',
      name: 'Bank Negara Indonesia (BNI)',
      shortName: 'BNI',
      sourceKey: 'BNI',
      colorValue: 0xFFF15A24,
      iconKey: 'building',
      defaultRole: 'Rekening Transaksi',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'cimb',
      name: 'CIMB Niaga',
      shortName: 'CIMB',
      sourceKey: 'CIMB',
      colorValue: 0xFFED1C24,
      iconKey: 'creditcard',
      defaultRole: 'Tabungan & Valas',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'permata',
      name: 'Permata Bank',
      shortName: 'Permata',
      sourceKey: 'Permata',
      colorValue: 0xFF95C11F,
      iconKey: 'building',
      defaultRole: 'Tabungan Harian',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'danamon',
      name: 'Bank Danamon',
      shortName: 'Danamon',
      sourceKey: 'Danamon',
      colorValue: 0xFFFF6600,
      iconKey: 'building',
      defaultRole: 'Rekening Finansial',
      category: 'Bank Konvensional',
    ),
    BankTemplate(
      id: 'btn',
      name: 'Bank Tabungan Negara (BTN)',
      shortName: 'BTN',
      sourceKey: 'BTN',
      colorValue: 0xFF003B70,
      iconKey: 'building',
      defaultRole: 'Tabungan Hunian',
      category: 'Bank Konvensional',
    ),

    // ── Bank Digital ──
    BankTemplate(
      id: 'jago',
      name: 'Bank Jago',
      shortName: 'Jago',
      sourceKey: 'Jago',
      colorValue: 0xFFFFC72C,
      iconKey: 'creditcard',
      defaultRole: 'Kantong Utama',
      category: 'Bank Digital',
    ),
    BankTemplate(
      id: 'seabank',
      name: 'SeaBank Indonesia',
      shortName: 'SeaBank',
      sourceKey: 'SeaBank',
      colorValue: 0xFFFF5C26,
      iconKey: 'creditcard',
      defaultRole: 'Bunga Harian',
      category: 'Bank Digital',
    ),
    BankTemplate(
      id: 'blu',
      name: 'blu by BCA Digital',
      shortName: 'blu',
      sourceKey: 'blu',
      colorValue: 0xFF00ADEF,
      iconKey: 'creditcard',
      defaultRole: 'bluAccount',
      category: 'Bank Digital',
    ),
    BankTemplate(
      id: 'jenius',
      name: 'Jenius (BTPN)',
      shortName: 'Jenius',
      sourceKey: 'Jenius',
      colorValue: 0xFF00A3E0,
      iconKey: 'creditcard',
      defaultRole: 'Active Balance',
      category: 'Bank Digital',
    ),
    BankTemplate(
      id: 'allo',
      name: 'Allo Bank',
      shortName: 'Allo',
      sourceKey: 'Allo',
      colorValue: 0xFF6F2DBD,
      iconKey: 'creditcard',
      defaultRole: 'Allo Prime',
      category: 'Bank Digital',
    ),

    // ── Bank Syariah ──
    BankTemplate(
      id: 'bsi',
      name: 'Bank Syariah Indonesia (BSI)',
      shortName: 'BSI',
      sourceKey: 'BSI',
      colorValue: 0xFF00A39D,
      iconKey: 'building',
      defaultRole: 'Tabungan Mudharabah',
      category: 'Bank Syariah',
    ),
    BankTemplate(
      id: 'muamalat',
      name: 'Bank Muamalat',
      shortName: 'Muamalat',
      sourceKey: 'Muamalat',
      colorValue: 0xFF582C83,
      iconKey: 'building',
      defaultRole: 'Tabungan Hijrah',
      category: 'Bank Syariah',
    ),

    // ── E-Wallet & Dompet Digital ──
    BankTemplate(
      id: 'gopay',
      name: 'GoPay & E-Wallet',
      shortName: 'GoPay',
      sourceKey: 'GoPay',
      colorValue: 0xFF00AED6,
      iconKey: 'ewallet',
      defaultRole: 'E-Wallet Transaksi Harian',
      category: 'E-Wallet',
    ),
    BankTemplate(
      id: 'dana',
      name: 'DANA Indonesia',
      shortName: 'DANA',
      sourceKey: 'DANA',
      colorValue: 0xFF118EEA,
      iconKey: 'ewallet',
      defaultRole: 'Saldo Dompet DANA',
      category: 'E-Wallet',
    ),
    BankTemplate(
      id: 'ovo',
      name: 'OVO',
      shortName: 'OVO',
      sourceKey: 'OVO',
      colorValue: 0xFF4C3494,
      iconKey: 'ewallet',
      defaultRole: 'OVO Cash',
      category: 'E-Wallet',
    ),
    BankTemplate(
      id: 'shopeepay',
      name: 'ShopeePay',
      shortName: 'ShopeePay',
      sourceKey: 'ShopeePay',
      colorValue: 0xFFEE4D2D,
      iconKey: 'ewallet',
      defaultRole: 'Saldo ShopeePay',
      category: 'E-Wallet',
    ),
    BankTemplate(
      id: 'linkaja',
      name: 'LinkAja',
      shortName: 'LinkAja',
      sourceKey: 'LinkAja',
      colorValue: 0xFFE31E24,
      iconKey: 'ewallet',
      defaultRole: 'Dompet LinkAja',
      category: 'E-Wallet',
    ),

    // ── Kas & Tunai Fisik ──
    BankTemplate(
      id: 'cash',
      name: 'Uang Tunai / Cash',
      shortName: 'Cash',
      sourceKey: 'Manual',
      colorValue: 0xFF34C759,
      iconKey: 'cash',
      defaultRole: 'Kas Dompet Fisik',
      category: 'Kas & Tunai',
    ),
  ];
}
