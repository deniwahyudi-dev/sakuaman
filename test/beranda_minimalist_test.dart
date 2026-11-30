import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:finances/models/transaction.dart';
import 'package:finances/models/wallet_account.dart';
import 'package:finances/screens/dashboard_screen.dart';
import 'package:finances/screens/history_screen.dart';
import 'package:finances/screens/main_tab_screen.dart';
import 'package:finances/screens/profile_screen.dart';
import 'package:finances/widgets/add_transaction_sheet.dart';
import 'package:finances/widgets/receipt_scanner_sheet.dart';

Future<void> _pumpSheetFrames(WidgetTester tester, [int count = 26]) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  final sampleWallets = [
    const WalletAccount(
      id: 'w_bca',
      name: 'Bank Central Asia (BCA)',
      sourceKey: 'BCA',
      accountNo: '•••• 1234',
      role: 'Utama',
      initialBalance: 172088,
      colorValue: 0xFF005BAC,
      iconKey: 'building',
    ),
    const WalletAccount(
      id: 'w_mandiri',
      name: 'Bank Mandiri',
      sourceKey: 'Mandiri',
      accountNo: '•••• 5678',
      role: 'Payroll',
      initialBalance: 0,
      colorValue: 0xFF0A3977,
      iconKey: 'creditcard',
    ),
  ];

  final sampleTransactions = [
    TransactionModel(
      id: 'tx_1',
      title: 'Alfamart Mantup Raya Lamongan',
      amount: 26900,
      type: TransactionType.expense,
      category: 'Belanja',
      date: DateTime.now().subtract(const Duration(days: 1)),
      source: 'BCA',
      note: 'Beli kebutuhan rumah',
    ),
    TransactionModel(
      id: 'tx_2',
      title: 'Gaji Bulanan',
      amount: 500000,
      type: TransactionType.income,
      category: 'Gaji',
      date: DateTime.now(),
      source: 'Manual',
    ),
  ];

  testWidgets(
      'Beranda displays simplified Apple layout without Bento, NFC icon, or security subtitle',
      (WidgetTester tester) async {
    bool openedAutoNotif = false;

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          transactions: sampleTransactions,
          wallets: sampleWallets,
          userName: 'Deni Wahyudi',
          onAddTransaction: (_) {},
          onDeleteTransaction: (_) {},
          isDark: false,
          onToggleTheme: () {},
          onOpenAutoNotif: () => openedAutoNotif = true,
          onNavigateToHistory: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Simplified greeting & header status pill
    expect(find.text('Halo, Deni'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Auto-Catat'), findsOneWidget);

    // Tapping Auto-Catat header pill triggers callback
    await tester.tap(find.text('Auto-Catat'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(openedAutoNotif, isTrue);

    // Balance card removed NFC/WiFi icon and Kas Utama subtitle
    expect(find.byIcon(CupertinoIcons.radiowaves_right), findsNothing);
    expect(find.text('Kas Utama • On-Device Encrypted'), findsNothing);

    // Bento cards removed from Beranda
    expect(find.text('Tabungan Terjaga'), findsNothing);
    expect(find.text('Pengeluaran Top'), findsNothing);
    expect(find.text('Auto-Catat Notif'), findsNothing);

    // Wallet shortcut strip removed cleanly from Beranda, while total balance stays intact
    expect(find.text('Kelola'), findsNothing);
    expect(find.text('Atur Saldo Rekening / Dompet'), findsNothing);
    expect(find.text('Mandiri'), findsNothing);
    expect(find.text('Bank Central Asia'), findsNothing);
    expect(find.text('Rp 645.188'), findsOneWidget);

    // Aktivitas Terkini uses single-line rows (title + signed amount only)
    expect(find.text('Alfamart Mantup Raya Lamongan'), findsOneWidget);
    expect(find.text('- Rp 26.900'), findsOneWidget);
    expect(find.text('+ Rp 500.000'), findsOneWidget);
    expect(find.textContaining('Belanja •'), findsNothing);
  });

  testWidgets(
      'Tapping Aktivitas Terkini row morphs into Struk Singkat popup and closes cleanly',
      (WidgetTester tester) async {
    int historyNavCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          transactions: sampleTransactions,
          wallets: sampleWallets,
          userName: 'Deni Wahyudi',
          onAddTransaction: (_) {},
          onDeleteTransaction: (_) {},
          isDark: false,
          onToggleTheme: () {},
          onNavigateToHistory: () => historyNavCount++,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Alfamart Mantup Raya Lamongan'));
    await tester.tap(find.text('Alfamart Mantup Raya Lamongan'));
    await _pumpSheetFrames(tester);

    // Must open Struk Singkat bottom sheet and NOT jump directly to History tab
    expect(historyNavCount, 0);
    expect(find.text('Struk Singkat'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsWidgets);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Beli kebutuhan rumah'), findsOneWidget);

    // Tapping X closes modal back cleanly
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await _pumpSheetFrames(tester);
    expect(find.text('Struk Singkat'), findsNothing);

    // Open again, tap backdrop to close cleanly
    await tester.tap(find.text('Alfamart Mantup Raya Lamongan'));
    await _pumpSheetFrames(tester);
    expect(find.text('Struk Singkat'), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await _pumpSheetFrames(tester);
    expect(find.text('Struk Singkat'), findsNothing);

    // Open third time and tap Semua Riwayat -> navigates to History
    await tester.tap(find.text('Alfamart Mantup Raya Lamongan'));
    await _pumpSheetFrames(tester);
    expect(find.text('Semua Riwayat'), findsOneWidget);

    await tester.tap(find.text('Semua Riwayat'));
    await _pumpSheetFrames(tester);
    expect(historyNavCount, 1);
    expect(find.text('Struk Singkat'), findsNothing);
  });

  testWidgets(
      'Tapping HistoryScreen row opens Struk Singkat sheet and supports delete',
      (WidgetTester tester) async {
    String? deletedId;

    await tester.pumpWidget(
      MaterialApp(
        home: HistoryScreen(
          transactions: sampleTransactions,
          onDeleteTransaction: (id) => deletedId = id,
          isDark: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Gaji Bulanan'));
    await _pumpSheetFrames(tester);

    expect(find.text('Struk Singkat'), findsOneWidget);
    expect(find.text('Uang Masuk'), findsOneWidget);
    expect(find.text('Tunai / Cash'), findsOneWidget);

    await tester.tap(find.text('Hapus'));
    await _pumpSheetFrames(tester);
    expect(deletedId, 'tx_2');
    expect(find.text('Struk Singkat'), findsNothing);
  });

  testWidgets(
      'Struk Singkat bottom sheet supports dark mode and drag-to-dismiss',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          transactions: sampleTransactions,
          wallets: sampleWallets,
          userName: 'Deni Wahyudi',
          onAddTransaction: (_) {},
          onDeleteTransaction: (_) {},
          isDark: true,
          onToggleTheme: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Alfamart Mantup Raya Lamongan'));
    await tester.tap(find.text('Alfamart Mantup Raya Lamongan'));
    await _pumpSheetFrames(tester);

    expect(find.text('Struk Singkat'), findsOneWidget);
    expect(find.text('Beli kebutuhan rumah'), findsOneWidget);

    // Drag down on the floating sheet dismisses cleanly
    await tester.fling(find.text('Struk Singkat'), const Offset(0, 320), 1000);
    await _pumpSheetFrames(tester, 25);
    expect(find.text('Struk Singkat'), findsNothing);
  });

  testWidgets(
      'ReceiptScannerSheet renders clean Scan Nota box without QR toggle or dummy presets',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReceiptScannerSheet(
            isDark: false,
            wallets: sampleWallets,
            embeddedInMorph: true,
            isCameraAllowed: false,
            onReceiptScanned: (_) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Scan Nota'), findsOneWidget);
    expect(find.text('Posisikan struk di dalam kotak'), findsOneWidget);
    expect(find.text('QRIS / QR'), findsNothing);
    expect(find.text('Nota & QR'), findsNothing);
    expect(find.byIcon(CupertinoIcons.sparkles), findsNothing);
    expect(find.byIcon(CupertinoIcons.photo_on_rectangle), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.camera_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.bolt), findsOneWidget);
  });

  testWidgets(
      'AddTransactionSheet keeps Simpan Pengeluaran / Pemasukan visible inside inline morph height',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    TransactionModel? submitted;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 359, maxHeight: 588),
              child: AddTransactionSheet(
                isDark: false,
                wallets: sampleWallets,
                transactions: sampleTransactions,
                embeddedInMorph: true,
                onAdd: (tx) => submitted = tx,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Tombol Simpan Pengeluaran harus langsung terlihat & dapat ditekan tanpa scroll
    final expenseBtn = find.text('Simpan Pengeluaran');
    expect(expenseBtn, findsOneWidget);
    expect(tester.getRect(expenseBtn).bottom <= 834, isTrue);

    // Pindah ke Pemasukan -> tombol berubah jadi Simpan Pemasukan dan tetap terlihat
    await tester.tap(find.text('Pemasukan'));
    await tester.pump(const Duration(milliseconds: 220));
    final incomeBtn = find.text('Simpan Pemasukan');
    expect(incomeBtn, findsOneWidget);
    expect(tester.getRect(incomeBtn).bottom <= 834, isTrue);

    // Tekan 5 + 000 + Simpan Pemasukan -> sukses submit 5000
    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(incomeBtn);
    await tester.pump(const Duration(milliseconds: 100));

    expect(submitted, isNotNull);
    expect(submitted!.amount, 5000);
    expect(submitted!.type, TransactionType.income);
  });

  testWidgets(
      'MainTabScreen swaps contextual orb (+, search, AI scan) and springs full-width navbar on Akun',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: MainTabScreen(initialIsDark: false),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Tab 0 (Beranda): orb '+' & navbar selebar 265dp (375 - 32 - 66 - 12)
    expect(find.byKey(const ValueKey<String>('plus_glyph')), findsOneWidget);
    double navWidth() => (tester
            .widget<LiquidGlassScaffold>(find.byType(LiquidGlassScaffold))
            .bottomNavigationBar as LiquidGlassTabBar)
        .width;
    expect(navWidth(), closeTo(265.0, 0.5));
    final double initialAkunRight = tester.getRect(find.text('Akun').first).right;

    // Tab 1 (Riwayat): transisi geser pegas halus dari kanan (bukan cut kaku 0ms) & orb berubah jadi Search
    await tester.tap(find.text('Riwayat').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 30));
    expect(tester.getRect(find.text('Riwayat Transaksi')).left,
        greaterThan(25.0));
    await _pumpSheetFrames(tester, 26);
    expect(tester.getRect(find.text('Riwayat Transaksi')).left,
        closeTo(20.0, 1.0));
    expect(find.byKey(const ValueKey<String>('search_glyph')), findsOneWidget);

    // Tab 2 (Analisa): orb berubah jadi Refresh Apple (arrow_clockwise) tanpa sparkles & memicu kalkulasi ulang
    await tester.tap(find.text('Analisa').first, warnIfMissed: false);
    await _pumpSheetFrames(tester, 26);
    expect(find.byIcon(CupertinoIcons.sparkles), findsNothing);
    expect(find.text('SKOR ARUS KAS'), findsOneWidget);
    expect(find.text('WAWASAN FINANSIAL'), findsOneWidget);
    expect(find.text('Pindai'), findsNothing);
    final aiOrb = find.byKey(const ValueKey<String>('ai_scan_glyph'));
    expect(aiOrb, findsOneWidget);
    expect(find.byIcon(CupertinoIcons.arrow_clockwise), findsOneWidget);
    await tester.tap(aiOrb);
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('MENGKALKULASI...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1650));

    // Tab 3 (Akun): orb kanan hilang & navbar melebar pegas ke 343dp (375 - 32)
    await tester.tap(find.text('Akun').first, warnIfMissed: false);
    await _pumpSheetFrames(tester, 35);
    expect(find.byKey(const ValueKey<String>('plus_glyph')), findsNothing);
    expect(find.byKey(const ValueKey<String>('search_glyph')), findsNothing);
    expect(find.byKey(const ValueKey<String>('ai_scan_glyph')), findsNothing);
    expect(find.byKey(const ValueKey<String>('right_orb_morph_slot')),
        findsNothing);
    expect(navWidth(), closeTo(343.0, 0.5));
    expect(tester.getRect(find.text('Akun').first).right,
        greaterThan(initialAkunRight + 40.0));

    // Kembali ke Beranda: navbar pegas menyusut kembali & orb '+' muncul lagi
    await tester.tap(find.text('Beranda').first, warnIfMissed: false);
    await _pumpSheetFrames(tester, 35);
    expect(navWidth(), closeTo(265.0, 0.5));
    expect(find.byKey(const ValueKey<String>('plus_glyph')), findsOneWidget);
  });

  testWidgets(
      'Swiping to delete in History shows floating Liquid Glass Urungkan pill, restores on tap, and commits after 4s',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MainTabScreen(
          initialIsDark: false,
          initialTransactions: sampleTransactions,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // Pindah ke tab Riwayat
    await tester.tap(find.text('Riwayat').first, warnIfMissed: false);
    await _pumpSheetFrames(tester, 26);
    expect(find.text('Alfamart Mantup Raya Lamongan'), findsWidgets);

    // Geser kiri baris Alfamart untuk hapus
    await tester.drag(
      find.byKey(const Key('hist_tx_1')),
      const Offset(-320, 0),
    );
    await _pumpSheetFrames(tester, 20);

    // Baris hilang sementara & Pill Urungkan muncul di atas navbar
    expect(find.byKey(const Key('hist_tx_1')), findsNothing);
    expect(find.byKey(const ValueKey<String>('undo_delete_pill')),
        findsOneWidget);
    expect(find.text('Alfamart Mantup Raya Lamongan dihapus'), findsOneWidget);
    expect(find.text('Urungkan'), findsOneWidget);

    // Tap Urungkan -> transaksi langsung pulih & pill tertutup
    await tester.tap(find.text('Urungkan'));
    await _pumpSheetFrames(tester, 18);
    expect(find.byKey(const Key('hist_tx_1')), findsOneWidget);
    expect(
        find.byKey(const ValueKey<String>('undo_delete_pill')), findsNothing);

    // Geser kiri lagi lalu swipe item ke-2 cepat -> item ke-1 terkomit & pill berganti ke item ke-2
    await tester.drag(
      find.byKey(const Key('hist_tx_1')),
      const Offset(-320, 0),
    );
    await _pumpSheetFrames(tester, 22);
    expect(find.text('Alfamart Mantup Raya Lamongan dihapus'), findsOneWidget);
    expect(find.text('Urungkan'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('hist_tx_2')),
      const Offset(-320, 0),
    );
    await _pumpSheetFrames(tester, 22);
    expect(find.byKey(const Key('hist_tx_1')), findsNothing);
    expect(find.byKey(const Key('hist_tx_2')), findsNothing);
    expect(find.text('Gaji Bulanan dihapus'), findsOneWidget);

    // Tunggu > 4 detik -> pill tertutup otomatis & hapus permanen
    for (int i = 0; i < 95; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('hist_tx_2')), findsNothing);
    expect(
        find.byKey(const ValueKey<String>('undo_delete_pill')), findsNothing);
  });

  testWidgets(
      'ProfileScreen omits Layar & ProMotion, Deploy guide, and rainbow micro-badges',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          isDark: false,
          onToggleTheme: () {},
          onOpenAutoNotif: () {},
          transactions: sampleTransactions,
          wallets: sampleWallets,
          userName: 'Deni Wahyudi',
          userEmail: 'deni@saku.id',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('Layar & ProMotion'), findsNothing);
    expect(find.text('144Hz Adaptive'), findsNothing);
    expect(find.text('ProMotion Dynamic Pacer • On-Device Engine'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('OPTIMASI SISTEM & BACKGROUND'),
      250,
    );
    expect(find.text('OPTIMASI SISTEM & BACKGROUND'), findsOneWidget);
    expect(find.text('Panduan Pasang di HP Asli'), findsNothing);
    expect(find.text('ANTI-MATI'), findsNothing);
    expect(find.text('DEPLOY'), findsNothing);
    expect(find.text('OPTIMAL'), findsNothing);
    expect(find.text('TERHUBUNG'), findsNothing);
  });
}
