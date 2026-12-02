import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:finances/models/transaction.dart';
import 'package:finances/models/wallet_account.dart';
import 'package:finances/screens/ai_insights_screen.dart';
import 'package:finances/screens/dashboard_screen.dart';
import 'package:finances/screens/history_screen.dart';
import 'package:finances/screens/main_tab_screen.dart';
import 'package:finances/screens/notification_listener_screen.dart';
import 'package:finances/screens/profile_screen.dart';
import 'package:finances/widgets/add_transaction_sheet.dart';
import 'package:finances/widgets/bank_logo_badge.dart';
import 'package:finances/widgets/floating_glass_sheet.dart';
import 'package:finances/widgets/liquid_top_bar.dart';
import 'package:finances/widgets/receipt_scanner_sheet.dart';
import 'package:finances/widgets/saku_logo.dart';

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
    expect(find.byType(SheetDragHandle), findsOneWidget);
    expect(find.text('Struk Singkat'), findsOneWidget);
    expect(find.text('Pengeluaran'), findsWidgets);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Beli kebutuhan rumah'), findsOneWidget);

    // No close X icon; dragging down closes modal cleanly
    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);
    await tester.drag(find.text('Struk Singkat'), const Offset(0, 220));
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

    expect(find.byType(SheetDragHandle), findsOneWidget);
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

    // Tombol Simpan Pengeluaran harus langsung terlihat & punya Apple grabber pill seragam
    expect(find.byType(SheetDragHandle), findsOneWidget);
    final expenseBtn = find.text('Simpan Pengeluaran');
    expect(expenseBtn, findsOneWidget);
    expect(tester.getRect(expenseBtn).bottom <= 834, isTrue);
    expect(find.text('Makanan'), findsOneWidget);
    final double heightAtExpense =
        tester.getSize(find.byType(AddTransactionSheet)).height;

    // Pindah ke Pemasukan -> pill slider bergeser halus & kategori bertukar dengan cross-transition
    await tester.tap(find.text('Pemasukan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.text('Makanan'), findsOneWidget);
    expect(find.text('Gaji'), findsOneWidget);
    expect(tester.getSize(find.byType(AddTransactionSheet)).height,
        equals(heightAtExpense));

    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    final incomeBtn = find.text('Simpan Pemasukan');
    expect(incomeBtn, findsOneWidget);
    expect(find.text('Makanan'), findsNothing);
    expect(find.text('Gaji'), findsOneWidget);
    expect(tester.getRect(incomeBtn).bottom <= 834, isTrue);

    // Tinggi sheet & posisi hero nominal harus 100% stabil antara Rp 0 dan Rp 5.000 (bebas kedip/loncat)
    final double heightAtZero =
        tester.getSize(find.byType(AddTransactionSheet)).height;
    final double dompetTopAtZero =
        tester.getTopLeft(find.text('DOMPET & REKENING')).dy;

    // Tekan 5 + 000 + Simpan Pemasukan -> sukses submit 5000 tanpa geser layout
    await tester.tap(find.text('5'));
    await tester.tap(find.text('000'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Saldo setelah masuk: Rp 150.188'), findsOneWidget);
    expect(tester.getSize(find.byType(AddTransactionSheet)).height,
        equals(heightAtZero));
    expect(tester.getTopLeft(find.text('DOMPET & REKENING')).dy,
        equals(dompetTopAtZero));

    // Pilih dompet & geser kategori secara horizontal tanpa mendut/overflow
    await tester.ensureVisible(find.text('Bank Mandiri'));
    await tester.pump();
    await tester.tap(find.text('Bank Mandiri'));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.ensureVisible(find.text('Bonus'));
    await tester.pump();
    await tester.tap(find.text('Bonus'));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(incomeBtn);
    await tester.pump(const Duration(milliseconds: 100));

    expect(submitted, isNotNull);
    expect(submitted!.amount, 5000);
    expect(submitted!.type, TransactionType.income);
    expect(submitted!.source, 'Mandiri');
    expect(submitted!.category, 'Bonus');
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

    // Tab 0 (Beranda): orb '+' & navbar selebar 265dp (375 - 32 - 66 - 12), margin bawah seimbang (16dp saat bottomInset = 0)
    expect(find.byKey(const ValueKey<String>('plus_glyph')), findsOneWidget);
    LiquidGlassTabBar tabBarWidget() => tester
        .widget<LiquidGlassScaffold>(find.byType(LiquidGlassScaffold))
        .bottomNavigationBar as LiquidGlassTabBar;
    double navWidth() => tabBarWidget().width;
    expect(navWidth(), closeTo(265.0, 0.5));
    expect(tabBarWidget().margin, const EdgeInsets.only(left: 16.0, bottom: 16.0));
    final double initialAkunRight = tester.getRect(find.text('Akun').first).right;

    // Tab 1 (Riwayat): transisi VisionOS Focus Dissolve (buram ke fokus di tempat tanpa geser X) & orb berubah jadi Search
    await tester.tap(find.text('Riwayat').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.byKey(const ValueKey<String>('tab_focus_blur_1')),
        findsOneWidget);
    expect(tester.getRect(find.text('Riwayat Transaksi')).left,
        closeTo(20.0, 6.0));
    await _pumpSheetFrames(tester, 26);
    expect(find.byKey(const ValueKey<String>('tab_focus_blur_1')), findsNothing);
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
    await _pumpSheetFrames(tester, 32);
    expect(find.text('Alfamart Mantup Raya Lamongan dihapus'), findsOneWidget);
    expect(find.text('Urungkan'), findsOneWidget);

    // Geser kecil lalu lepas -> tidak langsung hilang & memantul balik dengan pegas
    final undoGlassFinder = find.descendant(
      of: find.byKey(const ValueKey<String>('undo_delete_pill')),
      matching: find.byType(LiquidGlassLens),
    );
    final pillCenter =
        tester.getCenter(find.text('Alfamart Mantup Raya Lamongan dihapus'));
    final double undoTopBefore = tester.getTopLeft(undoGlassFinder).dy;
    final undoLensStyle = tester.widget<LiquidGlassLens>(undoGlassFinder).style;
    expect(undoLensStyle.color.a, closeTo(0xBA / 255.0, 0.03));
    expect(undoLensStyle.blur, closeTo(2.5, 0.1));
    final dragGesture = await tester.startGesture(pillCenter);
    await dragGesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 40));
    expect(
      tester.getTopLeft(undoGlassFinder).dy,
      greaterThan(undoTopBefore),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await dragGesture.up();
    await _pumpSheetFrames(tester, 18);
    expect(find.text('Urungkan'), findsOneWidget);
    expect(
      tester.getTopLeft(undoGlassFinder).dy,
      closeTo(undoTopBefore, 1.5),
    );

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
    expect(find.text('${sampleWallets.length} Rekening • Offline-First'),
        findsOneWidget);
    expect(find.text('deni@saku.id'), findsNothing);
    expect(find.text('deni@saku.id • Saku ID'), findsNothing);
    expect(find.text('SakuAman Vault Aktif'), findsNothing);
    expect(find.text('Keluar Akun'), findsNothing);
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

  testWidgets(
      'ProfileScreen Akun & Pengaturan buttons open bouncy FloatingGlassSheet and dismiss cleanly',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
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

    // 1. Akun hero pod -> FloatingGlassSheet + editable Nama + Simpan/Tutup
    await tester.tap(find.text('Deni Wahyudi'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.byType(LiquidGlassLens), findsOneWidget);
    expect(find.text('Profil Lokal • On-Device'), findsOneWidget);
    expect(find.text('Status Vault'), findsNothing);
    expect(find.text('Founder Edition'), findsNothing);
    expect(find.text('Dompet Terhubung'), findsOneWidget);
    expect(find.text('${sampleWallets.length} Rekening'), findsOneWidget);
    expect(find.text('Total Catatan'), findsOneWidget);
    expect(find.text('${sampleTransactions.length} Transaksi'), findsOneWidget);
    expect(find.text('Kunci Aplikasi'), findsOneWidget);

    await tester.enterText(find.byType(CupertinoTextField), 'Raka Pratama');
    await tester.pump();
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('RP'), findsOneWidget);

    await tester.tap(find.text('Simpan'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);
    expect(find.text('Raka Pratama'), findsOneWidget);

    // 2. Wallet row -> Wallet detail FloatingGlassSheet -> Atur Saldo Awal (EditWalletBalanceSheet)
    await tester.tap(find.text('Bank Central Asia (BCA)'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('Atur Saldo Awal'), findsOneWidget);

    await tester.tap(find.text('Atur Saldo Awal'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('Simpan Saldo Awal'), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);

    // 3. Tambah Rekening / Dompet -> Step 1 -> Step 2 dynamic height resize inside FloatingGlassSheet
    await tester.tap(find.text('Tambah Rekening / Dompet'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('Pilih Bank / Dompet'), findsOneWidget);

    await tester.tap(find.text('Bank Central Asia (BCA)').last);
    await _pumpSheetFrames(tester);
    expect(find.text('Simpan Rekening Baru'), findsOneWidget);

    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);

    // 4. Ekspor & Cadangkan Data -> FloatingGlassSheet -> Batal
    await tester.scrollUntilVisible(
      find.text('Ekspor & Cadangkan Data'),
      250,
    );
    await tester.tap(find.text('Ekspor & Cadangkan Data'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('Ekspor ke CSV (Spreadsheet)'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);

    // Keluar Akun telah dihapus untuk arsitektur Pure Offline
    expect(find.text('Keluar Akun'), findsNothing);

    // 5. Panduan Optimasi (Izin Mulai Otomatis per Merk) -> FloatingGlassSheet + drag-to-dismiss
    await tester.scrollUntilVisible(
      find.text('Izin Mulai Otomatis per Merk'),
      250,
    );
    await tester.tap(find.text('Izin Mulai Otomatis per Merk'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('3. Izin Mulai Otomatis (Auto-Start)'), findsOneWidget);

    await tester.fling(
      find.text('3. Izin Mulai Otomatis (Auto-Start)'),
      const Offset(0, 320),
      1000,
    );
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);
  });

  testWidgets(
      'NotificationListenerScreen renders Apple settings layout without AI-slop badges and opens FloatingGlassSheet tester',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: NotificationListenerScreen(
          onTransactionDetected: (_) {},
          isDark: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Auto-Catat'), findsOneWidget);
    expect(find.text('Listener Notifikasi'), findsOneWidget);
    expect(find.text('DIDUKUNG OTOMATIS'), findsOneWidget);
    expect(find.text('SIMULASI NOTIFIKASI'), findsOneWidget);
    expect(find.byType(BankLogoBadge), findsWidgets);

    // AI-slop elements must be gone
    expect(find.text('On-Device AI'), findsNothing);
    expect(find.text('Bebas Biaya'), findsNothing);
    expect(find.text('Jalankan Engine Parser'), findsNothing);
    expect(find.text('SALURAN TERHUBUNG'), findsNothing);
    expect(find.text('6 Aktif'), findsNothing);
    expect(find.text('Alfamart Belanja'), findsNothing);
    expect(find.text('GoRide Transport'), findsNothing);

    await tester.ensureVisible(find.text('Uji Teks Kustom...'));
    await tester.pump();
    expect(find.text('Uji Teks Kustom...'), findsOneWidget);
    expect(find.text('Kopi Kenangan'), findsOneWidget);
    expect(find.text('GoRide'), findsOneWidget);
    expect(find.text('SPBU Pertamina'), findsOneWidget);

    await tester.tap(find.text('Uji Teks Kustom...'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);
    expect(find.text('Uji Teks Notifikasi'), findsOneWidget);

    await tester.tap(find.text('Simulasikan Catat'));
    await _pumpSheetFrames(tester, 6);
    expect(find.text('Tempel atau ketik isi notifikasi dulu.'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await _pumpSheetFrames(tester);
    expect(find.byType(FloatingGlassSheet), findsNothing);
  });

  testWidgets(
      'MainTabScreen tightens dock bottom gap proportionally when system gesture inset is present',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(375, 834),
            padding: EdgeInsets.only(bottom: 24.0),
          ),
          child: MainTabScreen(initialIsDark: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final tabBar = tester
        .widget<LiquidGlassScaffold>(find.byType(LiquidGlassScaffold))
        .bottomNavigationBar as LiquidGlassTabBar;
    expect(tabBar.margin, const EdgeInsets.only(left: 16.0, bottom: 4.0));

    final orbPositioned = tester.widget<Positioned>(
      find.byKey(const ValueKey<String>('right_orb_morph_slot')),
    );
    expect(orbPositioned.bottom, 28.0);
    expect(orbPositioned.right, 16.0);
  });

  testWidgets(
      'AIInsightsScreen shows cashflow surplus in Hero pill without duplicating 50/30/20 breakdown and omits shield footer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final txDate = DateTime(now.year, now.month, 1);
    final txs = [
      TransactionModel(
        id: '1',
        title: 'Gaji Utama',
        amount: 7000000,
        type: TransactionType.income,
        category: 'Gaji',
        date: txDate,
      ),
      TransactionModel(
        id: '2',
        title: 'Beli Makan',
        amount: 100000,
        type: TransactionType.expense,
        category: 'Makanan',
        date: txDate,
      ),
      TransactionModel(
        id: '3',
        title: 'Transport Harian',
        amount: 40000,
        type: TransactionType.expense,
        category: 'Transportasi',
        date: txDate,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: AIInsightsScreen(
          transactions: txs,
          isDark: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Analisa Finansial'), findsOneWidget);
    expect(find.text('Surplus +Rp 6.860.000'), findsOneWidget);
    expect(find.text('Masuk Rp 7 jt • Keluar Rp 140 rb'), findsOneWidget);
    expect(find.text('Saving 98%'), findsNothing);
    expect(find.text('Rp 140 rb • Maks 50%'), findsOneWidget);
    expect(
      find.text('Kalkulasi lokal di prosesor HP • Privasi mutlak tanpa cloud'),
      findsNothing,
    );
  });

  testWidgets(
      'Inline Catat Manual sheet stretches horizontally on empty-area pan while keeping KATEGORI scroll steady',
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

    // Buka Dock '+' lalu masuk ke Catat Manual (form inline)
    await tester.tap(find.byKey(const ValueKey<String>('plus_glyph')));
    await _pumpSheetFrames(tester, 22);
    expect(find.text('Catat Manual'), findsOneWidget);

    await tester.tap(find.text('Catat Manual'));
    await _pumpSheetFrames(tester, 28);
    expect(find.text('Simpan Pengeluaran'), findsOneWidget);

    final double initialSheetLeft =
        tester.getTopLeft(find.byType(AddTransactionSheet)).dx;
    final double initialSheetRight =
        tester.getTopRight(find.byType(AddTransactionSheet)).dx;

    // 1a. Tahan & geser kanan di area kosong Hero Nominal -> sisi kiri jadi penahan (<=5px), sisi kanan melar lebih jauh
    final rightDrag =
        await tester.startGesture(tester.getCenter(find.text('Rp 0')));
    for (int i = 0; i < 6; i++) {
      await rightDrag.moveBy(const Offset(18, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final double rightDragLeftShift =
        tester.getTopLeft(find.byType(AddTransactionSheet)).dx -
            initialSheetLeft;
    final double rightDragRightShift =
        tester.getTopRight(find.byType(AddTransactionSheet)).dx -
            initialSheetRight;
    expect(rightDragLeftShift, greaterThan(0.5));
    expect(rightDragLeftShift, lessThanOrEqualTo(5.0));
    expect(rightDragRightShift, greaterThan(rightDragLeftShift));

    // Lepas -> sheet membal kembali ke posisi awal
    await rightDrag.up();
    await _pumpSheetFrames(tester, 24);
    expect(
      tester.getTopLeft(find.byType(AddTransactionSheet)).dx,
      closeTo(initialSheetLeft, 0.5),
    );

    // 1b. Tahan & geser kiri di area kosong Hero Nominal -> sisi kanan tertahan (<=5px), sisi kiri melar lebih jauh
    final leftDrag =
        await tester.startGesture(tester.getCenter(find.text('Rp 0')));
    for (int i = 0; i < 6; i++) {
      await leftDrag.moveBy(const Offset(-18, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final double leftDragLeftPull =
        initialSheetLeft -
            tester.getTopLeft(find.byType(AddTransactionSheet)).dx;
    final double leftDragRightAnchorShift =
        initialSheetRight -
            tester.getTopRight(find.byType(AddTransactionSheet)).dx;
    expect(leftDragRightAnchorShift, greaterThan(0.5));
    expect(leftDragRightAnchorShift, lessThanOrEqualTo(5.0));
    expect(leftDragLeftPull, greaterThan(leftDragRightAnchorShift));

    await leftDrag.up();
    await _pumpSheetFrames(tester, 24);
    expect(
      tester.getTopRight(find.byType(AddTransactionSheet)).dx,
      closeTo(initialSheetRight, 0.5),
    );

    // 2. Geser horizontal pada baris KATEGORI ('Makanan' -> kanan/kiri) -> sheet TIDAK bergeser ke samping
    final catDrag =
        await tester.startGesture(tester.getCenter(find.text('Makanan')));
    for (int i = 0; i < 6; i++) {
      await catDrag.moveBy(const Offset(-18, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.getTopLeft(find.byType(AddTransactionSheet)).dx,
      closeTo(initialSheetLeft, 0.5),
    );
    expect(
      tester.getTopRight(find.byType(AddTransactionSheet)).dx,
      closeTo(initialSheetRight, 0.5),
    );
    await catDrag.up();
  });

  testWidgets(
      'Biometric lock overlay uses Apple Privacy Glass with thumb-zone CTA and Material typography',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MainTabScreen(
          initialIsDark: false,
          initialTransactions: sampleTransactions,
          initialBiometricLocked: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 180));

    // Apple Privacy Glass: pakai SakuLogo + Material typography, bebas green shield AI slop
    expect(find.byType(SakuLogo), findsAtLeastNWidgets(1));
    expect(find.text('SakuAman Terkunci'), findsOneWidget);
    expect(find.text('Gunakan sidik jari atau PIN perangkat'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.lock_shield_fill), findsNothing);
    expect(
      find.ancestor(
        of: find.text('SakuAman Terkunci'),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.type == MaterialType.transparency,
        ),
      ),
      findsOneWidget,
    );

    // Ergonomic thumb zone (CTA di 45% bawah layar) & bebas Keluar Akun
    final double unlockCenterY = tester.getCenter(find.text('Buka Kunci')).dy;
    expect(unlockCenterY, greaterThan(834 * 0.55));
    expect(find.text('Keluar Akun'), findsNothing);

    // Tap Buka Kunci saat biometric pref false -> overlay fade-out dan ter-unmount
    await tester.tap(find.text('Buka Kunci'));
    await _pumpSheetFrames(tester, 16);
    expect(find.text('SakuAman Terkunci'), findsNothing);
  });

  testWidgets(
      'FloatingGlassSheet in Pengaturan aligns bottom margin with navbar when gesture bar inset is present',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(bottom: 24.0);
    tester.view.padding = const FakeViewPadding(bottom: 24.0);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);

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
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Deni Wahyudi'));
    await _pumpSheetFrames(tester, 36);
    expect(find.byType(FloatingGlassSheet), findsOneWidget);

    final double sheetBottom = tester
        .getBottomLeft(
          find.descendant(
            of: find.byType(FloatingGlassSheet),
            matching: find.byType(LiquidGlassLens),
          ),
        )
        .dy;
    // Sejajar posisi Navbar / Dock '+' (24px gesture inset + 4px margin = 28px dari 834 = 806)
    expect(834.0 - sheetBottom, closeTo(28.0, 1.5));
  });

  testWidgets(
      'Auto-Catat pill stays pinned during Beranda scroll, uses jelly touch, and aligns with Kembali pill',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 560);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(top: 32.0);
    tester.view.padding = const FakeViewPadding(top: 32.0);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);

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

    final autoPillLensFinder = find.descendant(
      of: find.byType(FloatingHeaderPill),
      matching: find.byType(LiquidGlassLens),
    );
    expect(autoPillLensFinder, findsOneWidget);

    final Rect autoPillRectBefore = tester.getRect(autoPillLensFinder);
    final double aktivitasTopBefore =
        tester.getTopLeft(find.text('Aktivitas Terkini')).dy;

    final autoPillLens = tester.widget<LiquidGlassLens>(autoPillLensFinder);
    expect(autoPillLens.touch, isNotNull);
    expect(autoPillLens.touch!.flex?.maxPull, 22);
    expect(autoPillRectBefore.size, const Size(118, 38));
    expect(autoPillRectBefore.top, closeTo(38.0, 0.5));

    // Scroll Beranda ke bawah via header daftar (di luar BalanceCard)
    await tester.drag(find.text('Aktivitas Terkini'), const Offset(0, -160));
    await tester.pump(const Duration(milliseconds: 200));

    final Rect autoPillRectAfter = tester.getRect(autoPillLensFinder);
    final double aktivitasTopAfter =
        tester.getTopLeft(find.text('Aktivitas Terkini')).dy;
    expect(aktivitasTopAfter, lessThan(aktivitasTopBefore - 60));
    expect(autoPillRectAfter.top, closeTo(autoPillRectBefore.top, 0.5));
    expect(autoPillRectAfter.right, closeTo(autoPillRectBefore.right, 0.5));

    // Tetap responsif di-tap setelah scroll
    await tester.tap(find.text('Auto-Catat'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(openedAutoNotif, isTrue);

    // Bandingkan keselarasan dengan tombol < Kembali di NotificationListenerScreen
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationListenerScreen(
          onTransactionDetected: (_) {},
          isDark: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final kembaliPillLensFinder = find.descendant(
      of: find.byType(FloatingHeaderPill),
      matching: find.byType(LiquidGlassLens),
    );
    expect(kembaliPillLensFinder, findsOneWidget);
    final Rect kembaliRect = tester.getRect(kembaliPillLensFinder);
    expect(kembaliRect.top, closeTo(autoPillRectBefore.top, 0.5));
    expect(kembaliRect.size, autoPillRectBefore.size);
  });

  testWidgets(
      'FloatingGlassSheet switches to liteGlass and disables touch flex while IME keyboard is open',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(375, 834);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300.0);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.transparent,
          child: FloatingGlassSheet(
            isDark: false,
            builder: (context, close) => const SizedBox(
              height: 180,
              child: Center(child: Text('Modal Input Test')),
            ),
          ),
        ),
      ),
    );
    await _pumpSheetFrames(tester, 18);

    final lensFinder = find.descendant(
      of: find.byType(FloatingGlassSheet),
      matching: find.byType(LiquidGlassLens),
    );
    expect(lensFinder, findsOneWidget);

    final lensKeyboardOpen = tester.widget<LiquidGlassLens>(lensFinder);
    expect(lensKeyboardOpen.style.liteGlass, isTrue);
    expect(lensKeyboardOpen.touch, isNull);

    // Tutup keyboard: kembali ke shader full & touch flex aktif
    tester.view.viewInsets = FakeViewPadding.zero;
    await _pumpSheetFrames(tester, 8);
    final lensKeyboardClosed = tester.widget<LiquidGlassLens>(lensFinder);
    expect(lensKeyboardClosed.style.liteGlass, isFalse);
    expect(lensKeyboardClosed.touch, isNotNull);
  });
}
