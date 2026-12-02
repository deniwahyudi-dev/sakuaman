import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/wallet_account.dart';
import '../services/wallet_storage.dart';
import 'bouncy_touch_wrapper.dart';
import 'bank_logo_badge.dart';
import 'floating_glass_sheet.dart';

/// Sheet VisionOS / Fintech Keypad Apple iOS
/// Dilengkapi Built-in Custom Numpad:
/// 1. 0ms Latency (Zero Delay) — Tanpa menunggu Gboard/IME Android cold-start
/// 2. 144Hz Silky Smooth — Tidak ada layout jump / window resize lag
/// 3. Tombol '000' khas FinTech Indonesia (BCA / Mandiri / GoPay)
class EditWalletBalanceSheet extends StatefulWidget {
  final WalletAccount wallet;
  final String? userId;
  final bool isDark;
  final VoidCallback? onSaved;
  final bool embeddedInGlass;

  const EditWalletBalanceSheet({
    super.key,
    required this.wallet,
    this.userId,
    required this.isDark,
    this.onSaved,
    this.embeddedInGlass = false,
  });

  static Future<void> show(
    BuildContext context, {
    required WalletAccount wallet,
    String? userId,
    required bool isDark,
    VoidCallback? onSaved,
  }) {
    return FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Atur Saldo Awal',
      maxHeightFraction: 0.86,
      builder: (_, _) => EditWalletBalanceSheet(
        wallet: wallet,
        userId: userId,
        isDark: isDark,
        onSaved: onSaved,
        embeddedInGlass: true,
      ),
    );
  }

  @override
  State<EditWalletBalanceSheet> createState() => _EditWalletBalanceSheetState();
}

class _EditWalletBalanceSheetState extends State<EditWalletBalanceSheet> {
  String _digits = '';

  @override
  void initState() {
    super.initState();
    final initial = widget.wallet.initialBalance;
    if (initial > 0) {
      _digits = initial.toInt().toString();
    }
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

  Future<void> _save() async {
    HapticFeedback.mediumImpact();
    final newAmount = _currentAmount;

    await WalletStorage.updateInitialBalance(
      widget.wallet.id,
      newAmount,
      widget.userId,
    );

    widget.onSaved?.call();

    if (!mounted) return;

    final formatted = _formattedDisplay;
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
                "Saldo awal ${widget.wallet.name} diatur: $formatted",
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

    final wallet = widget.wallet;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 1. APPLE DRAG HANDLE ──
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

          // ── 2. HEADER REKENING & TOMBOL CLOSE ──
          Row(
            children: [
              BankLogoBadge(
                bankKey: wallet.sourceKey,
                name: wallet.name,
                color: wallet.color,
                size: 42,
                showShadow: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wallet.name,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${wallet.maskedAccountNo} • ${wallet.role.split('•').first.trim()}",
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Flexible(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── 3. HERO BIG NUMERICAL AMOUNT CARD ──
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : const Color(0xFF0F172A).withValues(alpha: 0.045),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: 0.06),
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
                                fontSize: 11,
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
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _formattedDisplay,
                            style: TextStyle(
                              color: _digits.isEmpty ? secondaryTextColor.withValues(alpha: 0.4) : textColor,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ── 4. QUICK PRESET NOMINAL CHIPS (+500rb, +1 Jt, +5 Jt, +10 Jt) ──
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildPresetChip("+500 Ribu", 500000, isDark, secondaryTextColor),
                        const SizedBox(width: 8),
                        _buildPresetChip("+1 Juta", 1000000, isDark, secondaryTextColor),
                        const SizedBox(width: 8),
                        _buildPresetChip("+5 Juta", 5000000, isDark, secondaryTextColor),
                        const SizedBox(width: 8),
                        _buildPresetChip("+10 Juta", 10000000, isDark, secondaryTextColor),
                        const SizedBox(width: 8),
                        _buildPresetChip("+25 Juta", 25000000, isDark, secondaryTextColor),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── 5. CUSTOM FINTECH KEYPAD (0ms LATENCY, 144Hz SMOOTH) ──
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Column(
                      children: [
                        _buildKeyRow(['1', '2', '3'], isDark, textColor),
                        const SizedBox(height: 8),
                        _buildKeyRow(['4', '5', '6'], isDark, textColor),
                        const SizedBox(height: 8),
                        _buildKeyRow(['7', '8', '9'], isDark, textColor),
                        const SizedBox(height: 8),
                        _buildKeyRow(['000', '0', 'backspace'], isDark, textColor),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // ── 6. PRIMARY CTA BUTTON ("SIMPAN SALDO AWAL") ──
                  BouncyTouchWrapper(
                    scaleFactor: 0.97,
                    onTap: _save,
                    child: Container(
                      height: 50,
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
                              Icon(CupertinoIcons.checkmark_alt,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  "Simpan Saldo Awal",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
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
      ),
    );

    if (widget.embeddedInGlass) {
      return content;
    }

    return RepaintBoundary(
      child: Container(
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

  Widget _buildKeyRow(List<String> keys, bool isDark, Color textColor) {
    return Row(
      children: keys.map((key) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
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
        height: 48,
        decoration: BoxDecoration(
          color: isDark
              ? (isSpecial
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white.withValues(alpha: 0.09))
              : (isSpecial
                  ? Colors.black.withValues(alpha: 0.03)
                  : Colors.black.withValues(alpha: 0.06)),
          borderRadius: BorderRadius.circular(14),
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
                  size: 20,
                  color: isDark ? Colors.white70 : Colors.black87,
                )
              : Text(
                  key,
                  style: TextStyle(
                    color: isSpecial ? (isDark ? Colors.white70 : Colors.black87) : textColor,
                    fontSize: key == '000' ? 16 : 22,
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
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
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
