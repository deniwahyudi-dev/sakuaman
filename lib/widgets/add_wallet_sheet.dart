import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/bank_catalog.dart';
import '../models/wallet_account.dart';
import '../services/wallet_storage.dart';
import 'bouncy_touch_wrapper.dart';
import 'bank_logo_badge.dart';
import 'floating_glass_sheet.dart';

/// Modal Sheet Apple VisionOS untuk Menambah Rekening / E-Wallet Baru
/// Fitur:
/// - Pencarian Cepat Katalog 18+ Bank Resmi Indonesia
/// - Filter Kategori (Bank BUMN, Digital, Syariah, E-Wallet, Tunai)
/// - Konfigurasi No Rekening & Saldo Awal dengan Custom FinTech Numpad
class AddWalletSheet extends StatefulWidget {
  final String? userId;
  final bool isDark;
  final VoidCallback? onWalletAdded;
  final bool embeddedInGlass;

  const AddWalletSheet({
    super.key,
    this.userId,
    required this.isDark,
    this.onWalletAdded,
    this.embeddedInGlass = false,
  });

  static Future<void> show(
    BuildContext context, {
    String? userId,
    required bool isDark,
    VoidCallback? onWalletAdded,
  }) {
    return FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Tambah Rekening',
      maxHeightFraction: 0.86,
      builder: (_, _) => AddWalletSheet(
        userId: userId,
        isDark: isDark,
        onWalletAdded: onWalletAdded,
        embeddedInGlass: true,
      ),
    );
  }

  @override
  State<AddWalletSheet> createState() => _AddWalletSheetState();
}

class _AddWalletSheetState extends State<AddWalletSheet> {
  BankTemplate? _selectedBank;
  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  late final TextEditingController _accountNoController;
  String _digits = '';
  List<WalletAccount> _existingWallets = const [];

  final List<String> _categories = [
    'Semua',
    'Bank Konvensional',
    'Bank Digital',
    'Bank Syariah',
    'E-Wallet',
    'Kas & Tunai',
  ];

  @override
  void initState() {
    super.initState();
    _accountNoController = TextEditingController();
    _loadExistingWallets();
  }

  Future<void> _loadExistingWallets() async {
    final loaded = await WalletStorage.load(widget.userId);
    if (mounted) {
      setState(() => _existingWallets = loaded);
    }
  }

  bool _hasExistingBank(BankTemplate bank) {
    final key = bank.sourceKey.toLowerCase().trim();
    return _existingWallets.any((w) {
      final wk = w.sourceKey.toLowerCase().trim();
      return wk == key || wk.startsWith('$key · ');
    });
  }

  @override
  void dispose() {
    _accountNoController.dispose();
    super.dispose();
  }

  List<BankTemplate> get _filteredBanks {
    return BankTemplate.catalog.where((bank) {
      final matchesSearch = bank.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          bank.shortName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          bank.sourceKey.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCategory = _selectedCategory == 'Semua' || bank.category == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  double get _currentAmount {
    if (_digits.isEmpty) return 0.0;
    return double.tryParse(_digits) ?? 0.0;
  }

  String get _formattedDisplay {
    final amount = _currentAmount;
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount);
  }

  void _onKeyPress(String key) {
    HapticFeedback.lightImpact();
    setState(() {
      if (key == 'backspace') {
        if (_digits.isNotEmpty) {
          _digits = _digits.substring(0, _digits.length - 1);
        }
      } else if (key == '000') {
        if (_digits.isNotEmpty && _digits != '0' && _digits.length <= 9) {
          _digits += '000';
        }
      } else {
        if (_digits == '0') {
          _digits = key;
        } else if (_digits.length < 12) {
          _digits += key;
        }
      }
    });
  }

  void _addPreset(double increment) {
    HapticFeedback.lightImpact();
    setState(() {
      final updated = (_currentAmount + increment).clamp(0.0, 999999999999.0);
      _digits = updated.toInt().toString();
    });
  }

  void _resetAmount() {
    HapticFeedback.selectionClick();
    setState(() {
      _digits = '';
    });
  }

  Future<void> _saveWallet() async {
    if (_selectedBank == null) return;
    HapticFeedback.mediumImpact();

    final bank = _selectedBank!;
    final customAccountNo = _accountNoController.text.trim();
    final newWallet = bank.toWalletAccount(
      accountNo: customAccountNo,
      initialBalance: _currentAmount,
    );

    await WalletStorage.addWallet(newWallet, widget.userId);
    widget.onWalletAdded?.call();

    if (!mounted) return;

    FloatingGlassSheet.close(context, fast: true);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(CupertinoIcons.checkmark_circle_fill,
                color: Color(0xFF34C759), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "Rekening ${newWallet.name} berhasil ditambahkan!",
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF64748B);

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: _selectedBank == null
          ? _buildStepSelectBank(textColor, secondaryTextColor, isDark)
          : _buildStepConfigureWallet(textColor, secondaryTextColor, isDark),
    );

    if (widget.embeddedInGlass) {
      return content;
    }

    return RepaintBoundary(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(
            top: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE5E5EA),
              width: 1.0,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.12),
              blurRadius: 30,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: content,
        ),
      ),
    );
  }

  // ── STEP 1: PILIH DARI KATALOG BANK RESMI ──
  Widget _buildStepSelectBank(Color textColor, Color secondaryTextColor, bool isDark) {
    final filtered = _filteredBanks;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Handle
        Center(
          child: Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(
              color: secondaryTextColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Pilih Bank / Dompet",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Bebas typo • Warna & icon otomatis sesuai",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Search Bar
        Container(
          height: 40,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.07)
                : const Color(0xFF0F172A).withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            onChanged: (val) => setState(() => _searchQuery = val),
            style: TextStyle(color: textColor, fontSize: 13.5),
            decoration: InputDecoration(
              prefixIcon: Icon(CupertinoIcons.search,
                  color: secondaryTextColor, size: 16),
              hintText: "Cari bank (BCA, Mandiri, BRI, Jago...)",
              hintStyle: TextStyle(
                color: secondaryTextColor.withValues(alpha: 0.6),
                fontSize: 13,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: _categories.map((cat) {
              final isSelected = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: BouncyTouchWrapper(
                  scaleFactor: 0.94,
                  onTap: () => setState(() => _selectedCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF007AFF)
                          : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        color: isSelected ? Colors.white : secondaryTextColor,
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 12),

        // Bank List View
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.building_2_fill,
                          size: 36, color: secondaryTextColor.withValues(alpha: 0.3)),
                      const SizedBox(height: 8),
                      Text(
                        "Bank '$_searchQuery' tidak ditemukan",
                        style: TextStyle(color: secondaryTextColor, fontSize: 13),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    thickness: 0.5,
                    color: isDark ? Colors.white10 : Colors.black12,
                    indent: 52,
                  ),
                  itemBuilder: (context, index) {
                    final bank = filtered[index];
                    final alreadyExists = _hasExistingBank(bank);
                    return BouncyTouchWrapper(
                      scaleFactor: 0.98,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedBank = bank;
                          _accountNoController.clear();
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            BankLogoBadge(
                              bankKey: bank.sourceKey,
                              name: bank.name,
                              color: bank.color,
                              size: 38,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bank.name,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    alreadyExists
                                        ? "${bank.shortName} • Sudah ada di dompet"
                                        : "${bank.shortName} • ${bank.category}",
                                    style: TextStyle(
                                      color: secondaryTextColor,
                                      fontSize: 11.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              CupertinoIcons.chevron_forward,
                              color: secondaryTextColor.withValues(alpha: 0.4),
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ── STEP 2: KONFIGURASI SALDO AWAL DENGAN NUMPAD INSTAN ──
  Widget _buildStepConfigureWallet(Color textColor, Color secondaryTextColor, bool isDark) {
    final bank = _selectedBank!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Handle
        Center(
          child: Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(
              color: secondaryTextColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Header dengan Back Button
        Row(
          children: [
            BouncyTouchWrapper(
              scaleFactor: 0.90,
              onTap: () => setState(() => _selectedBank = null),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(CupertinoIcons.chevron_back, color: textColor, size: 15),
              ),
            ),
            const SizedBox(width: 10),
            BankLogoBadge(
              bankKey: bank.sourceKey,
              name: bank.name,
              color: bank.color,
              size: 40,
              showShadow: true,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bank.name,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    "Atur Saldo Awal",
                    style: TextStyle(color: secondaryTextColor, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Flexible(
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Input Label / Peran (Opsional)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFF0F172A).withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.tag_fill, size: 15, color: bank.color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _accountNoController,
                          style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: bank.iconKey == 'cash'
                                ? "Label dompet (opsional, mis. Dompet Utama)"
                                : (_hasExistingBank(bank)
                                    ? "No. rekening / HP atau label pembeda (opsional)"
                                    : "No. rekening / HP e-wallet (opsional, untuk salin)"),
                            hintStyle: TextStyle(color: secondaryTextColor.withValues(alpha: 0.6), fontSize: 12),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Hero Amount Card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFF0F172A).withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06),
                      width: 1.0,
                    ),
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "SALDO PEMBUKA",
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (_digits.isNotEmpty)
                      BouncyTouchWrapper(
                        scaleFactor: 0.92,
                        onTap: _resetAmount,
                        child: Text(
                          "Reset",
                          style: TextStyle(
                            color: const Color(0xFFFF3B30).withValues(alpha: 0.9),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formattedDisplay,
                    style: TextStyle(
                      color: _digits.isEmpty ? secondaryTextColor.withValues(alpha: 0.4) : textColor,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (_hasExistingBank(bank)) ...[
                  const SizedBox(height: 6),
                  Text(
                    "Kartu ${bank.shortName} baru mulai bersih dari nominal ini tanpa terpotong riwayat lama.",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Preset Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildPresetChip("+500 Ribu", 500000, isDark, secondaryTextColor),
                const SizedBox(width: 6),
                _buildPresetChip("+1 Juta", 1000000, isDark, secondaryTextColor),
                const SizedBox(width: 6),
                _buildPresetChip("+5 Juta", 5000000, isDark, secondaryTextColor),
                const SizedBox(width: 6),
                _buildPresetChip("+10 Juta", 10000000, isDark, secondaryTextColor),
                const SizedBox(width: 6),
                _buildPresetChip("+25 Juta", 25000000, isDark, secondaryTextColor),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Numpad Grid
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              children: [
                _buildKeyRow(['1', '2', '3'], isDark, textColor),
                const SizedBox(height: 6),
                _buildKeyRow(['4', '5', '6'], isDark, textColor),
                const SizedBox(height: 6),
                _buildKeyRow(['7', '8', '9'], isDark, textColor),
                const SizedBox(height: 6),
                _buildKeyRow(['000', '0', 'backspace'], isDark, textColor),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Simpan Button
          BouncyTouchWrapper(
            scaleFactor: 0.97,
            onTap: _saveWallet,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF007AFF), Color(0xFF0056B3)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.plus_circle_fill, color: Colors.white, size: 17),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          "Simpan Rekening Baru",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKeyRow(List<String> keys, bool isDark, Color textColor) {
    return Row(
      children: keys.map((key) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: _buildKeyItem(key, isDark, textColor),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildKeyItem(String key, bool isDark, Color textColor) {
    final isSpecial = key == '000' || key == 'backspace';

    return BouncyTouchWrapper(
      scaleFactor: 0.92,
      onTap: () => _onKeyPress(key),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: isDark
              ? (isSpecial
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white.withValues(alpha: 0.09))
              : (isSpecial
                  ? Colors.black.withValues(alpha: 0.03)
                  : Colors.black.withValues(alpha: 0.06)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04),
            width: 0.8,
          ),
        ),
        child: Center(
          child: key == 'backspace'
              ? Icon(
                  CupertinoIcons.delete_left_fill,
                  size: 19,
                  color: isDark ? Colors.white70 : Colors.black87,
                )
              : Text(
                  key,
                  style: TextStyle(
                    color: isSpecial ? (isDark ? Colors.white70 : Colors.black87) : textColor,
                    fontSize: key == '000' ? 15 : 20,
                    fontWeight: key == '000' ? FontWeight.w700 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildPresetChip(
    String label,
    double increment,
    bool isDark,
    Color secondaryTextColor,
  ) {
    return BouncyTouchWrapper(
      scaleFactor: 0.93,
      onTap: () => _addPreset(increment),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF0F172A),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
