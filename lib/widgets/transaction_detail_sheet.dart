import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../theme/saku_theme.dart';
import 'bank_logo_badge.dart';
import 'bouncy_touch_wrapper.dart';
import 'floating_glass_sheet.dart';

export 'floating_glass_sheet.dart'
    show
        FloatingGlassSheet,
        SheetDragHandle,
        buildTransactionReceiptGlassStyle,
        receiptSheetTouchFlex,
        rubberBandTanh;

/// Label tampilan akun/metode pembayaran untuk struk transaksi.
String formatTransactionSourceLabel(String source) {
  final raw = source.trim();
  if (raw.isEmpty || raw.toLowerCase() == 'manual') return 'Tunai / Cash';
  return raw;
}

/// Konten penuh `Struk Singkat` yang ditampilkan di dalam `TransactionDetailSheet`.
class TransactionReceiptCardContent extends StatelessWidget {
  final TransactionModel transaction;
  final bool isDark;
  final VoidCallback onClose;
  final VoidCallback? onViewAllHistory;
  final VoidCallback? onDelete;

  const TransactionReceiptCardContent({
    super.key,
    required this.transaction,
    required this.isDark,
    required this.onClose,
    this.onViewAllHistory,
    this.onDelete,
  });

  String get _formattedFullDate {
    try {
      return DateFormat('EEEE, d MMM yyyy • HH:mm', 'id_ID')
          .format(transaction.date);
    } catch (_) {
      return transaction.formattedDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final textColor =
        isDark ? SakuTheme.darkTextPrimary : SakuTheme.lightTextPrimary;
    final secondaryTextColor =
        isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;
    final incomeColor =
        isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
    final expenseColor =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final statusColor = isIncome ? incomeColor : expenseColor;
    final headerTextColor = textColor.withValues(alpha: isDark ? 0.88 : 0.82);
    final sourceLabel = formatTransactionSourceLabel(transaction.source);
    final note = transaction.note?.trim() ?? '';

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag Handle
                SheetDragHandle(
                  color: textColor.withValues(alpha: isDark ? 0.34 : 0.32),
                ),
                const SizedBox(height: 10),

                // Top Row: Label bersih ala Apple (tutup via tarik turun atau tap luar)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.doc_text_fill,
                        size: 13.5,
                        color: headerTextColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "Struk Singkat",
                        style: TextStyle(
                          color: headerTextColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [

            // ── Hero Receipt Anchor ──
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: transaction.categoryColor
                    .withValues(alpha: isDark ? 0.18 : 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: transaction.categoryColor
                      .withValues(alpha: isDark ? 0.30 : 0.24),
                  width: 0.9,
                ),
              ),
              child: Icon(
                transaction.categoryIcon,
                color: transaction.categoryColor,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),

            Text(
              transaction.title,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),

            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                transaction.formattedAmount,
                style: TextStyle(
                  color: isIncome ? incomeColor : textColor,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: statusColor.withValues(alpha: isDark ? 0.30 : 0.22),
                  width: 0.8,
                ),
              ),
              child: Text(
                isIncome ? "Uang Masuk" : "Pengeluaran",
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── Inset Metadata Platter ──
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.065)
                    : const Color(0xFF0F172A).withValues(alpha: 0.045),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.09)
                      : Colors.black.withValues(alpha: 0.05),
                  width: 0.8,
                ),
              ),
              child: Column(
                children: [
                  _buildReceiptRow(
                    label: "Kategori",
                    valueWidget: Text(
                      transaction.category,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.right,
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  _buildHairlineDivider(isDark),
                  _buildReceiptRow(
                    label: "Akun",
                    valueWidget: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BankLogoBadge(
                          bankKey: transaction.source,
                          name: sourceLabel,
                          size: 18,
                          borderRadius: 5,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            sourceLabel,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  _buildHairlineDivider(isDark),
                  _buildReceiptRow(
                    label: "Waktu",
                    valueWidget: Text(
                      _formattedFullDate,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                      textAlign: TextAlign.right,
                    ),
                    secondaryTextColor: secondaryTextColor,
                  ),
                  if (note.isNotEmpty) ...[
                    _buildHairlineDivider(isDark),
                    _buildReceiptRow(
                      label: "Catatan",
                      valueWidget: Text(
                        note,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.right,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      secondaryTextColor: secondaryTextColor,
                    ),
                  ],
                ],
              ),
            ),

            if (onViewAllHistory != null || onDelete != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  if (onViewAllHistory != null) ...[
                    Expanded(
                      child: _buildActionButton(
                        label: "Semua Riwayat",
                        icon: CupertinoIcons.list_bullet,
                        color: textColor,
                        bgColor: isDark
                            ? Colors.white.withValues(alpha: 0.09)
                            : Colors.black.withValues(alpha: 0.06),
                        borderColor: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.07),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onViewAllHistory!();
                        },
                      ),
                    ),
                    if (onDelete != null) const SizedBox(width: 10),
                  ],
                  if (onDelete != null)
                    Expanded(
                      child: _buildActionButton(
                        label: "Hapus",
                        icon: CupertinoIcons.trash,
                        color: expenseColor,
                        bgColor: expenseColor.withValues(
                          alpha: isDark ? 0.16 : 0.10,
                        ),
                        borderColor: expenseColor.withValues(alpha: 0.28),
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          onDelete!();
                        },
                      ),
                    ),
                ],
              ),
            ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptRow({
    required String label,
    required Widget valueWidget,
    required Color secondaryTextColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHairlineDivider(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Divider(
        height: 1,
        thickness: 0.5,
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.07),
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return BouncyTouchWrapper(
      scaleFactor: 0.96,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 15.5),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Latar belakang geser-untuk-hapus gaya iOS (ikon tong sampah + label "Hapus").
Widget buildSwipeDeleteBackground() {
  return Container(
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 20),
    color: const Color(0xFFFF3B30),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          CupertinoIcons.trash_fill,
          color: Colors.white,
          size: 18,
        ),
        SizedBox(width: 6),
        Text(
          'Hapus',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ],
    ),
  );
}

/// Floating Apple-style Liquid Glass sheet untuk `Struk Singkat` transaksi.
class TransactionDetailSheet extends StatelessWidget {
  final TransactionModel transaction;
  final bool isDark;
  final VoidCallback? onDelete;
  final VoidCallback? onViewAllHistory;

  const TransactionDetailSheet({
    super.key,
    required this.transaction,
    required this.isDark,
    this.onDelete,
    this.onViewAllHistory,
  });

  static Future<void> show(
    BuildContext context, {
    required TransactionModel transaction,
    required bool isDark,
    VoidCallback? onDelete,
    VoidCallback? onViewAllHistory,
  }) {
    return FloatingGlassSheet.show<void>(
      context,
      isDark: isDark,
      barrierLabel: 'Tutup Struk Singkat',
      maxHeightCap: 620.0,
      builder: (_, closeSheet) => TransactionReceiptCardContent(
        transaction: transaction,
        isDark: isDark,
        onClose: () => closeSheet(),
        onViewAllHistory: onViewAllHistory != null
            ? () {
                onViewAllHistory();
                closeSheet(fast: true);
              }
            : null,
        onDelete: onDelete != null
            ? () {
                onDelete();
                closeSheet(fast: true);
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FloatingGlassSheet(
      isDark: isDark,
      maxHeightCap: 620.0,
      builder: (_, closeSheet) => TransactionReceiptCardContent(
        transaction: transaction,
        isDark: isDark,
        onClose: () => closeSheet(),
        onViewAllHistory: onViewAllHistory != null
            ? () {
                onViewAllHistory!();
                closeSheet(fast: true);
              }
            : null,
        onDelete: onDelete != null
            ? () {
                onDelete!();
                closeSheet(fast: true);
              }
            : null,
      ),
    );
  }
}
