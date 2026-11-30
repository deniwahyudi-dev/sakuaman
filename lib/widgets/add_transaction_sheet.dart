import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../models/wallet_account.dart';
import 'bouncy_touch_wrapper.dart';
import 'bank_logo_badge.dart';
import 'add_wallet_sheet.dart';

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
          ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
          : const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.embeddedInMorph)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) > 220) {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).maybePop();
                }
              },
              child: Center(
                child: Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(top: 2, bottom: 12),
                  decoration: BoxDecoration(
                    color: secondaryTextColor.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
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
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedType = TransactionType.expense;
                              _selectedCategory = _expenseCategories.first;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color: isExpense
                                  ? const Color(0xFFFF3B30)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(11),
                              boxShadow: isExpense
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFFF3B30)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                "Pengeluaran",
                                style: TextStyle(
                                  color: isExpense
                                      ? Colors.white
                                      : secondaryTextColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedType = TransactionType.income;
                              _selectedCategory = _incomeCategories.first;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color: !isExpense
                                  ? const Color(0xFF34C759)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(11),
                              boxShadow: !isExpense
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF34C759)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 1.5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                "Pemasukan",
                                style: TextStyle(
                                  color: !isExpense
                                      ? Colors.white
                                      : secondaryTextColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.embeddedInMorph) ...[
                const SizedBox(width: 8),
                BouncyTouchWrapper(
                  scaleFactor: 0.86,
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    HapticFeedback.lightImpact();
                    if (widget.onClose != null) {
                      widget.onClose!();
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: widget.isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : Colors.white.withValues(alpha: 0.32),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: widget.isDark ? 0.14 : 0.58,
                            ),
                            width: 0.8,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            CupertinoIcons.xmark,
                            color: widget.isDark
                                ? Colors.white.withValues(alpha: 0.80)
                                : const Color(0xFF475569),
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // ── KONTEN TENGAH BISA SCROLL JIKA LAYAR KECIL, TOMBOL SIMPAN TETAP NEMPEL ──
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── 3. HERO NOMINAL BESAR & CENTERED ──
                  Padding(
                    padding: EdgeInsets.symmetric(
                        vertical: widget.embeddedInMorph ? 8 : 16),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _formattedDisplay,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: _digits.isEmpty
                                          ? textColor.withValues(alpha: 0.32)
                                          : accentColor,
                                      fontSize:
                                          widget.embeddedInMorph ? 40 : 46,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.2,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_digits.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                BouncyTouchWrapper(
                                  scaleFactor: 0.90,
                                  onTap: _resetAmount,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF3B30)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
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
                              ],
                            ],
                          ),

                          // Contextual Saldo Hint / Warning (saat nominal sudah diisi)
                          if (_selectedWallet != null && _currentAmount > 0) ...[
                            const SizedBox(height: 6),
                            () {
                              final curBal = _selectedWallet!
                                  .calculateBalance(widget.transactions);
                              final remBal = isExpense
                                  ? curBal - _currentAmount
                                  : curBal + _currentAmount;
                              final isDeficit = isExpense && remBal < 0;

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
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
                                              ? CupertinoIcons.creditcard_fill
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
                                                      ? const Color(0xFF30D158)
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
                            "Saldo: ${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(_selectedWallet!.calculateBalance(widget.transactions))}",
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
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        if (widget.wallets.isNotEmpty) ...[
                          for (final wallet in widget.wallets) ...[
                            () {
                              final isSelected = _selectedWallet?.id == wallet.id ||
                                  _selectedSource.toLowerCase() == wallet.sourceKey.toLowerCase();
                              final bal = wallet.calculateBalance(widget.transactions);
                              final formattedBal = NumberFormat.compactCurrency(
                                locale: 'id_ID',
                                symbol: 'Rp',
                                decimalDigits: 0,
                              ).format(bal);

                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: BouncyTouchWrapper(
                                  scaleFactor: 0.95,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedSource = wallet.sourceKey);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 13, vertical: 8),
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
                                        width: isSelected ? 1.4 : 0.8,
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
                                              wallet.name.split('(').first.trim(),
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
                            child: BouncyTouchWrapper(
                              scaleFactor: 0.95,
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
                  const SizedBox(height: 10),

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
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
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
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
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
                                      : (widget.isDark ? Colors.white70 : Colors.black87),
                                  fontSize: 12,
                                  fontWeight:
                                      isSelected ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 10),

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
                  SizedBox(height: widget.embeddedInMorph ? 10 : 16),

                  // ── 7. BUILT-IN FINTECH NUMPAD (TEBAL & ERGONOMIS >=48dp) ──
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        _buildKeyRow(['1', '2', '3'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 5 : 8),
                        _buildKeyRow(['4', '5', '6'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 5 : 8),
                        _buildKeyRow(['7', '8', '9'], widget.isDark, textColor),
                        SizedBox(height: widget.embeddedInMorph ? 5 : 8),
                        _buildKeyRow(
                            ['000', '0', 'backspace'], widget.isDark, textColor),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: widget.embeddedInMorph ? 10 : 14),

          // ── 8. PRIMARY CTA BUTTON ("SIMPAN TRANSAKSI" SELALU TERLIHAT) ──
          BouncyTouchWrapper(
            scaleFactor: 0.97,
            onTap: _submit,
            child: Container(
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
                      child: Text(
                        isExpense ? "Simpan Pengeluaran" : "Simpan Pemasukan",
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

    return BouncyTouchWrapper(
      scaleFactor: 0.92,
      onTap: () => _onKeyPress(key),
      child: Container(
        height: widget.embeddedInMorph ? 48 : 54, // Standar Touch Target iOS & Bank Keypad
        decoration: BoxDecoration(
          color: isDark
              ? (isSpecial
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white.withValues(alpha: 0.09))
              : (widget.embeddedInMorph
                  ? (isSpecial
                      ? Colors.white.withValues(alpha: 0.28)
                      : Colors.white.withValues(alpha: 0.62))
                  : (isSpecial
                      ? Colors.black.withValues(alpha: 0.03)
                      : Colors.white)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : (widget.embeddedInMorph
                    ? Colors.white.withValues(alpha: 0.62)
                    : Colors.black.withValues(alpha: 0.06)),
            width: 0.8,
          ),
          boxShadow: isDark || isSpecial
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
          child: key == 'backspace'
              ? Icon(
                  CupertinoIcons.delete_left_fill,
                  size: 21,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.85)
                      : const Color(0xFF0F172A).withValues(alpha: 0.85),
                )
              : Text(
                  key,
                  style: TextStyle(
                    color: textColor,
                    fontSize: key == '000' ? 16.5 : 21,
                    fontWeight: key == '000' ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: key == '000' ? -0.5 : 0,
                  ),
                ),
        ),
      ),
    );
  }
}
