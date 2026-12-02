import 'package:flutter_test/flutter_test.dart';
import 'package:finances/models/transaction.dart';
import 'package:finances/services/notification_parser.dart';

void main() {
  group('NotificationParserEngine', () {
    test('extracts GoRide instead of Rp 18 when membayar appears before Rp nominal', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'com.gojek.app',
        title: 'Pembayaran GoPay Berhasil',
        body: 'Kamu telah membayar Rp 18.500 ke GoRide.',
      );

      expect(res, isNotNull);
      expect(res!.title, 'GoRide');
      expect(res.amount, 18500);
      expect(res.type, TransactionType.expense);
      expect(res.category, 'Transportasi');
      expect(res.source, 'GoPay');
    });

    test('preserves uppercase acronyms like SPBU in merchant title', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'BRImo',
        title: 'Transaksi QRIS Sukses',
        body: 'Pembayaran QRIS Rp 120.000 di SPBU PERTAMINA berhasil diproses.',
      );

      expect(res, isNotNull);
      expect(res!.title, 'SPBU Pertamina');
      expect(res.amount, 120000);
      expect(res.category, 'Transportasi');
      expect(res.source, 'BRI');
    });

    test('extracts merchant after Rp nominal when bayar/qris precedes nominal', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'BCA Mobile',
        title: 'QRIS Berhasil',
        body: 'Bayar Rp 32.000 di Kopi Kenangan menggunakan BCA Mobile.',
      );

      expect(res, isNotNull);
      expect(res!.title, 'Kopi Kenangan');
      expect(res.amount, 32000);
      expect(res.category, 'Makanan');
      expect(res.source, 'BCA');
    });

    test('extracts income sender without nominal leakage', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'Mandiri Livin',
        title: 'Transfer Masuk',
        body: 'Kamu menerima uang masuk sebesar Rp 1.500.000 dari Budi Santoso.',
      );

      expect(res, isNotNull);
      expect(res!.type, TransactionType.income);
      expect(res.title, 'Transfer dari Budi Santoso');
      expect(res.amount, 1500000);
      expect(res.source, 'Mandiri');
    });

    test('falls back safely when notification contains nominal without merchant', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'DANA',
        title: 'Transaksi Berhasil',
        body: 'Pembayaran sebesar Rp 50.000 berhasil diproses.',
      );

      expect(res, isNotNull);
      expect(res!.amount, 50000);
      expect(res.title.startsWith('Rp'), false);
      expect(res.title, 'Pengeluaran DANA');
    });

    test('parses SeaBank QRIS at Alfamart accurately and strips channel noise', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'id.co.seabank.android',
        title: 'Pembayaran QRIS Berhasil',
        body: 'Pembayaran sebesar Rp25.000 ke ALFAMART MERR berhasil dilakukan.',
      );

      expect(res, isNotNull);
      expect(res!.source, 'SeaBank');
      expect(res.amount, 25000);
      expect(res.type, TransactionType.expense);
      expect(res.category, 'Belanja');
      expect(res.title, 'Alfamart Merr');
    });

    test('parses DANA QRIS at Indomaret and ignores trailing via QRIS DANA text', () {
      final res = NotificationParserEngine.parseNotification(
        appOrSender: 'id.dana',
        title: 'Pembayaran Berhasil',
        body: 'Bayar Rp 18.000 ke Indomaret via QRIS DANA.',
      );

      expect(res, isNotNull);
      expect(res!.source, 'DANA');
      expect(res.amount, 18000);
      expect(res.category, 'Belanja');
      expect(res.title, 'Indomaret');
    });

    test('prioritizes sender package over counterparty bank names and isolates blu/Danamon/Jago', () {
      final bluRes = NotificationParserEngine.parseNotification(
        appOrSender: 'com.bcadigital.blu',
        title: 'Transaksi blu Berhasil',
        body: 'Pembayaran QRIS Rp 45.000 ke Solaria via blu by BCA sukses.',
      );
      expect(bluRes, isNotNull);
      expect(bluRes!.source, 'blu');
      expect(bluRes.title, 'Solaria');
      expect(bluRes.category, 'Makanan');

      final danamonRes = NotificationParserEngine.parseNotification(
        appOrSender: 'id.co.danamon.dbank',
        title: 'Pembayaran QRIS Berhasil',
        body: 'Transaksi Rp 75.000 ke Indomaret via QRIS D-Bank PRO berhasil.',
      );
      expect(danamonRes, isNotNull);
      expect(danamonRes!.source, 'Danamon');

      final seaBankIncome = NotificationParserEngine.parseNotification(
        appOrSender: 'id.co.seabank.android',
        title: 'Transfer Masuk',
        body: 'Kamu menerima transfer Rp 500.000 dari BCA berhasil.',
      );
      expect(seaBankIncome, isNotNull);
      expect(seaBankIncome!.source, 'SeaBank');
      expect(seaBankIncome.type, TransactionType.income);

      final genericWordDana = NotificationParserEngine.parseNotification(
        appOrSender: 'SMS Bank',
        title: 'Info Transaksi',
        body: 'Menerima dana masuk sebesar Rp 200.000 ke rekening SeaBank berhasil.',
      );
      expect(genericWordDana, isNotNull);
      expect(genericWordDana!.source, 'SeaBank');
      expect(genericWordDana.type, TransactionType.income);
    });

    test('treats QRIS payment received by merchant as expense and parses EN comma totals', () {
      final merchantAccepted = NotificationParserEngine.parseNotification(
        appOrSender: 'id.co.seabank.android',
        title: 'QRIS Berhasil',
        body: 'Pembayaran QRIS IDR 35,000.00 ke Alfamart telah diterima.',
      );

      expect(merchantAccepted, isNotNull);
      expect(merchantAccepted!.type, TransactionType.expense);
      expect(merchantAccepted.amount, 35000.0);
      expect(merchantAccepted.title, 'Alfamart');
    });

    test('rejects OTP codes, failed transactions, and promo advertisements', () {
      expect(
        NotificationParserEngine.parseNotification(
          appOrSender: 'id.dana',
          title: 'Kode OTP DANA',
          body: 'Kode OTP 123456 untuk pembayaran QRIS Rp 50.000 di Alfamart.',
        ),
        isNull,
      );
      expect(
        NotificationParserEngine.parseNotification(
          appOrSender: 'id.co.seabank.android',
          title: 'Pembayaran Gagal',
          body: 'Pembayaran QRIS Rp 50.000 di Alfamart gagal diproses.',
        ),
        isNull,
      );
      expect(
        NotificationParserEngine.parseNotification(
          appOrSender: 'id.dana',
          title: 'Promo QRIS Akhir Pekan',
          body: 'Promo Cashback s/d Rp 20.000 bayar QRIS di Indomaret!',
        ),
        isNull,
      );
    });
  });
}
