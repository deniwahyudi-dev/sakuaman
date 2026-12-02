import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../models/wallet_account.dart';
import 'bouncy_touch_wrapper.dart';
import 'bank_logo_badge.dart';
import 'add_wallet_sheet.dart';
import 'floating_glass_sheet.dart';

/// Modal Bottom Sheet Tambah Transaksi — Ultra-Luxe VisionOS / FinTech Style
/// Dilengkapi Breathing Room Lega, Hero Nominal Megah & Ergonomic FinTech Numpad
class AddTransactionSheet extends StatefulWidget {
  final Function(TransactionModel) onAdd;
  final bool isDark;
  final TransactionType initialType;
  final List<WalletAccount> wallets;
  final List<TransactionModel> transactions;
  final VoidCallback? onWalletAdded;
  final String? userId;
  final bool embeddedInMorph;
  final VoidCallback? onClose;

  const AddTransactionSheet({
    super.key,
    required this.onAdd,
    this.isDark = true,
    this.initialType = TransactionType.expense,
    this.wallets = const [],
    this.transactions = const [],
    this.onWalletAdded,
    this.userId,
    this.embeddedInMorph = false,
    this.onClose,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  late TransactionType _selectedType;
  String _digits = '';
  final TextEditingController _titleController = TextEditingController();
  String _selectedSource = 'BCA';
  String? _selectedWalletId;

  final List<String> _expenseCategories = [
    'Makanan',
    'Transportasi',
    'Belanja',
    'Hiburan',
    'Tagihan',
    'Kesehatan',
    'Investasi',
  ];

  final List<String> _incomeCategories = [
    'Gaji',
    'Investasi',
    'Freelance',
    'Bonus',
    'Lainnya',
  ];

  final List<String> _sources = [
    'BCA',
    'Mandiri',
    'BRI',
    'GoPay',
    'OVO',
    'DANA',
    'ShopeePay',
    'Kas Tunai',
  ];

  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _selectedCategory = _selectedType == TransactionType.income
        ? _incomeCategories.first
        : _expenseCategories.first;

    if (widget.wallets.isNotEmpty) {
      _selectedWalletId = widget.wallets.first.id;
      _selectedSource = widget.wallets.first.sourceKey;
    } else {
      _selectedSource = 'BCA';
    }
  }

  @override
  void didUpdateWidget(covariant AddTransactionSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialType != widget.initialType) {
      _selectedType = widget.initialType;
      _selectedCategory = _selectedType == TransactionType.income
          ? _incomeCategories.first
          : _expenseCategories.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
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

  WalletAccount? get _selectedWallet {
    if (widget.wallets.isEmpty) return null;
    if (_selectedWalletId != null) {
      for (final w in widget.wallets) {
        if (w.id == _selectedWalletId) return w;
      }
    }
    return widget.wallets.firstWhere(
      (w) =>
          w.sourceKey.toLowerCase() == _selectedSource.toLowerCase() ||
          w.name.toLowerCase() == _selectedSource.toLowerCase() ||
          w.id == _selectedSource,
      orElse: () => widget.wallets.first,
    );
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
        } else if (_digits.length <= 11) {
          _digits += key;
        }
      }
    });
  }

  void _resetAmount() {
    HapticFeedback.mediumImpact();
    setState(() {
      _digits = '';
    });
  }

  void _submit() {
    final amount = _currentAmount;

    if (amount <= 0) {
      HapticFeedback.heavyImpact();
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text("Nominal Kosong"),
          content: const Text("Gunakan keypad di bawah untuk memasukkan nominal transaksi."),
          actions: [
            CupertinoDialogAction(
              child: const Text("OK"),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
      return;
    }

    final title = _titleController.text.trim().isEmpty
        ? _selectedCategory
        : _titleController.text.trim();

    final sourceKey = _selectedWallet?.sourceKey ?? _selectedSource;

    final newTx = TransactionModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      amount: amount,
      type: _selectedType,
      category: _selectedCategory,
      date: DateTime.now(),
      source: sourceKey,
      note: "Dicatat via FinTech Keypad",
    );

    widget.onAdd(newTx);
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _selectedType == TransactionType.expense
        ? _expenseCategories
        : _incomeCategories;

    final sheetBg = widget.isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = widget.isDark ? Colors.white : const Color(0xFF0F172A);
    final secondaryTextColor = widget.isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF64748B);
    final isExpense = _selectedType == TransactionType.expense;
    final accentColor = isExpense ? const Color(0xFFFF3B30) : const Color(0xFF34C759);

    final size = MediaQuery.sizeOf(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    final Widget formContent = Padding(
      padding: widget.embeddedInMorph
          ? const EdgeInsets.fromLTRB(16, 10, 16, 12)
          : const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragEnd: widget.embeddedInMorph
                ? null
                : (details) {
                    if ((details.primaryVelocity ?? 0) > 220) {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).maybePop();
                    }
                  },
            child: SheetDragHandle(
              color: textColor.withValues(alpha: widget.isDark ? 0.34 : 0.32),
              margin: EdgeInsets.only(bottom: widget.embeddedInMorph ? 10 : 12),
            ),
          ),

          // ── 2. HEADER: SEGMENTED SWITCH + CLOSE BUTTON (SAAT INLINE MORPH) ──
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: widget.isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : (widget.embeddedInMorph
                            ? Colors.white.withValues(alpha: 0.34)
                            : const Color(0xFFF2F4F7)),
                    borderRadius: BorderRadius.circular(14),
                    border: widget.embeddedInMorph && !widget.isDark
                        ? Border.all(
                            color: Colors.white.withValues(alpha: 0.56),
                            width: 0.8,
                          )
                        : null,
                  ),
                  padding: const EdgeInsets.all(3.5),
                  child: Stack(
                    children: [
                      // Apple-style sliding colored pill thumb
                      Positioned.fill(
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 400),
                          curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                          alignment: isExpense
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          child: FractionallySizedBox(
                            widthFactor: 0.5,
                            heightFactor: 1.0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                              decoration: BoxDecoration(
                                color: isExpense
                                    ? const Color(0xFFFF3B30)
                                    : const Color(0xFF34C759),
                                borderRadius: BorderRadius.circular(11),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isExpense
                                            ? const Color(0xFFFF3B30)
                                            : const Color(0xFF34C759))
                                        .withValues(alpha: 0.35),
                                    blurRadius: 6,
                                    offset: const Offset(0, 1.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Foreground segmented labels
                      Positioned.fill(
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (_selectedType == TransactionType.expense) {
                                    return;
                                  }
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _selectedType = TransactionType.expense;
                                    _selectedCategory =
                                        _expenseCategories.first;
                                  });
                                },
                                child: Center(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 320),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      color: isExpense
                                          ? Colors.white
                                          : secondaryTextColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                    child: const Text("Pengeluaran"),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (_selectedType == TransactionType.income) {
                                    return;
                                  }
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _selectedType = TransactionType.income;
                                    _selectedCategory = _incomeCategories.first;
                                  });
                                },
                                child: Center(
                                  child: AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 320),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      color: !isExpense
                                          ? Colors.white
                                          : secondaryTextColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                    child: const Text("Pemasukan"),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ── KONTEN TENGAH BISA SCROLL JIKA LAYAR KECIL, TOMBOL SIMPAN TETAP NEMPEL ──
          Flexible(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── 3. HERO NOMINAL BESAR & CENTERED (TINGGI TETAP AGAR BEBAS KEDIP / LONCAT) ──
                  Padding(
                    padding: EdgeInsets.symmetric(
                        vertical: widget.embeddedInMorph ? 2 : 14),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: widget.embeddedInMorph ? 46 : 54,
                            width: double.infinity,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 60),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: AnimatedDefaultTextStyle(
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeOutCubic,
                                      style: TextStyle(
                                        color: _digits.isEmpty
                                            ? textColor.withValues(alpha: 0.32)
                                            : accentColor,
                                        fontSize:
                                            widget.embeddedInMorph ? 38 : 46,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.2,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                      child: Text(
                                        _formattedDisplay,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_digits.isNotEmpty)
                                  Positioned(
                                    right: 0,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _resetAmount,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF3B30)
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          "Reset",
                                          style: TextStyle(
                                            color: Color(0xFFFF3B30),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // Slot Saldo Kontekstual dengan tinggi konstan (0px reflow / bebas kedip saat 0 -> nominal)
                          if (_selectedWallet != null) ...[
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 24,
                              child: Center(
                                child: () {
                                  if (_currentAmount <= 0) {
                                    final shortWallet = _selectedWallet!.name
                                        .split('(')
                                        .first
                                        .trim();
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: widget.isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.05)
                                            : (widget.embeddedInMorph
                                                ? Colors.white
                                                    .withValues(alpha: 0.32)
                                                : const Color(0xFFF2F4F7)),
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: widget.isDark
                                              ? Colors.white10
                                              : (widget.embeddedInMorph
                                                  ? Colors.white
                                                      .withValues(alpha: 0.5)
                                                  : Colors.black12),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        isExpense
                                            ? "Masukkan nominal pengeluaran $shortWallet"
                                            : "Masukkan nominal masuk ke $shortWallet",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: secondaryTextColor
                                              .withValues(alpha: 0.78),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    );
                                  }

                                  final curBal = _selectedWallet!
                                      .calculateBalance(
                                        widget.transactions,
                                        allWallets: widget.wallets,
                                      );
                                  final remBal = isExpense
                                      ? curBal - _currentAmount
                                      : curBal + _currentAmount;
                                  final isDeficit = isExpense && remBal < 0;

                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDeficit
                                          ? const Color(0xFFFF3B30)
                                              .withValues(alpha: 0.12)
                                          : (isExpense
                                              ? (widget.isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.06)
                                                  : const Color(0xFFF2F4F7))
                                              : const Color(0xFF34C759)
                                                  .withValues(alpha: 0.10)),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: isDeficit
                                            ? const Color(0xFFFF3B30)
                                                .withValues(alpha: 0.28)
                                            : (isExpense
                                                ? (widget.isDark
                                                    ? Colors.white10
                                                    : Colors.black12)
                                                : const Color(0xFF34C759)
                                                    .withValues(alpha: 0.22)),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isDeficit
                                              ? CupertinoIcons
                                                  .exclamationmark_triangle_fill
                                              : (isExpense
                                                  ? CupertinoIcons
                                                      .creditcard_fill
                                                  : CupertinoIcons
                                                      .arrow_down_circle_fill),
                                          color: isDeficit
                                              ? const Color(0xFFFF3B30)
                                              : (isExpense
                                                  ? secondaryTextColor
                                                  : const Color(0xFF34C759)),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            isDeficit
                                                ? "Peringatan: Saldo kurang (minus ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(remBal.abs())})"
                                                : (isExpense
                                                    ? "Sisa di ${_selectedWallet!.name.split('(').first.trim()}: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(remBal)}"
                                                    : "Saldo setelah masuk: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(remBal)}"),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isDeficit
                                                  ? const Color(0xFFFF3B30)
                                                  : (isExpense
                                                      ? secondaryTextColor
                                                      : (widget.isDark
                                                          ? const Color(
                                                              0xFF30D158)
                                                          : const Color(
                                                              0xFF248A3D))),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // ── 4. PILIH REKENING / DOMPET (HORIZONTAL PILL ELEGAN) ──
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          "DOMPET & REKENING",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      if (_selectedWallet != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            "Saldo: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(_selectedWallet!.calculateBalance(widget.transactions, allWallets: widget.wallets))}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: _selectedWallet!.color,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  _absorbHorizontalPan(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                    child: Row(
                      children: [
                        if (widget.wallets.isNotEmpty) ...[
                          for (final wallet in widget.wallets) ...[
                            () {
                              final isSelected = _selectedWallet?.id == wallet.id;
                              final bal = wallet.calculateBalance(
                                widget.transactions,
                                allWallets: widget.wallets,
                              );
                              final baseName = wallet.name.split('(').first.trim();
                              final hasSameName =
                                  widget.wallets.where((w) => w.name == wallet.name).length > 1;
                              final cleanAcc = wallet.maskedAccountNo.replaceAll('•', '').trim();
                              final displayName = hasSameName && cleanAcc.isNotEmpty
                                  ? '$baseName · $cleanAcc'
                                  : baseName;
                              final formattedBal = NumberFormat.compactCurrency(
                                locale: 'id_ID',
                                symbol: 'Rp',
                                decimalDigits: 0,
                              ).format(bal);

                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _selectedWalletId = wallet.id;
                                      _selectedSource = wallet.sourceKey;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 13, vertical: 6.5),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (widget.isDark
                                              ? wallet.color.withValues(alpha: 0.22)
                                              : wallet.color.withValues(alpha: 0.14))
                                          : (widget.isDark
                                              ? Colors.white.withValues(alpha: 0.06)
                                              : (widget.embeddedInMorph
                                                  ? Colors.white.withValues(alpha: 0.38)
                                                  : const Color(0xFFF2F4F7))),
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: isSelected
                                            ? wallet.color
                                            : (widget.isDark
                                                ? Colors.white12
                                                : (widget.embeddedInMorph
                                                    ? Colors.white.withValues(alpha: 0.56)
                                                    : Colors.black12)),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        BankLogoBadge(
                                          bankKey: wallet.sourceKey,
                                          name: wallet.name,
                                          color: wallet.color,
                                          size: 24,
                                          borderRadius: 7,
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              displayName,
                                              style: TextStyle(
                                                color: isSelected
                                                    ? (widget.isDark ? Colors.white : wallet.color)
                                                    : textColor,
                                                fontSize: 12,
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              formattedBal,
                                              style: TextStyle(
                                                color: isSelected
                                                    ? (widget.isDark
                                                        ? Colors.white70
                                                        : wallet.color.withValues(alpha: 0.90))
                                                    : secondaryTextColor,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures()
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }(),
                          ],
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                AddWalletSheet.show(
                                  context,
                                  userId: widget.userId,
                                  isDark: widget.isDark,
                                  onWalletAdded: widget.onWalletAdded,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: widget.isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : const Color(0xFFF2F4F7),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: widget.isDark ? Colors.white10 : Colors.black12,
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      CupertinoIcons.plus,
                                      size: 13,
                                      color: secondaryTextColor,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      "Tambah",
                                      style: TextStyle(
                                        color: secondaryTextColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          for (final src in _sources)
                            Padding(
                              padding: const EdgeInsets.only(right: 7),
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedSource = src),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: _selectedSource == src
                                        ? (widget.isDark ? Colors.white : Colors.black)
                                        : (widget.isDark
                                            ? Colors.white.withValues(alpha: 0.08)
                                            : const Color(0xFFE5E5EA)),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Text(
                                    src,
                                    style: TextStyle(
                                      color: _selectedSource == src
                                          ? (widget.isDark ? Colors.black : Colors.white)
                                          : (widget.isDark ? Colors.white70 : Colors.black87),
                                      fontSize: 11.5,
                                      fontWeight: _selectedSource == src
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  ),
                  SizedBox(height: widget.embeddedInMorph ? 8 : 10),

                  // ── 5. KATEGORI (HORIZONTAL SCROLL RINGKAS) ──
                  Text(
                    "KATEGORI",
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _absorbHorizontalPan(
                    child: SizedBox(
                      height: 32,
                      child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 360),
                        switchInCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
                        switchOutCurve: Curves.easeOutCubic,
                        layoutBuilder: (currentChild, previousChildren) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            ...previousChildren,
                            ?currentChild,
                          ],
                        ),
                        transitionBuilder: (child, animation) {
                          final bool isIncoming = child.key ==
                              ValueKey<TransactionType>(_selectedType);
                          final double slideDx = isIncoming
                              ? (isExpense ? -0.12 : 0.12)
                              : (isExpense ? 0.12 : -0.12);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: Offset(slideDx, 0.0),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: SingleChildScrollView(
                          key: ValueKey<TransactionType>(_selectedType),
                          scrollDirection: Axis.horizontal,
                          physics: const ClampingScrollPhysics(),
                          child: Row(
                            children: categories.map((cat) {
                              final isSelected = _selectedCategory == cat;
                              return Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      _selectedCategory = cat;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF007AFF)
                                          : (widget.isDark
                                              ? Colors.white.withValues(alpha: 0.06)
                                              : (widget.embeddedInMorph
                                                  ? Colors.white.withValues(alpha: 0.36)
                                                  : const Color(0xFFF2F4F7))),
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF007AFF)
                                            : (widget.isDark
                                                ? Colors.white10
                                                : (widget.embeddedInMorph
                                                    ? Colors.white.withValues(alpha: 0.56)
                                                    : Colors.black12)),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      cat,
                                      style: TextStyle(
                                        color: isSelected
                                            ? Colors.white
                                            : (widget.isDark
                                                ? Colors.white70
                                                : Colors.black87),
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ),
                  SizedBox(height: widget.embeddedInMorph ? 8 : 10),

                  // ── 6. KETERANGAN / MERCHANT (INLINE COMPACT) ──
                  Container(
                    height: widget.embeddedInMorph ? 38 : 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: widget.isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : (widget.embeddedInMorph
                              ? Colors.white.withValues(alpha: 0.42)
                              : const Color(0xFFF2F4F7)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: widget.isDark
                            ? Colors.white10
                            : (widget.embeddedInMorph
                                ? Colors.white.withValues(alpha: 0.60)
                                : Colors.black12),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.pencil, size: 14, color: secondaryTextColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CupertinoTextField(
                            controller: _titleController,
                            placeholder: "Keterangan toko / catatan (opsional)",
                            placeholderStyle: TextStyle(
                              color: secondaryTextColor.withValues(alpha: 0.45),
                              fontSize: 12.5,
                            ),
                            style: TextStyle(color: textColor, fontSize: 12.5),
                            decoration: null,
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: widget.embeddedInMorph ? 8 : 16),

                  // ── 7. BUILT-IN FINTECH NUMPAD (TEBAL & ERGONOMIS >=48dp) ──
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        _buildKeyRow(['1', '2', '3'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 4 : 8),
                        _buildKeyRow(['4', '5', '6'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 4 : 8),
                        _buildKeyRow(['7', '8', '9'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 4 : 8),
                        _buildKeyRow(
                            ['000', '0', 'backspace'], widget.isDark, textColor),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: widget.embeddedInMorph ? 8 : 14),

          // ── 8. PRIMARY CTA BUTTON ("SIMPAN TRANSAKSI" SELALU TERLIHAT) ──
          BouncyTouchWrapper(
            scaleFactor: 0.97,
            onTap: _submit,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 380),
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              height: widget.embeddedInMorph ? 48 : 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isExpense
                      ? [const Color(0xFFFF3B30), const Color(0xFFD70015)]
                      : [const Color(0xFF34C759), const Color(0xFF248A3D)],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.checkmark_alt,
                        color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeOutCubic,
                        child: Text(
                          isExpense ? "Simpan Pengeluaran" : "Simpan Pemasukan",
                          key: ValueKey<bool>(isExpense),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.embeddedInMorph) {
      return Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: formContent,
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + viewInsetsBottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 420,
                maxHeight:
                    (size.height - viewInsetsBottom - 40).clamp(320.0, 660.0),
              ),
              child: GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                child: RepaintBoundary(
                  child: Container(
                    decoration: BoxDecoration(
                      color: sheetBg.withValues(
                          alpha: widget.isDark ? 0.94 : 0.98),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: widget.isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.white,
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: widget.isDark ? 0.42 : 0.14),
                          blurRadius: 34,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: formContent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _absorbHorizontalPan({required Widget child}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {},
      onHorizontalDragUpdate: (_) {},
      onHorizontalDragEnd: (_) {},
      child: child,
    );
  }

  Widget _buildKeyRow(List<String> keys, bool isDark, Color textColor) {
    return Row(
      children: keys.map((key) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.5),
            child: _buildKeyItem(key, isDark, textColor),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildKeyItem(String key, bool isDark, Color textColor) {
    final isSpecial = key == '000' || key == 'backspace';

    return _KeypadPressTile(
      keyLabel: key,
      isDark: isDark,
      isSpecial: isSpecial,
      embeddedInMorph: widget.embeddedInMorph,
      textColor: textColor,
      onPressed: () => _onKeyPress(key),
    );
  }
}

/// Tombol keypad tanpa efek mentul/pegas (`Transform.scale`) agar ketik cepat selalu kokoh.
class _KeypadPressTile extends StatefulWidget {
  final String keyLabel;
  final bool isDark;
  final bool isSpecial;
  final bool embeddedInMorph;
  final Color textColor;
  final VoidCallback onPressed;

  const _KeypadPressTile({
    required this.keyLabel,
    required this.isDark,
    required this.isSpecial,
    required this.embeddedInMorph,
    required this.textColor,
    required this.onPressed,
  });

  @override
  State<_KeypadPressTile> createState() => _KeypadPressTileState();
}

class _KeypadPressTileState extends State<_KeypadPressTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.isDark
        ? (widget.isSpecial
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.09))
        : (widget.embeddedInMorph
            ? (widget.isSpecial
                ? Colors.white.withValues(alpha: 0.28)
                : Colors.white.withValues(alpha: 0.62))
            : (widget.isSpecial
                ? Colors.black.withValues(alpha: 0.03)
                : Colors.white));

    final pressedColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.18)
        : (widget.embeddedInMorph
            ? const Color(0xFF0F172A).withValues(alpha: 0.10)
            : const Color(0xFF0F172A).withValues(alpha: 0.07));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onPressed,
      child: Container(
        height: widget.embeddedInMorph ? 46 : 54,
        decoration: BoxDecoration(
          color: _isPressed ? pressedColor : baseColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.08)
                : (widget.embeddedInMorph
                    ? Colors.white.withValues(alpha: 0.62)
                    : Colors.black.withValues(alpha: 0.06)),
            width: 0.8,
          ),
          boxShadow: widget.isDark || widget.isSpecial || _isPressed
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ],
        ),
        child: Center(
          child: widget.keyLabel == 'backspace'
              ? Icon(
                  CupertinoIcons.delete_left_fill,
                  size: 21,
                  color: widget.isDark
                      ? Colors.white.withValues(alpha: 0.85)
                      : const Color(0xFF0F172A).withValues(alpha: 0.85),
                )
              : Text(
                  widget.keyLabel,
                  style: TextStyle(
                    color: widget.textColor,
                    fontSize: widget.keyLabel == '000' ? 16.5 : 21,
                    fontWeight:
                        widget.keyLabel == '000' ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: widget.keyLabel == '000' ? -0.5 : 0,
                  ),
                ),
        ),
      ),
    );
  }
}
