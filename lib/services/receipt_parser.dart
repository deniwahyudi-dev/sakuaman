import 'dart:convert';
import 'dart:math' as math;
import '../models/transaction.dart';

class ReceiptOcrLine {
  final String text;
  final double top;
  final double bottom;
  final double left;

  const ReceiptOcrLine({
    required this.text,
    required this.top,
    required this.bottom,
    required this.left,
  });

  double get centerY => (top + bottom) / 2.0;
  double get height => math.max(1.0, bottom - top);
}

class ParsedReceiptResult {
  final String merchant;
  final double amount;
  final String category;
  final String source;
  final DateTime date;
  final List<String> detectedItems;
  final String rawText;
  final double confidence;
  final bool isQrScan;
  final double? paidAmount;
  final double? changeAmount;

  ParsedReceiptResult({
    required this.merchant,
    required this.amount,
    required this.category,
    required this.source,
    required this.date,
    required this.detectedItems,
    required this.rawText,
    this.confidence = 0.95,
    this.isQrScan = false,
    this.paidAmount,
    this.changeAmount,
  });

  bool get needsManualAmount => amount <= 0;

  ParsedReceiptResult copyWith({
    String? merchant,
    double? amount,
    String? category,
    String? source,
    DateTime? date,
    List<String>? detectedItems,
    String? rawText,
    double? confidence,
    bool? isQrScan,
    double? paidAmount,
    double? changeAmount,
  }) {
    return ParsedReceiptResult(
      merchant: merchant ?? this.merchant,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      source: source ?? this.source,
      date: date ?? this.date,
      detectedItems: detectedItems ?? this.detectedItems,
      rawText: rawText ?? this.rawText,
      confidence: confidence ?? this.confidence,
      isQrScan: isQrScan ?? this.isQrScan,
      paidAmount: paidAmount ?? this.paidAmount,
      changeAmount: changeAmount ?? this.changeAmount,
    );
  }

  TransactionModel toTransaction() {
    return TransactionModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: merchant,
      amount: amount,
      type: TransactionType.expense,
      category: category,
      date: date,
      source: source,
      note: isQrScan
          ? "Auto-scan QR / QRIS: $merchant"
          : "Auto-scan foto nota: $merchant",
    );
  }
}

class ReceiptParserEngine {
  static final RegExp _datePattern = RegExp(
    r'\b(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{2,4})\b',
  );
  static final RegExp _isoDatePattern = RegExp(
    r'\b(\d{4})[\/\-](\d{1,2})[\/\-](\d{1,2})\b',
  );
  static final RegExp _timePattern = RegExp(r'\b\d{1,2}[:.]\d{2}(?:[:.]\d{2})?\b');

  /// Menyusun ulang blok teks ML Kit berdasarkan koordinat Y & X visual agar
  /// label kiri ("TOTAL") dan nominal kanan ("49.500") kembali berada di baris yang sama.
  static String reconstructTextRows(List<ReceiptOcrLine> lines) {
    if (lines.isEmpty) return '';

    final sorted = List<ReceiptOcrLine>.from(lines)
      ..sort((a, b) => a.centerY.compareTo(b.centerY));

    final List<List<ReceiptOcrLine>> rows = [];
    for (final line in sorted) {
      if (line.text.trim().isEmpty) continue;
      if (rows.isEmpty) {
        rows.add([line]);
        continue;
      }

      final currentRow = rows.last;
      final avgCenterY =
          currentRow.fold<double>(0, (s, l) => s + l.centerY) / currentRow.length;
      final avgHeight =
          currentRow.fold<double>(0, (s, l) => s + l.height) / currentRow.length;
      final tolerance = math.max(avgHeight * 0.65, 14.0);

      if ((line.centerY - avgCenterY).abs() <= tolerance) {
        currentRow.add(line);
      } else {
        rows.add([line]);
      }
    }

    final buffer = StringBuffer();
    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      buffer.writeln(row.map((l) => l.text.trim()).join('   '));
    }
    return buffer.toString().trim();
  }

  /// Cek cepat apakah payload QR adalah QR pembayaran (QRIS / nominal / data transaksi)
  /// agar QR promo/survey di bagian bawah struk kertas tidak membajak scan nota.
  static bool isPaymentQrPayload(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) return false;
    if (_looksLikeEmvQr(trimmed)) return true;

    final lower = trimmed.toLowerCase();
    if (trimmed.startsWith('{') &&
        (lower.contains('amount') ||
            lower.contains('total') ||
            lower.contains('nominal') ||
            lower.contains('merchant'))) {
      return true;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        uri.hasScheme &&
        uri.queryParameters.keys.any((k) => const {
              'amount',
              'nominal',
              'total',
              'amt',
              'harga',
              'bayar',
              'value',
            }.contains(k.toLowerCase()))) {
      return true;
    }

    return false;
  }

  /// Parsing QR / Barcode: mendukung standar EMVCo QRIS (statis & dinamis),
  /// QR JSON / URL pembayaran, maupun QR struk teks.
  static ParsedReceiptResult? parseQrPayload(
    String rawPayload, {
    String? fallbackOcrText,
    bool allowGenericQr = false,
  }) {
    final payload = rawPayload.trim();
    if (payload.isEmpty) return null;

    // 1. EMVCo QRIS Indonesia (000201...)
    if (_looksLikeEmvQr(payload)) {
      final tags = _parseTlv(payload);
      if (tags.isNotEmpty) {
        final rawMerchant = (tags['59'] ?? '').trim();
        final rawCity = (tags['60'] ?? '').trim();
        final rawMcc = (tags['52'] ?? '').trim();
        final rawAmount = (tags['54'] ?? '').trim();
        final initiation = tags['01'];

        double amount = 0.0;
        if (rawAmount.isNotEmpty) {
          amount = double.tryParse(rawAmount.replaceAll(',', '.')) ?? 0.0;
        }

        // Jika QRIS statis (tag 54 kosong), coba baca nominal layar/banner dari OCR bila ada
        ParsedReceiptResult? ocrFallback;
        if (fallbackOcrText != null && fallbackOcrText.trim().isNotEmpty) {
          ocrFallback = parseReceiptText(fallbackOcrText);
          if (amount <= 0 && ocrFallback != null && ocrFallback.amount > 0) {
            amount = ocrFallback.amount;
          }
        }

        final merchant = rawMerchant.isNotEmpty
            ? _cleanMerchantName(rawMerchant)
            : (ocrFallback?.merchant ?? 'Merchant QRIS');

        final acquirerSource = _detectQrAcquirerSource(tags);
        final category = _mapMccAndNameToCategory(rawMcc, merchant);

        final items = <String>[
          initiation == '12' ? 'QRIS Dinamis (Nominal Otomatis)' : 'QRIS Statis',
        ];
        if (rawCity.isNotEmpty) {
          items.add('Lokasi: ${_cleanMerchantName(rawCity)}');
        }
        final addData = tags['62'];
        if (addData != null && addData.isNotEmpty) {
          final sub62 = _parseTlv(addData);
          final ref = sub62['01'] ?? sub62['05'] ?? sub62['08'];
          if (ref != null && ref.trim().isNotEmpty) {
            items.add('Ref: ${ref.trim()}');
          }
        }

        return ParsedReceiptResult(
          merchant: merchant,
          amount: amount,
          category: category,
          source: acquirerSource,
          date: DateTime.now(),
          detectedItems: items,
          rawText: payload,
          confidence: amount > 0 ? 0.99 : 0.90,
          isQrScan: true,
        );
      }
    }

    // 2. JSON payload dari POS / E-Receipt QR
    if (payload.startsWith('{') && payload.endsWith('}')) {
      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          final map = decoded.map((k, v) => MapEntry(k.toString().toLowerCase(), v));
          final merchantRaw = (map['merchant'] ??
                  map['store'] ??
                  map['toko'] ??
                  map['nama'] ??
                  map['title'] ??
                  '')
              .toString()
              .trim();
          final amountRaw =
              (map['total'] ?? map['amount'] ?? map['nominal'] ?? map['harga'] ?? '')
                  .toString();
          final amount = _parseAmountToken(amountRaw) ?? 0.0;
          final merchant = merchantRaw.isNotEmpty
              ? _cleanMerchantName(merchantRaw)
              : 'Transaksi QR';
          if (merchantRaw.isNotEmpty || amount > 0) {
            return ParsedReceiptResult(
              merchant: merchant,
              amount: amount,
              category: _predictCategory(merchant, payload.toLowerCase()),
              source: 'QRIS',
              date: DateTime.now(),
              detectedItems: const ['QR Digital E-Receipt'],
              rawText: payload,
              confidence: amount > 0 ? 0.96 : 0.85,
              isQrScan: true,
            );
          }
        }
      } catch (_) {}
    }

    // 3. URL dengan query parameter nominal/amount/merchant
    final uri = Uri.tryParse(payload);
    if (uri != null && uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https')) {
      final qp = uri.queryParameters.map((k, v) => MapEntry(k.toLowerCase(), v));
      final amountStr =
          qp['amount'] ?? qp['nominal'] ?? qp['total'] ?? qp['amt'] ?? qp['harga'] ?? qp['bayar'];
      final merchantStr = qp['merchant'] ?? qp['store'] ?? qp['toko'] ?? qp['name'] ?? '';
      final parsedAmt = amountStr != null ? (_parseAmountToken(amountStr) ?? 0.0) : 0.0;

      if (parsedAmt > 0 || allowGenericQr) {
        final hostLabel = uri.host.replaceFirst('www.', '').split('.').first;
        final fallbackMerchant =
            hostLabel.isNotEmpty ? _cleanMerchantName(hostLabel) : 'Pembayaran QR';
        final merchant =
            merchantStr.trim().isNotEmpty ? _cleanMerchantName(merchantStr) : fallbackMerchant;
        return ParsedReceiptResult(
          merchant: merchant,
          amount: parsedAmt,
          category: _predictCategory(merchant, payload.toLowerCase()),
          source: 'QRIS',
          date: DateTime.now(),
          detectedItems: [uri.host.isNotEmpty ? uri.host : 'Link QR'],
          rawText: payload,
          confidence: parsedAmt > 0 ? 0.90 : 0.70,
          isQrScan: true,
        );
      }
      return null;
    }

    // 4. Multi-line teks nota terenkode di dalam QR
    if (payload.contains('\n')) {
      final parsedText = parseReceiptText(payload);
      if (parsedText != null && (parsedText.amount > 0 || allowGenericQr)) {
        return parsedText.copyWith(isQrScan: true, source: 'QRIS');
      }
    }

    // 5. QR teks bebas pada mode khusus QR
    if (allowGenericQr) {
      final amount = _extractFlexibleAmount(payload);
      final lines = payload
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final merchantGuess = _extractHeaderMerchant(lines) ?? 'Transaksi QR';
      return ParsedReceiptResult(
        merchant: merchantGuess,
        amount: amount,
        category: _predictCategory(merchantGuess, payload.toLowerCase()),
        source: 'QRIS',
        date: DateTime.now(),
        detectedItems: lines.take(2).toList(),
        rawText: payload,
        confidence: amount > 0 ? 0.85 : 0.70,
        isQrScan: true,
      );
    }

    return null;
  }

  /// Ekstraksi fleksibel teks nota fisik / digital (Alfamart, Indomaret, Coffee shop, Resto, SPBU, toko bebas)
  static ParsedReceiptResult? parseReceiptText(String rawText) {
    if (rawText.trim().isEmpty) return null;

    final lower = rawText.toLowerCase();
    final lines = rawText
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // 1. Deteksi Merchant, Kategori & Sumber Bayar (Known Brands -> Smart Header Fallback)
    final meta = _detectMerchantAndMeta(lines, lower);

    // 2. Deteksi Total Nominal Belanja, Dibayar (Tunai/QRIS), & Kembalian secara fleksibel
    final amountInfo = _extractAmountDetails(rawText);
    final detectedAmount = amountInfo.total;

    // 3. Deteksi Tanggal
    final detectedDate = _extractDate(rawText);

    // 4. Deteksi Daftar Barang / Ringkasan Baris (bersih dari alamat, no HP, & header toko)
    final merchantLower = meta.merchant.toLowerCase();
    final items = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final l = line.toLowerCase();
      if (line.length <= 3) continue;
      if (_isNoiseMetaLine(l) || _isAddressOrHeaderNoise(l)) continue;
      if (i == 0 && _extractMoneyTokensFromLine(line, allowPlainIntegers: false).isEmpty) {
        continue;
      }
      if (merchantLower.length >= 4 && l.contains(merchantLower)) continue;
      if (l.contains('total') ||
          l.contains('tunai') ||
          l.contains('cash') ||
          l.contains('kembali') ||
          l.contains('change') ||
          l.contains('terima kasih') ||
          l.contains('thank you') ||
          l.contains('tgl')) {
        continue;
      }
      if (items.length < 5) {
        items.add(line);
      }
    }

    return ParsedReceiptResult(
      merchant: meta.merchant,
      amount: detectedAmount,
      category: meta.category,
      source: meta.source,
      date: detectedDate,
      detectedItems: items,
      rawText: rawText,
      confidence: detectedAmount > 0 ? 0.94 : 0.65,
      isQrScan: false,
      paidAmount: amountInfo.paid,
      changeAmount: amountInfo.change,
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // QRIS / TLV Helpers
  // ───────────────────────────────────────────────────────────────────────────

  static bool _looksLikeEmvQr(String payload) {
    if (payload.startsWith('000201')) return true;
    return payload.contains('5802ID') && payload.contains('59');
  }

  static Map<String, String> _parseTlv(String input) {
    final result = <String, String>{};
    int index = 0;
    while (index + 4 <= input.length) {
      final tag = input.substring(index, index + 2);
      final lenStr = input.substring(index + 2, index + 4);
      final len = int.tryParse(lenStr);
      if (len == null || len < 0 || index + 4 + len > input.length) {
        break;
      }
      final val = input.substring(index + 4, index + 4 + len);
      result[tag] = val;
      index += 4 + len;
    }
    return result;
  }

  static String _detectQrAcquirerSource(Map<String, String> tags) {
    final combined = StringBuffer();
    for (int id = 26; id <= 51; id++) {
      final key = id.toString().padLeft(2, '0');
      final val = tags[key];
      if (val != null) {
        final sub = _parseTlv(val);
        combined.write(' ${sub['00'] ?? val}');
      }
    }
    final text = combined.toString().toLowerCase();
    if (text.contains('gopay') || text.contains('gojek')) return 'QRIS GoPay';
    if (text.contains('ovo')) return 'QRIS OVO';
    if (text.contains('dana')) return 'QRIS DANA';
    if (text.contains('shopee')) return 'QRIS ShopeePay';
    if (text.contains('bca')) return 'QRIS BCA';
    if (text.contains('mandiri')) return 'QRIS Mandiri';
    if (text.contains('bri')) return 'QRIS BRI';
    if (text.contains('bni')) return 'QRIS BNI';
    return 'QRIS';
  }

  static String _mapMccAndNameToCategory(String mcc, String merchantName) {
    final fromName = _predictCategory(merchantName, merchantName.toLowerCase());
    if (fromName != 'Belanja' && fromName != 'Lainnya') {
      return fromName;
    }

    switch (mcc) {
      case '5811':
      case '5812':
      case '5813':
      case '5814':
      case '5441':
      case '5462':
      case '5499':
        return 'Makanan';
      case '5541':
      case '5542':
      case '4111':
      case '4121':
      case '4784':
      case '7523':
        return 'Transportasi';
      case '4814':
      case '4899':
      case '4900':
        return 'Tagihan';
      case '7832':
      case '7922':
      case '7999':
        return 'Hiburan';
      case '5912':
      case '8011':
      case '8062':
      case '8099':
        return 'Kesehatan';
      case '5411':
      case '5311':
      case '5331':
      case '5651':
      case '5691':
      case '5999':
        return fromName == 'Lainnya' ? 'Belanja' : fromName;
      default:
        return fromName;
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Merchant, Source & Category Detection
  // ───────────────────────────────────────────────────────────────────────────

  static ({String merchant, String category, String source}) _detectMerchantAndMeta(
    List<String> lines,
    String lower,
  ) {
    String merchant = '';
    String category = '';
    final String normalizedLower = _normalizeOcrKeywordText(lower);
    final List<String> headerWords = lines
        .take(7)
        .expand((l) => l.toLowerCase().split(RegExp(r'[^a-z0-9@]+')))
        .where((w) => w.length >= 4)
        .toList();
    String source = _detectPaymentSource(normalizedLower);

    bool hasBrand(
      List<String> needles, {
      List<String> fuzzyTargets = const [],
    }) {
      for (final n in needles) {
        if (lower.contains(n) || normalizedLower.contains(n)) return true;
      }
      if (fuzzyTargets.isEmpty) return false;
      for (final rawWord in headerWords) {
        final normWord = _normalizeOcrKeywordText(rawWord);
        for (final target in fuzzyTargets) {
          if (normWord.length < target.length - 2 ||
              normWord.length > target.length + 2) {
            continue;
          }
          if (normWord[0] != target[0] && rawWord[0] != target[0]) continue;
          final maxDist = target.length >= 8 ? 2 : 1;
          if (_levenshteinDistance(normWord, target) <= maxDist) {
            return true;
          }
        }
      }
      return false;
    }

    if (hasBrand(['alfamidi'], fuzzyTargets: ['alfamidi'])) {
      merchant = 'Alfamidi';
      category = 'Belanja';
    } else if (hasBrand(
      ['alfamart', 'sumber alfaria', 'alfagift'],
      fuzzyTargets: ['alfamart'],
    )) {
      merchant = 'Alfamart';
      category = 'Belanja';
    } else if (hasBrand(
      ['indomaret', 'indomarco'],
      fuzzyTargets: ['indomaret'],
    )) {
      merchant = 'Indomaret';
      category = 'Belanja';
    } else if (hasBrand(['point coffee'])) {
      merchant = 'Point Coffee';
      category = 'Makanan';
    } else if (hasBrand(['lawson'], fuzzyTargets: ['lawson'])) {
      merchant = 'Lawson';
      category = 'Belanja';
    } else if (hasBrand(['familymart'], fuzzyTargets: ['familymart'])) {
      merchant = 'FamilyMart';
      category = 'Belanja';
    } else if (hasBrand(['circle k'])) {
      merchant = 'Circle K';
      category = 'Belanja';
    } else if (hasBrand(['superindo'], fuzzyTargets: ['superindo'])) {
      merchant = 'Superindo';
      category = 'Belanja';
    } else if (hasBrand(['hypermart'], fuzzyTargets: ['hypermart'])) {
      merchant = 'Hypermart';
      category = 'Belanja';
    } else if (hasBrand(['transmart'], fuzzyTargets: ['transmart'])) {
      merchant = 'Transmart';
      category = 'Belanja';
    } else if (hasBrand(['kopi kenangan'])) {
      merchant = 'Kopi Kenangan';
      category = 'Makanan';
    } else if (lower.contains('fore coffee') || RegExp(r'\bfore\b').hasMatch(lower)) {
      merchant = 'Fore Coffee';
      category = 'Makanan';
    } else if (hasBrand(['tomoro'])) {
      merchant = 'Tomoro Coffee';
      category = 'Makanan';
    } else if (lower.contains('kopi tuku') || RegExp(r'\btuku\b').hasMatch(lower)) {
      merchant = 'Toko Kopi Tuku';
      category = 'Makanan';
    } else if (hasBrand(['starbucks'], fuzzyTargets: ['starbucks'])) {
      merchant = 'Starbucks';
      category = 'Makanan';
    } else if (hasBrand(['janji jiwa'])) {
      merchant = 'Janji Jiwa';
      category = 'Makanan';
    } else if (hasBrand(['mixue'])) {
      merchant = 'Mixue';
      category = 'Makanan';
    } else if (hasBrand(['chatime'], fuzzyTargets: ['chatime'])) {
      merchant = 'Chatime';
      category = 'Makanan';
    } else if (lower.contains('kfc')) {
      merchant = 'KFC';
      category = 'Makanan';
    } else if (lower.contains('mcdonald') || RegExp(r'\bmcd\b').hasMatch(lower)) {
      merchant = "McDonald's";
      category = 'Makanan';
    } else if (hasBrand(['hokben'])) {
      merchant = 'HokBen';
      category = 'Makanan';
    } else if (hasBrand(['solaria'], fuzzyTargets: ['solaria'])) {
      merchant = 'Solaria';
      category = 'Makanan';
    } else if (hasBrand(['gacoan'])) {
      merchant = 'Mie Gacoan';
      category = 'Makanan';
    } else if (hasBrand(['richeese'])) {
      merchant = 'Richeese Factory';
      category = 'Makanan';
    } else if (hasBrand(
      ['pertamina', 'spbu', 'pertalite', 'pertamax'],
      fuzzyTargets: ['pertamina'],
    )) {
      merchant = 'SPBU Pertamina';
      category = 'Transportasi';
    } else if (lower.contains('shell')) {
      merchant = 'SPBU Shell';
      category = 'Transportasi';
    } else if (hasBrand(['shopee'])) {
      merchant = 'Shopee';
      category = 'Belanja';
      if (source == 'Manual') source = 'ShopeePay';
    } else if (hasBrand(['tokopedia', 'tokped'], fuzzyTargets: ['tokopedia'])) {
      merchant = 'Tokopedia';
      category = 'Belanja';
      if (source == 'Manual') source = 'GoPay';
    } else if (hasBrand(['kimia farma'])) {
      merchant = 'Apotek Kimia Farma';
      category = 'Kesehatan';
    } else if (lower.contains('k-24') || lower.contains('k24')) {
      merchant = 'Apotek K-24';
      category = 'Kesehatan';
    } else if (lower.contains('pln') ||
        lower.contains('token listrik') ||
        lower.contains('pdam') ||
        lower.contains('indihome')) {
      merchant = 'Tagihan Utilitas';
      category = 'Tagihan';
    }

    if (merchant.isEmpty) {
      merchant = _extractHeaderMerchant(lines) ?? 'Belanja Toko';
    }
    if (category.isEmpty) {
      category = _predictCategory(merchant, normalizedLower);
    }

    return (merchant: merchant, category: category, source: source);
  }

  /// Normalisasi huruf-angka mirip akibat hasil OCR thermal printer yang pudar
  /// (khusus untuk pencocokan kata kunci & nama merchant, bukan nominal angka).
  static String _normalizeOcrKeywordText(String input) {
    return input
        .toLowerCase()
        .replaceAll('0', 'o')
        .replaceAll('1', 'i')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('@', 'a')
        .replaceAll('rn', 'm');
  }

  static int _levenshteinDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    var prev = List<int>.generate(b.length + 1, (j) => j);
    var curr = List<int>.filled(b.length + 1, 0);
    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  static String _detectPaymentSource(String lower) {
    if (lower.contains('qris')) return 'QRIS';
    if (lower.contains('gopay')) return 'GoPay';
    if (lower.contains('shopeepay') || lower.contains('spay')) return 'ShopeePay';
    if (lower.contains('dana')) return 'DANA';
    if (lower.contains('ovo')) return 'OVO';
    if (lower.contains('bca') || lower.contains('flazz')) return 'BCA';
    if (lower.contains('mandiri') || lower.contains('livin') || lower.contains('e-money')) {
      return 'Mandiri';
    }
    if (lower.contains('bri') || lower.contains('brimo') || lower.contains('brizzi')) {
      return 'BRI';
    }
    if (lower.contains('bni') || lower.contains('tapcash')) return 'BNI';
    if (lower.contains('debit') || lower.contains('kartu') || lower.contains('edc')) {
      return 'Kartu / EDC';
    }
    return 'Manual';
  }

  static String? _extractHeaderMerchant(List<String> lines) {
    for (final raw in lines.take(7)) {
      final line = raw.trim();
      final lower = line.toLowerCase();
      if (line.length < 3 || line.length > 42) continue;
      if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(line)) continue;
      if (_isNoiseMetaLine(lower)) continue;
      if (RegExp(r'^[-=*_.\s]+$').hasMatch(line)) continue;
      if (lower.startsWith('jl') ||
          lower.startsWith('jalan') ||
          lower.startsWith('ruko') ||
          lower.startsWith('komp') ||
          lower.startsWith('mall') ||
          lower.startsWith('plaza') ||
          lower.startsWith('telp') ||
          lower.startsWith('tlp') ||
          lower.startsWith('wa ') ||
          lower.startsWith('npwp') ||
          lower.startsWith('kasir') ||
          lower.startsWith('no.') ||
          lower.startsWith('no ') ||
          lower.startsWith('tgl') ||
          lower.startsWith('tanggal') ||
          lower.startsWith('struk') ||
          lower.startsWith('nota') ||
          lower.startsWith('receipt') ||
          lower.startsWith('invoice') ||
          lower.startsWith('selamat') ||
          lower.startsWith('welcome')) {
        continue;
      }
      if (_datePattern.hasMatch(line) && line.length < 18) continue;

      // Bersihkan buntut nomor HP / kontak di baris judul toko (mis. "/ 081386118435")
      final strippedContact = line
          .replaceFirst(
            RegExp(r'\s*(?:[/|•\-]\s*)?(?:\+?62|0)8[0-9\-\s]{6,}.*$'),
            '',
          )
          .replaceFirst(
            RegExp(r'\s*\b(?:telp|tlp|hp|wa)\b.*$', caseSensitive: false),
            '',
          )
          .trim();
      if (strippedContact.length >= 3) {
        return _cleanMerchantName(strippedContact);
      }
      return _cleanMerchantName(line);
    }
    return null;
  }

  static bool _isNoiseMetaLine(String lower) {
    return lower.contains('npwp') ||
        lower.contains('telp') ||
        lower.contains('tlp') ||
        RegExp(r'\btp\s*:').hasMatch(lower) ||
        RegExp(r'\bhp\s*:').hasMatch(lower) ||
        RegExp(r'\bwa\s*:').hasMatch(lower) ||
        lower.contains('phone') ||
        lower.contains('fax') ||
        lower.contains('ig:') ||
        lower.contains('instagram') ||
        lower.contains('www.') ||
        lower.contains('http') ||
        lower.contains('wifi') ||
        lower.contains('password');
  }

  static bool _isAddressOrHeaderNoise(String lower) {
    return RegExp(r'^(?:jl\.?|jln\.?|jalan|l\s+[a-z]+)\b').hasMatch(lower) ||
        lower.contains('kabupaten') ||
        lower.contains('kabjpaten') ||
        lower.contains('tanda bukti') ||
        lower.contains('bukti pembayaran') ||
        RegExp(r'\bno\.\s*\d').hasMatch(lower) ||
        RegExp(r'\b(?:\+?62|0)8[0-9\-]{8,}\b').hasMatch(lower);
  }

  static String _predictCategory(String merchant, String fullLower) {
    final text = '${merchant.toLowerCase()} $fullLower';
    if (_containsAny(text, [
      'kopi',
      'coffee',
      'cafe',
      'kafe',
      'espresso',
      'latte',
      'matcha',
      'boba',
      'teh',
      'tea',
      'resto',
      'restoran',
      'warung',
      'makan',
      'bakso',
      'mie',
      'soto',
      'ayam',
      'bakery',
      'roti',
      'martabak',
      'food',
      'kitchen',
      'bistro',
      'gelato',
      'kenangan',
      'starbucks',
      'fore',
      'tomoro',
      'tuku',
      'janji jiwa',
      'mixue',
      'hokben',
      'solaria',
      'kfc',
      'mcd',
    ])) {
      return 'Makanan';
    }
    if (_containsAny(text, [
      'spbu',
      'pertamina',
      'shell',
      'bensin',
      'parkir',
      'tol',
      'gojek',
      'grab',
      'maxim',
      'bluebird',
      'kereta',
      'kai',
    ])) {
      return 'Transportasi';
    }
    if (_containsAny(text, [
      'apotek',
      'farma',
      'klinik',
      'dokter',
      'rumah sakit',
      'rs ',
      'obat',
      'guardian',
      'watsons',
    ])) {
      return 'Kesehatan';
    }
    if (_containsAny(text, [
      'pln',
      'listrik',
      'pdam',
      'indihome',
      'biznet',
      'pulsa',
      'token',
      'bpjs',
    ])) {
      return 'Tagihan';
    }
    if (_containsAny(text, [
      'xxi',
      'cgv',
      'cinema',
      'bioskop',
      'karaoke',
      'timezone',
      'billiard',
    ])) {
      return 'Hiburan';
    }
    return 'Belanja';
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Flexible Nominal Extraction
  // ───────────────────────────────────────────────────────────────────────────

  static double _extractFlexibleAmount(String rawText) =>
      _extractAmountDetails(rawText).total;

  static ({double total, double? paid, double? change}) _extractAmountDetails(
    String rawText,
  ) {
    final rawLines = rawText
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // Priority 1: Grand Total / Total Bayar / Total Belanja / Total Harga / Total
    double grandTotal = 0.0;
    double plainTotal = 0.0;
    double subtotal = 0.0;
    double digitalTender = 0.0;
    double cashPaid = 0.0;
    double changeAmount = 0.0;

    for (int i = 0; i < rawLines.length; i++) {
      final line = rawLines[i];
      final l = _normalizeOcrKeywordText(line);
      final tokens = _extractMoneyTokensFromLine(line, allowPlainIntegers: true);

      // Token fallback ke baris berikutnya bila label dan nominal terpecah 2 baris
      double? pickAmountOnLineOrNext({required bool allowPlain}) {
        if (tokens.isNotEmpty) return tokens.last;
        if (i + 1 < rawLines.length) {
          final nextLine = rawLines[i + 1];
          final nextLower = _normalizeOcrKeywordText(nextLine);
          if (!nextLower.contains('kembali') &&
              !nextLower.contains('change') &&
              !nextLower.contains('item') &&
              !nextLower.contains('qty')) {
            final nextTokens = _extractMoneyTokensFromLine(
              nextLine,
              allowPlainIntegers: allowPlain,
            );
            if (nextTokens.length == 1) return nextTokens.first;
          }
        }
        return null;
      }

      final isExcludedTotal = l.contains('total item') ||
          l.contains('total qty') ||
          l.contains('total barang') ||
          l.contains('total pcs') ||
          l.contains('total hemat') ||
          l.contains('total diskon') ||
          l.contains('total discount') ||
          l.contains('total pot') ||
          l.contains('total poin') ||
          l.contains('total point');

      if (!isExcludedTotal) {
        if (_containsAny(l, [
          'grand total',
          'total bayar',
          'total belanja',
          'total pembayaran',
          'total harga',
          'total tagihan',
          'total akhir',
          'jumlah bayar',
          'amount due',
          'net total',
        ])) {
          final amt = pickAmountOnLineOrNext(allowPlain: true);
          if (amt != null && amt > grandTotal) {
            grandTotal = amt;
          }
          continue;
        }

        if (_containsAny(l, ['sub total', 'subtotal'])) {
          final amt = pickAmountOnLineOrNext(allowPlain: true);
          if (amt != null && amt > subtotal) {
            subtotal = amt;
          }
          continue;
        }

        if (RegExp(r'\b(?:total|jumlah|tagihan)\b').hasMatch(l)) {
          final amt = pickAmountOnLineOrNext(allowPlain: true);
          if (amt != null && amt > plainTotal) {
            plainTotal = amt;
          }
          continue;
        }
      }

      if (_containsAny(l, ['kembali', 'kembalian', 'change'])) {
        if (tokens.isNotEmpty && tokens.last > changeAmount) {
          changeAmount = tokens.last;
        }
        continue;
      }

      if (_containsAny(l, ['tunai', 'cash'])) {
        if (tokens.isNotEmpty && tokens.last > cashPaid) {
          cashPaid = tokens.last;
        }
        continue;
      }

      if (_containsAny(l, [
        'qris',
        'gopay',
        'ovo',
        'dana',
        'shopeepay',
        'spay',
        'debit',
        'kredit',
        'credit',
        'edc',
        'transfer',
        'flazz',
        'e-money',
        'non tunai',
        'bayar',
      ])) {
        if (tokens.isNotEmpty && tokens.last > digitalTender) {
          digitalTender = tokens.last;
        }
      }
    }

    double resolvedTotal = 0.0;
    if (grandTotal > 0) {
      resolvedTotal = grandTotal;
    } else if (plainTotal > 0) {
      resolvedTotal = plainTotal;
    } else if (subtotal > 0) {
      resolvedTotal = subtotal;
    } else if (digitalTender > 0) {
      resolvedTotal = digitalTender;
    } else if (cashPaid > 0) {
      if (changeAmount > 0 && cashPaid > changeAmount) {
        resolvedTotal = cashPaid - changeAmount;
      } else {
        resolvedTotal = cashPaid;
      }
    }

    if (resolvedTotal <= 0) {
      // Priority 4: Nominal dengan awalan Rp / IDR di baris non-noise
      final currencyMatches = <double>[];
      final currencyRegex = RegExp(
        r'(?:rp\.?|idr)\s*([0-9][0-9.,\s]{2,15})',
        caseSensitive: false,
      );
      for (final line in rawLines) {
        final l = line.toLowerCase();
        if (_containsAny(l, ['kembali', 'kembalian', 'change', 'hemat', 'diskon', 'discount'])) {
          continue;
        }
        final sanitized = _stripDatesAndTimes(line);
        for (final m in currencyRegex.allMatches(sanitized)) {
          final parsed = _parseAmountToken(m.group(1) ?? '');
          if (parsed != null && parsed >= 500 && parsed <= 100000000) {
            currencyMatches.add(parsed);
          }
        }
      }
      if (currencyMatches.isNotEmpty) {
        resolvedTotal = currencyMatches.reduce(math.max);
      }
    }

    if (resolvedTotal <= 0) {
      // Priority 5: Angka berformat ribuan (titik/koma) di baris transaksi non-noise
      final formattedMatches = <double>[];
      final formattedRegex = RegExp(
        r'\b([1-9][0-9]{0,2}(?:[.,]\s?[0-9]{3})+(?:[.,][0-9]{1,2})?)\b',
      );
      for (final line in rawLines) {
        final l = line.toLowerCase();
        if (_isNoiseMetaLine(l) ||
            _containsAny(l, [
              'kembali',
              'kembalian',
              'change',
              'hemat',
              'diskon',
              'discount',
              'harga/l',
              'npwp',
              'trace',
              'appr',
              'ref',
              'batch',
            ])) {
          continue;
        }
        final sanitized = _stripDatesAndTimes(line);
        for (final m in formattedRegex.allMatches(sanitized)) {
          final parsed = _parseAmountToken(m.group(1) ?? '');
          if (parsed != null && parsed >= 1000 && parsed <= 100000000) {
            formattedMatches.add(parsed);
          }
        }
      }
      if (formattedMatches.isNotEmpty) {
        resolvedTotal = formattedMatches.reduce(math.max);
      }
    }

    final double? paid = cashPaid > 0 ? cashPaid : (digitalTender > 0 ? digitalTender : null);
    final double? change = changeAmount > 0
        ? changeAmount
        : (paid != null && resolvedTotal > 0 && paid > resolvedTotal
            ? paid - resolvedTotal
            : null);

    // Tidak ada nominal yang bisa dipastikan — JANGAN pukul rata 25.000!
    return (total: resolvedTotal, paid: paid, change: change);
  }

  static String _stripDatesAndTimes(String line) {
    return line
        .replaceAll(_datePattern, ' ')
        .replaceAll(_isoDatePattern, ' ')
        .replaceAll(_timePattern, ' ');
  }

  static List<double> _extractMoneyTokensFromLine(
    String line, {
    required bool allowPlainIntegers,
  }) {
    final sanitized = _stripDatesAndTimes(line);
    // Abaikan angka yang menempel dengan satuan seperti "2L", "5x", "15.20", "10%"
    final tokenRegex = RegExp(
      r'(?:rp\.?|idr)?\s*([0-9]+(?:[.,]\s?[0-9]{1,3})*)',
      caseSensitive: false,
    );

    final results = <double>[];
    for (final m in tokenRegex.allMatches(sanitized)) {
      final rawToken = (m.group(1) ?? '').trim();
      if (rawToken.isEmpty) continue;

      final afterIdx = m.end;
      if (afterIdx < sanitized.length) {
        final nextChar = sanitized[afterIdx].toLowerCase();
        if (nextChar == 'x' || nextChar == '%' || nextChar == 'l' || nextChar == 'g') {
          continue;
        }
      }

      final hasSeparator = rawToken.contains('.') || rawToken.contains(',');
      if (!hasSeparator && !allowPlainIntegers) continue;

      final parsed = _parseAmountToken(rawToken);
      if (parsed == null) continue;

      // Filter tahun atau angka terlalu kecil seperti Qty/nomor meja
      if (!hasSeparator && parsed >= 1900 && parsed <= 2100 && !line.toLowerCase().contains('rp')) {
        continue;
      }
      if (parsed >= 500 && parsed <= 100000000) {
        results.add(parsed);
      }
    }
    return results;
  }

  static double? _parseAmountToken(String input) {
    var s = input
        .toLowerCase()
        .replaceAll('rp', '')
        .replaceAll('idr', '')
        .replaceAll(',-', '')
        .replaceAll('.-', '')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();

    s = s.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (s.isEmpty) return null;

    // 1. Punya titik DAN koma: mis. "48.500,00" (ID) atau "48,500.00" (US POS)
    if (s.contains('.') && s.contains(',')) {
      final lastDot = s.lastIndexOf('.');
      final lastComma = s.lastIndexOf(',');
      if (lastComma > lastDot) {
        // Format Indonesia: 1.250.000,50
        final afterComma = s.substring(lastComma + 1);
        if (afterComma.length <= 2) {
          s = s.replaceAll('.', '').replaceAll(',', '.');
          return double.tryParse(s);
        }
        return double.tryParse(s.replaceAll('.', '').replaceAll(',', ''));
      } else {
        // Format POS US/International: 1,250,000.00
        final afterDot = s.substring(lastDot + 1);
        if (afterDot.length <= 2) {
          s = s.replaceAll(',', '');
          return double.tryParse(s);
        }
        return double.tryParse(s.replaceAll(',', '').replaceAll('.', ''));
      }
    }

    // 2. Hanya titik: bisa ribuan (48.500 / 1.250.000), desimal (48500.00), atau kode toko (31.12345)
    if (s.contains('.')) {
      final parts = s.split('.');
      final allThousands = parts.length >= 2 &&
          parts.first.isNotEmpty &&
          parts.first.length <= 3 &&
          parts.skip(1).every((p) => p.length == 3);
      if (allThousands) {
        return double.tryParse(parts.join());
      }
      if (parts.length == 2 && parts.last.length <= 2) {
        return double.tryParse(s);
      }
      return null; // Reject ID aneh seperti 31.12345 atau IP
    }

    // 3. Hanya koma: bisa ribuan (48,500 / 1,250,000) atau desimal (48500,00)
    if (s.contains(',')) {
      final parts = s.split(',');
      final allThousands = parts.length >= 2 &&
          parts.first.isNotEmpty &&
          parts.first.length <= 3 &&
          parts.skip(1).every((p) => p.length == 3);
      if (allThousands) {
        return double.tryParse(parts.join());
      }
      if (parts.length == 2 && parts.last.length <= 2) {
        return double.tryParse(s.replaceAll(',', '.'));
      }
      return null;
    }

    // 4. Angka polos tanpa pemisah (tolak nomor seri 10+ digit seperti barcode)
    if (s.length > 9) return null;
    return double.tryParse(s);
  }

  static DateTime _extractDate(String rawText) {
    final m = _datePattern.firstMatch(rawText);
    if (m != null) {
      try {
        final day = int.parse(m.group(1)!);
        final month = int.parse(m.group(2)!);
        var year = int.parse(m.group(3)!);
        if (year < 100) year += 2000;
        if (month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
          return DateTime(year, month, day);
        }
      } catch (_) {}
    }

    final iso = _isoDatePattern.firstMatch(rawText);
    if (iso != null) {
      try {
        final year = int.parse(iso.group(1)!);
        final month = int.parse(iso.group(2)!);
        final day = int.parse(iso.group(3)!);
        if (month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
          return DateTime(year, month, day);
        }
      } catch (_) {}
    }
    return DateTime.now();
  }

  static bool _containsAny(String source, List<String> keywords) {
    for (final k in keywords) {
      if (source.contains(k)) return true;
    }
    return false;
  }

  static String _cleanMerchantName(String input) {
    const keepUpper = {
      'QRIS',
      'SPBU',
      'KFC',
      'XXI',
      'CGV',
      'ATM',
      'PT',
      'CV',
      'UD',
      'TB',
      'BCA',
      'BRI',
      'BNI',
      'BSI',
      'K24',
    };
    final collapsed = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.isEmpty) return collapsed;
    return collapsed.split(' ').map((word) {
      final clean = word.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
      if (keepUpper.contains(clean)) return word.toUpperCase();
      if (word.length <= 1) return word.toUpperCase();
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }
}
