import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:finances/models/transaction.dart';
import 'package:finances/models/wallet_account.dart';
import 'package:finances/screens/auth_screen.dart';
import 'package:finances/screens/main_tab_screen.dart';
import 'package:finances/screens/profile_screen.dart';
import 'package:finances/screens/splash_screen.dart';
import 'package:finances/services/native_notification_service.dart';
import 'package:finances/services/preferences_service.dart';
import 'package:finances/services/system_optimization_service.dart';
import 'package:finances/widgets/floating_glass_sheet.dart';

Future<void> _pumpFrames(WidgetTester tester, [int count = 24]) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    NativeNotificationService().resetDeduplicationCache();
  });

  group('Security & System Optimization Tests', () {
    test('PreferencesService persists screen privacy and auto-notif states',
        () async {
      expect(await PreferencesService.isScreenPrivacyEnabled(), isFalse);
      expect(await PreferencesService.isAutoNotifEnabled(), isTrue);

      await PreferencesService.setScreenPrivacyEnabled(true);
      await PreferencesService.setAutoNotifEnabled(false);

      expect(await PreferencesService.isScreenPrivacyEnabled(), isTrue);
      expect(await PreferencesService.isAutoNotifEnabled(), isFalse);
    });

    test('NativeNotificationService allows SMS Bank packages and ignores core OS noise',
        () {
      final service = NativeNotificationService();

      // Core OS / self app ignored
      expect(
        service.processIncomingRaw(
          packageName: 'android',
          title: 'Transaksi QRIS Berhasil',
          body: 'Pembayaran Rp 50.000 di Indomaret berhasil.',
        ),
        isNull,
      );
      expect(
        service.processIncomingRaw(
          packageName: 'com.example.finances.finances',
          title: 'Transaksi QRIS Berhasil',
          body: 'Pembayaran Rp 50.000 di Indomaret berhasil.',
        ),
        isNull,
      );

      // Android SMS package should NOT be dropped by substring "android"
      final smsTx = service.processIncomingRaw(
        packageName: 'com.android.mms',
        title: 'SMS Banking BRImo',
        body: 'Pembayaran QRIS Rp 45.000 di Alfamart berhasil.',
      );
      expect(smsTx, isNotNull);
      expect(smsTx!.amount, 45000);
      expect(smsTx.source, 'BRI');
    });

    test('NativeNotificationService deduplicates repeated notifications within window',
        () {
      final service = NativeNotificationService();
      final t0 = DateTime(2026, 12, 2, 16, 0, 0);

      final first = service.processIncomingRaw(
        packageName: 'com.bca',
        title: 'Transaksi QRIS Berhasil',
        body: 'Pembayaran QRIS di KOPI KENANGAN sebesar Rp 28.000 berhasil.',
        now: t0,
      );
      expect(first, isNotNull);

      // Re-emitted within 12s window (e.g. notification shade update) -> ignored
      final dup = service.processIncomingRaw(
        packageName: 'com.bca',
        title: 'Transaksi QRIS Berhasil',
        body: 'Pembayaran QRIS di KOPI KENANGAN sebesar Rp 28.000 berhasil.',
        now: t0.add(const Duration(seconds: 5)),
      );
      expect(dup, isNull);

      // Outside 12s window -> valid distinct purchase
      final second = service.processIncomingRaw(
        packageName: 'com.bca',
        title: 'Transaksi QRIS Berhasil',
        body: 'Pembayaran QRIS di KOPI KENANGAN sebesar Rp 28.000 berhasil.',
        now: t0.add(const Duration(seconds: 15)),
      );
      expect(second, isNotNull);
    });

    test('SystemOptimizationStatus normalizes OEM manufacturer names', () {
      const xiaomi = SystemOptimizationStatus(
        manufacturer: 'Xiaomi',
        brand: 'Redmi',
        model: '2407FPN8E',
        sdkInt: 35,
        isIgnoringBatteryOptimizations: true,
        isScreenPrivacyEnabled: false,
        isAndroidNative: true,
      );
      expect(xiaomi.normalizedBrandKey, 'xiaomi');
      expect(xiaomi.displayDeviceLabel, 'Xiaomi 2407FPN8E');
    });

    testWidgets(
        'ProfileScreen uses SakuAman branding, Screen Privacy toggle, and native background CTAs',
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
            transactions: [
              TransactionModel(
                id: 'tx_1',
                title: 'Kopi',
                amount: 25000,
                type: TransactionType.expense,
                category: 'Makanan',
                date: DateTime(2026, 12, 2),
                source: 'BCA',
              ),
            ],
            wallets: const [
              WalletAccount(
                id: 'w_bca',
                name: 'Bank Central Asia (BCA)',
                sourceKey: 'BCA',
                accountNo: '•••• 1234',
                role: 'Utama',
                initialBalance: 100000,
                colorValue: 0xFF005BAC,
                iconKey: 'building',
              ),
            ],
            userName: 'Deni Wahyudi',
            userEmail: 'deni@sakuaman.id',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Footer updated to SakuAman
      await tester.scrollUntilVisible(
        find.text('SakuAman v2.0 • Liquid Glass Edition'),
        250,
      );
      expect(find.text('SakuAman v2.0 • Liquid Glass Edition'), findsOneWidget);
      expect(find.text('Saku v2.0 • Liquid Glass Edition'), findsNothing);

      // Security sheet has Privasi Layar & Recents toggle
      await tester.scrollUntilVisible(find.text('Kunci Biometrik / PIN'), -250);
      await tester.tap(find.text('Kunci Biometrik / PIN'));
      await _pumpFrames(tester);
      expect(find.byType(FloatingGlassSheet), findsOneWidget);
      expect(find.text('Privasi Layar & Recents'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await _pumpFrames(tester);
      expect(find.byType(FloatingGlassSheet), findsNothing);

      // Battery optimization sheet uses SakuAman & direct action CTA
      await tester.scrollUntilVisible(find.text('Bypass Penghemat Daya'), 250);
      await tester.tap(find.text('Bypass Penghemat Daya'));
      await _pumpFrames(tester);
      expect(find.text('2. Anti-Mati Latar Belakang'), findsOneWidget);
      expect(
          find.text('Bebaskan Penghemat Baterai Sekarang'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await _pumpFrames(tester);

      // Auto-Start sheet uses SakuAman & direct action CTA
      await tester.scrollUntilVisible(
          find.text('Izin Mulai Otomatis per Merk'), 250);
      await tester.tap(find.text('Izin Mulai Otomatis per Merk'));
      await _pumpFrames(tester);
      expect(find.text('3. Izin Mulai Otomatis (Auto-Start)'), findsOneWidget);
      expect(find.text('Buka Pengaturan Mulai Otomatis'), findsOneWidget);
    });

    test('PreferencesService persists and clears local profile display name',
        () async {
      expect(await PreferencesService.getDisplayName(), isNull);
      await PreferencesService.setDisplayName('  Deni Wahyudi  ');
      expect(await PreferencesService.getDisplayName(), 'Deni Wahyudi');
      await PreferencesService.setDisplayName('   ');
      expect(await PreferencesService.getDisplayName(), isNull);
    });

    testWidgets(
        'SplashScreen animates SakuLogo first before routing straight to MainTabScreen without AuthScreen',
        (tester) async {
      tester.view.physicalSize = const Size(375, 834);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: SplashScreen(
            isDark: false,
            hasSeenOnboarding: true,
            initialBiometricLocked: true,
          ),
        ),
      );

      // Selama 900ms animasi ikon Saku berjalan, belum pindah ke MainTabScreen / lock overlay
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('SakuAman Terkunci'), findsNothing);

      // Setelah 1200ms timer + 400ms transisi -> masuk MainTabScreen locked langsung tanpa AuthScreen
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(AuthScreen), findsNothing);
      expect(find.byType(MainTabScreen), findsOneWidget);
      expect(find.text('SakuAman Terkunci'), findsOneWidget);

      // Pump sisa timer delayed 420ms agar tidak meninggalkan pending timer saat dispose
      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
