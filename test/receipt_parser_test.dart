import 'package:flutter_test/flutter_test.dart';
import 'package:finances/services/receipt_parser.dart';

void main() {
  group('ReceiptParserEngine - Receipt OCR', () {
    test('parse Indomaret, Alfamart, SPBU presets accurately', () {
      final indomaret = ReceiptParserEngine.parseReceiptText(
        'INDOMARET POINT\nJL SUDIRMAN NO 45\nROTI TAWAR 18.000\nSUSU ULTRA 1L 21.500\nTOTAL HARGA: 39.500\nCASH: 50.000\nKEMBALI: 10.500',
      );
      expect(indomaret, isNotNull);
      expect(indomaret!.merchant, 'Indomaret');
      expect(indomaret.amount, 39500);
      expect(indomaret.paidAmount, 50000);
      expect(indomaret.changeAmount, 10500);
      expect(indomaret.category, 'Belanja');

      final alfamart = ReceiptParserEngine.parseReceiptText(
        'ALFAMART TEBET\nMINYAK GORENG 2L 34.000\nINDOMIE GORENG 5x 15.500\nTOTAL: 49.500\nTUNAI: 50.000',
      );
      expect(alfamart, isNotNull);
      expect(alfamart!.merchant, 'Alfamart');
      expect(alfamart.amount, 49500);

      final spbu = ReceiptParserEngine.parseReceiptText(
        'SPBU PERTAMINA 31.12345\nPERTAMAX 92\nLITER: 15.20\nHARGA/L: 13.700\nTOTAL BAYAR: 200.000\nQRIS BCA BERHASIL',
      );
      expect(spbu, isNotNull);
      expect(spbu!.merchant, 'SPBU Pertamina');
      expect(spbu.amount, 200000);
      expect(spbu.category, 'Transportasi');
      expect(spbu.source, 'QRIS');
    });

    test('handles comma separators, decimal cents, and unknown coffee shop headers', () {
      final coffeeShop = ReceiptParserEngine.parseReceiptText(
        'KOPI NUSANTARA ROASTERY\nJL KEMANG RAYA NO 12\n24/11/2026 14:35\nIced Latte          32,000\nButter Croissant    26,500\nGrand Total         Rp 58,500.00\nQRIS GoPay',
      );
      expect(coffeeShop, isNotNull);
      expect(coffeeShop!.merchant, 'Kopi Nusantara Roastery');
      expect(coffeeShop.amount, 58500);
      expect(coffeeShop.category, 'Makanan');
      expect(coffeeShop.source, 'QRIS');

      final idDecimal = ReceiptParserEngine.parseReceiptText(
        'WARUNG SATE PAK BUDI\nSUBTOTAL 40.000,00\nTOTAL BAYAR Rp 45.000,00\nTUNAI 50.000,00',
      );
      expect(idDecimal, isNotNull);
      expect(idDecimal!.amount, 45000);
      expect(idDecimal.merchant, 'Warung Sate Pak Budi');
    });

    test('reconstructs split left/right columns by visual coordinates', () {
      final aligned = ReceiptParserEngine.reconstructTextRows([
        const ReceiptOcrLine(text: 'ALFAMART TEBET', top: 20, bottom: 45, left: 60),
        const ReceiptOcrLine(text: 'TOTAL BELANJA', top: 210, bottom: 235, left: 25),
        const ReceiptOcrLine(text: 'TUNAI', top: 245, bottom: 270, left: 25),
        const ReceiptOcrLine(text: 'KEMBALI', top: 280, bottom: 305, left: 25),
        const ReceiptOcrLine(text: 'Rp 76.500', top: 212, bottom: 234, left: 320),
        const ReceiptOcrLine(text: 'Rp 100.000', top: 247, bottom: 269, left: 320),
        const ReceiptOcrLine(text: 'Rp 23.500', top: 282, bottom: 304, left: 320),
      ]);

      final parsed = ReceiptParserEngine.parseReceiptText(aligned);
      expect(parsed, isNotNull);
      expect(parsed!.amount, 76500);
    });

    test('returns amount 0 (never hardcoded 25000) when no amount exists', () {
      final missing = ReceiptParserEngine.parseReceiptText(
        'TOKO SEDERHANA\nTERIMA KASIH ATAS KUNJUNGAN ANDA',
      );
      expect(missing, isNotNull);
      expect(missing!.amount, 0);
      expect(missing.needsManualAmount, true);
    });

    test('ignores Total Hemat and Total Item noise lines', () {
      final parsed = ReceiptParserEngine.parseReceiptText(
        'INDOMARET\nTOTAL ITEM: 3\nTOTAL HEMAT: 12.000\nTOTAL BELANJA: 63.000',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 63000);
    });

    test('filters address and TP phone noise from detectedItems', () {
      final parsed = ReceiptParserEngine.parseReceiptText(
        'PRIMAMAX LAMONGAN\nTANDA BUKTI PEMBAYARAN\nL SUNAN DRAJAT KABUPATEN NO. 155 LAMONGAN\nTP: 085136817493\nSUSU UHT 1L 21.400\nROTI MANIS 42.000\nTOTAL: 63.400',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 63400);
      expect(parsed.detectedItems.any((e) => e.contains('085136817493')), false);
      expect(parsed.detectedItems.any((e) => e.contains('SUNAN DRAJAT')), false);
      expect(parsed.detectedItems.any((e) => e.contains('TANDA BUKTI')), false);
      expect(parsed.detectedItems.contains('SUSU UHT 1L 21.400'), true);
    });

    test('normalizes thermal OCR typos like Alfanart, 1ndomaret, and strips header phone numbers', () {
      final alfanart = ReceiptParserEngine.parseReceiptText(
        'ALFANART MANTUP RAYA LA / 081386118435\nMINYAK GORENG 26.900\nT0TAL 26.900\nTUN4I 50.000\nKEMBAL1 23.100',
      );
      expect(alfanart, isNotNull);
      expect(alfanart!.merchant, 'Alfamart');
      expect(alfanart.category, 'Belanja');
      expect(alfanart.amount, 26900);
      expect(alfanart.paidAmount, 50000);
      expect(alfanart.changeAmount, 23100);
      expect(alfanart.detectedItems.any((e) => e.contains('081386118435')), false);
      expect(alfanart.detectedItems.any((e) => e.contains('ALFANART')), false);

      final indomaret = ReceiptParserEngine.parseReceiptText(
        '1NDOMARET POINT\nT0TAL HARGA 39.500\nQR15 BCA 39.500',
      );
      expect(indomaret, isNotNull);
      expect(indomaret!.merchant, 'Indomaret');
      expect(indomaret.amount, 39500);
      expect(indomaret.source, 'QRIS');

      final localShop = ReceiptParserEngine.parseReceiptText(
        'WARUNG MBA SRI / 081234567890\nNASI PECEL 15.000\nTOTAL BAYAR 15.000',
      );
      expect(localShop, isNotNull);
      expect(localShop!.merchant, 'Warung Mba Sri');
      expect(localShop.amount, 15000);
    });
  });

  group('ReceiptParserEngine - QR / QRIS', () {
    test('parses dynamic EMVCo QRIS payload with merchant, amount, category, and acquirer', () {
      const dynamicQris =
          '00020101021226320015ID.CO.GOPAY.WWW01099360081115204581453033605405380005802ID5919KOPI KENANGAN TEBET6015JAKARTA SELATAN6304ABCD';

      expect(ReceiptParserEngine.isPaymentQrPayload(dynamicQris), true);
      final parsed = ReceiptParserEngine.parseQrPayload(dynamicQris);
      expect(parsed, isNotNull);
      expect(parsed!.merchant, 'Kopi Kenangan Tebet');
      expect(parsed.amount, 38000);
      expect(parsed.category, 'Makanan');
      expect(parsed.source, 'QRIS GoPay');
      expect(parsed.isQrScan, true);
      expect(parsed.needsManualAmount, false);
    });

    test('parses static QRIS without faking 25000, and merges OCR amount if visible', () {
      const staticQris =
          '00020101021126300014ID.CO.DANA.WWW0108936009155204581253033605802ID5919WARUNG BAKSO BERKAH6007BANDUNG6304EF01';

      final pureStatic = ReceiptParserEngine.parseQrPayload(staticQris);
      expect(pureStatic, isNotNull);
      expect(pureStatic!.merchant, 'Warung Bakso Berkah');
      expect(pureStatic.amount, 0);
      expect(pureStatic.needsManualAmount, true);
      expect(pureStatic.source, 'QRIS DANA');

      final hybrid = ReceiptParserEngine.parseQrPayload(
        staticQris,
        fallbackOcrText: 'SCAN QRIS\nTotal Bayar Rp 32.500',
      );
      expect(hybrid, isNotNull);
      expect(hybrid!.merchant, 'Warung Bakso Berkah');
      expect(hybrid.amount, 32500);
      expect(hybrid.needsManualAmount, false);
    });

    test('does not classify paper receipt promo URL as payment QR', () {
      const promoUrl = 'https://alfamart.co.id/struk-undian?id=99182';
      expect(ReceiptParserEngine.isPaymentQrPayload(promoUrl), false);
      expect(ReceiptParserEngine.parseQrPayload(promoUrl), isNull);
    });

    test('parses POS JSON QR and payment query URL QR', () {
      final jsonQr = ReceiptParserEngine.parseQrPayload(
        '{"merchant":"Kedai Kopi Pagi","total":42000}',
      );
      expect(jsonQr, isNotNull);
      expect(jsonQr!.merchant, 'Kedai Kopi Pagi');
      expect(jsonQr.amount, 42000);
      expect(jsonQr.category, 'Makanan');

      final urlQr = ReceiptParserEngine.parseQrPayload(
        'https://pay.kasir.id/checkout?merchant=Toko+Kopi+Tuku&amount=28000',
      );
      expect(urlQr, isNotNull);
      expect(urlQr!.merchant, 'Toko Kopi Tuku');
      expect(urlQr.amount, 28000);
    });
  });
}
