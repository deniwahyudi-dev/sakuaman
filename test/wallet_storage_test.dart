import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:finances/models/bank_catalog.dart';
import 'package:finances/models/transaction.dart';
import 'package:finances/models/wallet_account.dart';
import 'package:finances/screens/profile_screen.dart';
import 'package:finances/services/wallet_storage.dart';
import 'package:finances/widgets/add_wallet_sheet.dart';
import 'package:finances/widgets/floating_glass_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WalletStorage & WalletAccount Isolation', () {
    test('preserves 500.000 user initialBalance instead of wiping it to 0', () async {
      await WalletStorage.save(WalletAccount.defaultWallets, 'u1');

      final bcaTemplate =
          BankTemplate.catalog.firstWhere((b) => b.id == 'jago');
      final jago = bcaTemplate.toWalletAccount(
        accountNo: '9988',
        initialBalance: 500000.0,
      );

      await WalletStorage.addWallet(jago, 'u1');
      final reloaded = await WalletStorage.load('u1');
      final savedJago = reloaded.firstWhere((w) => w.id == jago.id);

      expect(savedJago.initialBalance, 500000.0);
      expect(savedJago.calculateBalance(const []), 500000.0);
    });

    test('new duplicate BCA card keeps 550.000 intact without subtracting old -56.000 BCA history', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final oldBca = WalletAccount.defaultWallets.first.copyWith(
        initialBalance: 200000.0,
      );
      await WalletStorage.save([oldBca], 'u1');

      final pastTx = TransactionModel(
        id: 'tx_old_1',
        title: 'Belanja BCA Lama',
        amount: 56000,
        type: TransactionType.expense,
        category: 'Belanja',
        date: DateTime.fromMillisecondsSinceEpoch(now - 60000),
        source: 'BCA',
      );

      final bcaTemplate = BankTemplate.catalog.firstWhere((b) => b.id == 'bca');
      final secondBca = bcaTemplate.toWalletAccount(
        accountNo: '4519',
        initialBalance: 550000.0,
        createdAtMs: now,
      );

      await WalletStorage.addWallet(secondBca, 'u1');
      final wallets = await WalletStorage.load('u1');

      final primary = wallets[0];
      final secondary = wallets[1];

      expect(secondary.sourceKey, 'BCA · 4519');
      expect(primary.calculateBalance([pastTx]), 144000.0);
      // Kartu baru tidak boleh menjadi 494.000!
      expect(secondary.calculateBalance([pastTx]), 550000.0);

      // Transaksi baru khusus untuk kartu ke-2 tidak boleh memotong kartu ke-1
      final newTxOnSecond = TransactionModel(
        id: 'tx_new_2',
        title: 'Kopi Kartu 2',
        amount: 25000,
        type: TransactionType.expense,
        category: 'Makanan',
        date: DateTime.fromMillisecondsSinceEpoch(now + 5000),
        source: secondary.sourceKey,
      );

      expect(primary.calculateBalance([pastTx, newTxOnSecond]), 144000.0);
      expect(secondary.calculateBalance([pastTx, newTxOnSecond]), 525000.0);
    });

    test('fromJson infers createdAtMs from legacy template id and isolates Danamon vs DANA and empty source', () {
      const legacyId = 'bca_1796202783389';
      final decoded = WalletAccount.fromJson({
        'id': legacyId,
        'name': 'Bank Central Asia (BCA)',
        'sourceKey': 'BCA',
        'accountNo': '•••• 3389',
        'role': 'Prioritas',
        'initialBalance': 550000,
        'colorValue': 0xFF005BAC,
        'iconKey': 'building',
      });

      expect(decoded.createdAtMs, 1796202783389);

      final oldPastTx = TransactionModel(
        id: 't_old',
        title: 'Old BCA',
        amount: 56000,
        type: TransactionType.expense,
        category: 'Belanja',
        date: DateTime.fromMillisecondsSinceEpoch(1796202700000),
        source: 'BCA',
      );
      expect(decoded.calculateBalance([oldPastTx]), 550000.0);

      const danaWallet = WalletAccount(
        id: 'dana_1',
        name: 'DANA Indonesia',
        sourceKey: 'DANA',
        accountNo: '•••• 1111',
        role: 'E-Wallet',
        initialBalance: 100000,
        colorValue: 0xFF118EEA,
        iconKey: 'ewallet',
      );
      final danamonTx = TransactionModel(
        id: 't_danamon',
        title: 'Transfer Danamon',
        amount: 30000,
        type: TransactionType.expense,
        category: 'Lainnya',
        date: DateTime.now(),
        source: 'Danamon',
      );
      final emptySourceTx = TransactionModel(
        id: 't_empty',
        title: 'Unknown',
        amount: 20000,
        type: TransactionType.expense,
        category: 'Lainnya',
        date: DateTime.now(),
        source: '',
      );

      expect(danaWallet.calculateBalance([danamonTx, emptySourceTx]), 100000.0);
    });

    testWidgets('AddWalletSheet clears role from accountNo field and saves +500 Ribu accurately', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddWalletSheet(
              userId: 'u_widget',
              isDark: false,
              embeddedInGlass: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Bank Central Asia (BCA)'));
      await tester.pump(const Duration(milliseconds: 100));

      // Field label/no rekening tidak boleh terisi string role default
      expect(find.text('Prioritas • Saldo Utama'), findsNothing);

      await tester.tap(find.text('+500 Ribu'));
      await tester.pump();
      expect(find.textContaining('500.000'), findsOneWidget);
    });

    test('WalletAccount distinguishes real copyable numbers vs dummy placeholders and masks cleanly', () async {
      const dummy = WalletAccount(
        id: 'shopee_1796202781817',
        name: 'ShopeePay',
        sourceKey: 'ShopeePay',
        accountNo: '•••• 1817',
        role: 'E-Wallet',
        colorValue: 0xFFEE4D2D,
        iconKey: 'ewallet',
      );
      expect(dummy.hasRealAccountNumber, isFalse);
      expect(dummy.maskedAccountNo, '•••• 1817');

      const realWallet = WalletAccount(
        id: 'shopee_real',
        name: 'ShopeePay',
        sourceKey: 'ShopeePay',
        accountNo: '0812-3456-7890',
        role: 'E-Wallet',
        colorValue: 0xFFEE4D2D,
        iconKey: 'ewallet',
      );
      expect(realWallet.hasRealAccountNumber, isTrue);
      expect(realWallet.copyableAccountNumber, '081234567890');
      expect(realWallet.maskedAccountNo, '•••• 7890');

      final cashTemplate =
          BankTemplate.catalog.firstWhere((b) => b.id == 'cash');
      final cashWallet = cashTemplate.toWalletAccount(accountNo: '');
      expect(cashWallet.isCashWallet, isTrue);
      expect(cashWallet.accountNo, 'Dompet Fisik');
      expect(cashWallet.hasRealAccountNumber, isFalse);

      // WalletStorage.updateAccountNo preserves sourceKey & initialBalance
      await WalletStorage.save(
        [dummy.copyWith(initialBalance: 5000000.0)],
        'u_acc',
      );
      await WalletStorage.updateAccountNo(dummy.id, '081234567890', 'u_acc');
      final loaded = await WalletStorage.load('u_acc');
      final updated = loaded.first;
      expect(updated.accountNo, '081234567890');
      expect(updated.maskedAccountNo, '•••• 7890');
      expect(updated.sourceKey, 'ShopeePay');
      expect(updated.initialBalance, 5000000.0);
    });

    testWidgets('Wallet detail sheet shows Salin Nomor Rekening only when real account number is set', (tester) async {
      tester.view.physicalSize = const Size(375, 834);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const dummyWallet = WalletAccount(
        id: 'shopee_dummy',
        name: 'ShopeePay Dummy',
        sourceKey: 'ShopeePay',
        accountNo: '•••• 1817',
        role: 'E-Wallet',
        initialBalance: 5000000,
        colorValue: 0xFFEE4D2D,
        iconKey: 'ewallet',
      );
      const realWallet = WalletAccount(
        id: 'bca_real',
        name: 'BCA Real',
        sourceKey: 'BCA',
        accountNo: '5432109876',
        role: 'Utama',
        initialBalance: 1000000,
        colorValue: 0xFF005BAC,
        iconKey: 'building',
      );
      const cashWallet = WalletAccount(
        id: 'cash',
        name: 'Uang Tunai / Cash',
        sourceKey: 'Manual',
        accountNo: 'Dompet Fisik',
        role: 'Tunai',
        initialBalance: 250000,
        colorValue: 0xFF5856D6,
        iconKey: 'cash',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            isDark: false,
            onToggleTheme: () {},
            wallets: const [dummyWallet, realWallet, cashWallet],
            userName: 'Deni Wahyudi',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      Future<void> pumpSheet() async {
        for (int i = 0; i < 24; i++) {
          await tester.pump(const Duration(milliseconds: 30));
        }
      }

      // 1. Dummy placeholder wallet: no Salin Nomor Rekening, has Atur Nomor Rekening
      await tester.tap(find.text('ShopeePay Dummy'));
      await pumpSheet();
      expect(find.byType(FloatingGlassSheet), findsOneWidget);
      expect(find.text('Atur Nomor Rekening'), findsOneWidget);
      expect(find.text('Salin Nomor Rekening'), findsNothing);
      await tester.tap(find.text('Tutup'));
      await pumpSheet();

      // 2. Real account number wallet: masks display as •••• 9876 and enables Salin
      await tester.tap(find.text('BCA Real'));
      await pumpSheet();
      expect(find.text('•••• 9876'), findsOneWidget);
      expect(find.text('5432109876'), findsNothing);
      expect(find.text('Atur Nomor Rekening'), findsOneWidget);
      expect(find.text('Salin Nomor Rekening'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await pumpSheet();

      // 3. Cash wallet: neither Atur Nomor Rekening nor Salin Nomor Rekening
      await tester.tap(find.text('Uang Tunai / Cash'));
      await pumpSheet();
      expect(find.text('Atur Nomor Rekening'), findsNothing);
      expect(find.text('Salin Nomor Rekening'), findsNothing);
      await tester.tap(find.text('Tutup'));
      await pumpSheet();

      // 4. Open Atur Nomor Rekening on legacy dummy/role wallet -> uses built-in 0ms numpad,
      // does NOT pre-fill placeholder text, and keeps preview hint + Simpan Nomor visible on screen.
      await tester.tap(find.text('ShopeePay Dummy'));
      await pumpSheet();
      await tester.tap(find.text('Atur Nomor Rekening'));
      await pumpSheet();

      expect(find.text('•••• 1817'), findsNothing);
      expect(find.text('Ketik nomor rekening / HP e-wallet tanpa jeda keyboard'),
          findsOneWidget);
      expect(find.text('Simpan Nomor'), findsOneWidget);
      expect(tester.getRect(find.text('Simpan Nomor')).bottom <= 834, isTrue);

      for (final d in ['0', '8', '1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      expect(find.text('0812 3456'), findsOneWidget);
      expect(
        find.text('Di kartu tampil •••• 3456 • Tombol Salin aktif'),
        findsOneWidget,
      );
    });

    test('resolveMatchingWalletSource routes auto-catat safely and prevents ewallet double-counting', () {
      final now = DateTime.now();
      const ewalletCatchAll = WalletAccount(
        id: 'ewallet',
        name: 'GoPay & E-Wallet',
        sourceKey: 'GoPay',
        accountNo: '•••• 0812',
        role: 'E-Wallet',
        initialBalance: 100000.0,
        colorValue: 0xFF34C759,
        iconKey: 'ewallet',
      );
      const shopeeWallet = WalletAccount(
        id: 'shopee_1',
        name: 'ShopeePay',
        sourceKey: 'ShopeePay',
        accountNo: '•••• 1817',
        role: 'E-Wallet',
        initialBalance: 500000.0,
        colorValue: 0xFFEE4D2D,
        iconKey: 'ewallet',
      );
      const singleTaggedSeaBank = WalletAccount(
        id: 'seabank_only',
        name: 'SeaBank Indonesia',
        sourceKey: 'SeaBank · 9012',
        accountNo: '•••• 9012',
        role: 'Bunga Harian',
        initialBalance: 300000.0,
        colorValue: 0xFFFF5C26,
        iconKey: 'creditcard',
      );
      const twoTaggedBca1 = WalletAccount(
        id: 'bca_t1',
        name: 'BCA 1',
        sourceKey: 'BCA · 1111',
        accountNo: '•••• 1111',
        role: 'Utama',
        colorValue: 0xFF005BAC,
        iconKey: 'building',
      );
      const twoTaggedBca2 = WalletAccount(
        id: 'bca_t2',
        name: 'BCA 2',
        sourceKey: 'BCA · 2222',
        accountNo: '•••• 2222',
        role: 'Tabungan',
        colorValue: 0xFF005BAC,
        iconKey: 'building',
      );

      final all = [
        ewalletCatchAll,
        shopeeWallet,
        singleTaggedSeaBank,
        twoTaggedBca1,
        twoTaggedBca2,
      ];

      // Single tagged SeaBank menerima auto-notif SeaBank
      expect(
        WalletAccount.resolveMatchingWalletSource('SeaBank', all),
        'SeaBank · 9012',
      );
      // Kartu BCA ganda tanpa kartu utama tetap terisolasi (tidak menebak)
      expect(WalletAccount.resolveMatchingWalletSource('BCA', all), 'BCA');

      final txs = [
        TransactionModel(
          id: 'tx_spay',
          title: 'Alfamart',
          amount: 50000,
          type: TransactionType.expense,
          category: 'Belanja',
          date: now,
          source: 'ShopeePay',
        ),
        TransactionModel(
          id: 'tx_dana_fallback',
          title: 'Indomaret',
          amount: 20000,
          type: TransactionType.expense,
          category: 'Belanja',
          date: now,
          source: 'DANA',
        ),
      ];

      // ShopeePay diklaim oleh dompet ShopeePay khusus, tidak double-count di GoPay & E-Wallet!
      expect(shopeeWallet.calculateBalance(txs, allWallets: all), 450000.0);
      expect(ewalletCatchAll.calculateBalance(txs, allWallets: all), 80000.0);
    });
  });
}
