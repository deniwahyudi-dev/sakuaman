import 'dart:convert';
import 'dart:math' as math;
import '../models/transaction.dart';

class ReceiptOcrLine {
  final String text;
  final double top;
  final double bottom;
  final double left;
  final double right;

  const ReceiptOcrLine({
    required this.text,
    required this.top,
    required this.bottom,
    required this.left,
    this.right = 0.0,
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
      final avgHeight =
          row.fold<double>(0, (s, l) => s + l.height) / row.length;
      final rowBuf = StringBuffer();
      for (int i = 0; i < row.length; i++) {
        final piece = row[i].text.trim();
        if (piece.isEmpty) continue;
        if (rowBuf.isNotEmpty) {
          final prev = row[i - 1];
          if (prev.right > prev.left) {
            final gap = row[i].left - prev.right;
            if (gap <= avgHeight * 0.06 &&
                RegExp(r'[a-zA-Z0-9]$').hasMatch(prev.text.trim()) &&
                RegExp(r'^[a-zA-Z0-9]').hasMatch(piece)) {
              // Pecahan kata pada baris yang sama tanpa spasi visual berarti
            } else if (gap < avgHeight * 1.35) {
              rowBuf.write(' ');
            } else {
              rowBuf.write('   ');
            }
          } else {
            rowBuf.write('   ');
          }
        }
        rowBuf.write(piece);
      }
      if (rowBuf.isNotEmpty) {
        buffer.writeln(rowBuf.toString());
      }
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
    List<String> knownMerchants = const [],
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
          ocrFallback = parseReceiptText(
            fallbackOcrText,
            knownMerchants: knownMerchants,
          );
          if (amount <= 0 && ocrFallback != null && ocrFallback.amount > 0) {
            amount = ocrFallback.amount;
          }
        }

        final merchant = rawMerchant.isNotEmpty
            ? _finalizeMerchantName(rawMerchant, knownMerchants: knownMerchants)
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
              ? _finalizeMerchantName(merchantRaw, knownMerchants: knownMerchants)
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
        final merchant = merchantStr.trim().isNotEmpty
            ? _finalizeMerchantName(merchantStr, knownMerchants: knownMerchants)
            : (_matchKnownMerchant(fallbackMerchant, knownMerchants) ??
                fallbackMerchant);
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
      final parsedText = parseReceiptText(
        payload,
        knownMerchants: knownMerchants,
      );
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
      final merchantGuess = _extractHeaderMerchant(
            lines,
            knownMerchants: knownMerchants,
          ) ??
          'Transaksi QR';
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
  static ParsedReceiptResult? parseReceiptText(
    String rawText, {
    List<String> knownMerchants = const [],
  }) {
    if (rawText.trim().isEmpty) return null;

    final lower = rawText.toLowerCase();
    final lines = rawText
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // 1. Deteksi Merchant, Kategori & Sumber Bayar (Known Brands -> Merchant Memory -> Smart Header Fallback)
    final meta = _detectMerchantAndMeta(
      lines,
      lower,
      knownMerchants: knownMerchants,
    );

    // 2. Deteksi Total Nominal Belanja, Dibayar (Tunai/QRIS), & Kembalian secara fleksibel
    final amountInfo = _extractAmountDetails(rawText);
    final detectedAmount = amountInfo.total;

    // 3. Deteksi Tanggal
    final detectedDate = _extractDate(rawText);

    // 4. Deteksi Daftar Barang / Ringkasan Baris (bersih dari alamat, kota, no HP, & header toko)
    final merchantLower = meta.merchant.toLowerCase();
    final merchantCompact = _compactMerchantKey(meta.merchant);
    final items = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final l = line.toLowerCase();
      if (line.length <= 3) continue;
      if (_isNoiseMetaLine(l) || _isAddressOrHeaderNoise(l)) continue;
      if (_isLikelyCityOrAddressLine(line)) continue;
      if (i == 0 && _extractMoneyTokensFromLine(line, allowPlainIntegers: false).isEmpty) {
        continue;
      }
      if (merchantLower.length >= 4 &&
          (l.contains(merchantLower) ||
              (merchantCompact.length >= 5 && _compactMerchantKey(line) == merchantCompact))) {
        continue;
      }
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
    String lower, {
    List<String> knownMerchants = const [],
  }) {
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

    if (merchant.isEmpty && knownMerchants.isNotEmpty) {
      final headerCandidates = lines
          .take(7)
          .where((raw) => !_isNonMerchantHeaderLine(raw))
          .map(_stripTrailingContact)
          .where((c) => c.length >= 3)
          .toList();
      for (int i = 0; i < headerCandidates.length; i++) {
        final directMatch = _matchKnownMerchant(
          headerCandidates[i],
          knownMerchants,
        );
        if (directMatch != null) {
          merchant = directMatch;
          break;
        }
        if (i + 1 < headerCandidates.length &&
            headerCandidates[i].length <= 24 &&
            headerCandidates[i + 1].length <= 24) {
          final mergedMatch = _matchKnownMerchant(
            '${headerCandidates[i]} ${headerCandidates[i + 1]}',
            knownMerchants,
          );
          if (mergedMatch != null) {
            merchant = mergedMatch;
            break;
          }
        }
      }
    }

    if (merchant.isEmpty) {
      merchant = _extractHeaderMerchant(
            lines,
            knownMerchants: knownMerchants,
          ) ??
          'Belanja Toko';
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

  static String _stripTrailingContact(String raw) {
    return raw
        .trim()
        .replaceFirst(
          RegExp(r'\s*(?:[/|•\-]\s*)?(?:\+?62|0)8[0-9\-\s]{6,}.*$'),
          '',
        )
        .replaceFirst(
          RegExp(r'\s*\b(?:telp|tlp|hp|wa)\b.*$', caseSensitive: false),
          '',
        )
        .trim();
  }

  static String? _extractHeaderMerchant(
    List<String> lines, {
    List<String> knownMerchants = const [],
  }) {
    for (final raw in lines.take(7)) {
      if (_isNonMerchantHeaderLine(raw)) continue;
      final candidate = _stripTrailingContact(raw);
      if (candidate.length < 3) continue;
      return _finalizeMerchantName(candidate, knownMerchants: knownMerchants);
    }
    return null;
  }

  static bool _isNonMerchantHeaderLine(String raw) {
    final rawLower = raw.trim().toLowerCase();
    if (_isNoiseMetaLine(rawLower)) return true;

    final line = _stripTrailingContact(raw);
    final lower = line.toLowerCase();
    if (line.length < 3 || line.length > 42) return true;
    if (!RegExp(r'[a-zA-Z]{2,}').hasMatch(line)) return true;
    if (RegExp(r'^[-=*_.\s#~/\\|]+$').hasMatch(line)) return true;
    if (RegExp(r'^(?:rp\.?|idr)\s*[0-9.,]*\b', caseSensitive: false).hasMatch(line)) {
      return true;
    }
    // Abaikan baris item belanja berharga ribuan di bagian atas nota (mis. "NASI PECEL 15.000")
    if (RegExp(r'\s+[0-9]{1,3}(?:[.,][0-9]{3})+\s*$').hasMatch(line)) return true;
    if (_isNoiseMetaLine(lower) || _isAddressOrHeaderNoise(lower)) return true;
    if (_isLikelyCityOrAddressLine(line)) return true;
    if (_datePattern.hasMatch(line) && line.length < 18) return true;
    if (_timePattern.hasMatch(line) && line.length < 14) return true;
    if (lower.startsWith('@') || lower.contains('powered by')) return true;

    return RegExp(
      r'^(?:ruko|komp|mall|plaza|cab\.?|cabang|branch|gerai|unit|outlet|telp|tlp|wa\s|npwp|kasir|cashier|operator|shift|no\.|no\s|tgl|tanggal|waktu|jam|date|time|struk|nota|receipt|invoice|selamat|welcome|terima\s+kasih|thank\s+you|meja|table|order|antrian|queue|trx|transaksi|bill|check|reprint|copy|duplicate|salinan|lunas|paid|merchant\s+id|mid|tid|nmid|ref|appr|batch|trace|pelanggan|customer|member|subtotal|total|diskon|discount|pajak|tax|pb1|ppn|tunai|cash|kembali|kembalian|change|qris)\b',
    ).hasMatch(lower);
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
        lower.contains('tiktok') ||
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
        lower.contains('powered by') ||
        RegExp(r'\bno\.\s*\d').hasMatch(lower) ||
        RegExp(r'\b(?:\+?62|0)8[0-9\-]{8,}\b').hasMatch(lower);
  }

  static const Set<String> _locationPrefixes = {
    'kota',
    'kab',
    'kabupaten',
    'kec',
    'kecamatan',
    'kel',
    'kelurahan',
    'prov',
    'provinsi',
    'dki',
    'diy',
    'daerah',
    'istimewa',
    'pulau',
    'raya',
    'barat',
    'timur',
    'selatan',
    'utara',
    'tengah',
    'pusat',
    'tenggara',
    'daya',
    'indonesia',
  };

  static const Set<String> _indonesianCitiesAndProvinces = {
    'jakarta',
    'jakpus',
    'jaksel',
    'jaktim',
    'jakbar',
    'jakut',
    'bogor',
    'depok',
    'tangerang',
    'tangsel',
    'bekasi',
    'karawang',
    'cikarang',
    'cibubur',
    'serpong',
    'bsd',
    'bintaro',
    'bandung',
    'cimahi',
    'cirebon',
    'tasikmalaya',
    'garut',
    'sukabumi',
    'purwakarta',
    'subang',
    'sumedang',
    'serang',
    'cilegon',
    'pandeglang',
    'lebak',
    'semarang',
    'solo',
    'surakarta',
    'yogyakarta',
    'jogja',
    'jogjakarta',
    'sleman',
    'bantul',
    'magelang',
    'pekalongan',
    'tegal',
    'purwokerto',
    'banyumas',
    'cilacap',
    'kebumen',
    'purworejo',
    'klaten',
    'boyolali',
    'sragen',
    'karanganyar',
    'wonogiri',
    'sukoharjo',
    'salatiga',
    'kudus',
    'pati',
    'jepara',
    'rembang',
    'blora',
    'kendal',
    'batang',
    'pemalang',
    'brebes',
    'surabaya',
    'sidoarjo',
    'gresik',
    'lamongan',
    'mojokerto',
    'jombang',
    'malang',
    'batu',
    'pasuruan',
    'probolinggo',
    'lumajang',
    'jember',
    'bondowoso',
    'situbondo',
    'banyuwangi',
    'kediri',
    'blitar',
    'tulungagung',
    'trenggalek',
    'nganjuk',
    'madiun',
    'magetan',
    'ngawi',
    'ponorogo',
    'pacitan',
    'bojonegoro',
    'tuban',
    'bangkalan',
    'sampang',
    'pamekasan',
    'sumenep',
    'denpasar',
    'badung',
    'gianyar',
    'tabanan',
    'kuta',
    'ubud',
    'seminyak',
    'canggu',
    'bali',
    'mataram',
    'lombok',
    'kupang',
    'medan',
    'binjai',
    'deli',
    'serdang',
    'siantar',
    'aceh',
    'padang',
    'bukittinggi',
    'pekanbaru',
    'dumai',
    'batam',
    'tanjungpinang',
    'jambi',
    'palembang',
    'prabumulih',
    'bengkulu',
    'lampung',
    'pontianak',
    'singkawang',
    'palangkaraya',
    'banjarmasin',
    'banjarbaru',
    'samarinda',
    'balikpapan',
    'bontang',
    'tarakan',
    'manado',
    'bitung',
    'palu',
    'kendari',
    'makassar',
    'parepare',
    'gorontalo',
    'ambon',
    'ternate',
    'jayapura',
    'sorong',
    'merauke',
    'jawa',
    'sumatera',
    'sumatra',
    'kalimantan',
    'sulawesi',
    'papua',
    'nusa',
    'banten',
    'riau',
    'kepulauan',
    'maluku',
    'nad',
    'jabodetabek',
    'jatim',
    'jateng',
    'jabar',
    'sulsel',
    'sumut',
    'sumbar',
    'kaltim',
    'kalsel',
  };

  static bool _isLikelyCityOrAddressLine(String rawLine) {
    final lower = rawLine.toLowerCase().trim();
    if (lower.isEmpty) return false;

    if (RegExp(
      r'\b(?:jl\.?|jln\.?|jalan|kec\.?|kecamatan|kel\.?|kelurahan|kab\.?|kabupaten|kabjpaten|prov\.?|provinsi|perum\.?|perumahan|komp\.?|komplek|blok|kav\.?|kode\s*pos)\b',
    ).hasMatch(lower)) {
      return true;
    }
    if (RegExp(r'\brt\.?\s*0*\d+\b').hasMatch(lower) ||
        RegExp(r'\brw\.?\s*0*\d+\b').hasMatch(lower)) {
      return true;
    }
    if (RegExp(r'\bno\.?\s*\d{1,4}[a-z]?\b').hasMatch(lower) &&
        RegExp(
          r'\b(?:raya|blok|km|lt|lantai|rt|rw|surabaya|jakarta|bandung|semarang|yogyakarta|medan|makassar|malang|bekasi|depok|tangerang|bogor|sidoarjo|denpasar|solo)\b',
        ).hasMatch(lower)) {
      return true;
    }

    final tokens = lower
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return false;

    if (RegExp(r'^(?:cab\.?|cabang|branch|gerai|unit|outlet)$')
        .hasMatch(tokens.first)) {
      if (lower.contains(':') ||
          lower.contains('-') ||
          tokens.any((t) => RegExp(r'^\d+$').hasMatch(t))) {
        return true;
      }
      final rest = tokens.skip(1).where((t) => !_locationPrefixes.contains(t));
      if (rest.isNotEmpty && rest.every(_indonesianCitiesAndProvinces.contains)) {
        return true;
      }
    }

    int cityCount = 0;
    for (final t in tokens) {
      if (_indonesianCitiesAndProvinces.contains(t)) {
        cityCount++;
        continue;
      }
      if (_locationPrefixes.contains(t)) {
        continue;
      }
      if (RegExp(r'^[1-9]\d{4}$').hasMatch(t)) {
        continue;
      }
      if (t == 'id' || t == 'no') {
        continue;
      }
      return false;
    }
    return cityCount >= 1;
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
    double taxAndFees = 0.0;
    double discount = 0.0;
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

      if (!l.contains('npwp') &&
          RegExp(
            r'\b(?:ppn|pb1|pbi|pajak|tax|service\s+charge|biaya\s+(?:layanan|admin|service|jasa)|ongkir|ongkos\s+kirim|delivery\s+fee)\b',
          ).hasMatch(l)) {
        if (tokens.isNotEmpty) {
          taxAndFees += tokens.last;
        }
        continue;
      }

      if (RegExp(
        r'\b(?:total\s+hemat|anda\s+hemat|diskon|discount|potongan|voucher|promo)\b',
      ).hasMatch(l)) {
        if (tokens.isNotEmpty) {
          discount += tokens.last;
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

    final double? tenderImpliedTotal =
        (cashPaid > changeAmount && changeAmount > 0 && (cashPaid - changeAmount) >= 500)
            ? (cashPaid - changeAmount)
            : null;
    final double? componentImpliedTotal =
        (subtotal > 0 && (taxAndFees > 0 || discount > 0) && (subtotal + taxAndFees - discount) >= 500)
            ? (subtotal + taxAndFees - discount)
            : null;

    double resolvedTotal = 0.0;
    if (grandTotal > 0) {
      resolvedTotal = grandTotal;
    } else if (plainTotal > 0) {
      resolvedTotal = plainTotal;
    } else if (componentImpliedTotal != null) {
      resolvedTotal = componentImpliedTotal;
    } else if (subtotal > 0) {
      resolvedTotal = subtotal;
    } else if (digitalTender > 0) {
      resolvedTotal = digitalTender;
    } else if (tenderImpliedTotal != null) {
      resolvedTotal = tenderImpliedTotal;
    } else if (cashPaid > 0) {
      resolvedTotal = cashPaid;
    }

    // Validasi logis & koreksi angka buram pada Total memakai bukti matematis (Bayar - Kembali)
    if (tenderImpliedTotal != null) {
      if (resolvedTotal <= 0 ||
          resolvedTotal == cashPaid ||
          (_looksLikeBlurryVariant(resolvedTotal, tenderImpliedTotal) &&
              resolvedTotal != tenderImpliedTotal)) {
        resolvedTotal = tenderImpliedTotal;
      }
    }

    // Hitung penjumlahan item baris (qty @ harga / daftar belanja) untuk validasi silang atau fallback
    final double itemLinesSum = _computeItemLinesSum(
      rawLines,
      taxAndFees: taxAndFees,
      discount: discount,
    );

    if (resolvedTotal > 0 &&
        (grandTotal > 0 || plainTotal > 0) &&
        tenderImpliedTotal == null) {
      if (componentImpliedTotal != null &&
          _looksLikeBlurryVariant(resolvedTotal, componentImpliedTotal)) {
        resolvedTotal = componentImpliedTotal;
      } else if (itemLinesSum >= 1000 &&
          _looksLikeBlurryVariant(resolvedTotal, itemLinesSum)) {
        resolvedTotal = itemLinesSum;
      }
    }

    // Fallback tanpa label "Total": gunakan kalkulasi item (+ pajak - diskon) bila valid
    if (resolvedTotal <= 0 && itemLinesSum >= 500) {
      resolvedTotal = itemLinesSum;
    }

    if (resolvedTotal <= 0) {
      // Priority 4: Nominal dengan awalan Rp / IDR di baris non-noise
      final currencyMatches = <double>[];
      for (final line in rawLines) {
        final l = line.toLowerCase();
        if (_containsAny(l, ['kembali', 'kembalian', 'change', 'hemat', 'diskon', 'discount'])) {
          continue;
        }
        if (l.contains('rp') || l.contains('idr')) {
          currencyMatches.addAll(_extractMoneyTokensFromLine(line, allowPlainIntegers: true));
        }
      }
      if (currencyMatches.isNotEmpty) {
        resolvedTotal = currencyMatches.reduce(math.max);
      }
    }

    if (resolvedTotal <= 0) {
      // Priority 5: Angka berformat ribuan (titik/koma/shorthand) di baris transaksi non-noise
      final formattedMatches = <double>[];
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
        for (final val in _extractMoneyTokensFromLine(line, allowPlainIntegers: false)) {
          if (val >= 1000) formattedMatches.add(val);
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

  static bool _looksLikeBlurryVariant(double candidate, double reference) {
    final a = candidate.round().toString();
    final b = reference.round().toString();
    if (a == b || a.length < 3 || b.length < 4) return false;
    // Kasus angka depan terpotong/buram (mis. "8.500" vs "18.500" atau "3.000" vs "23.000")
    if (a.length < b.length && b.endsWith(a) && (b.length - a.length) <= 2) {
      return true;
    }
    // Kasus 1 digit salah baca OCR (mis. "13.500" vs "18.500")
    if (a.length == b.length && _levenshteinDistance(a, b) == 1) {
      return true;
    }
    return false;
  }

  static double _computeItemLinesSum(
    List<String> rawLines, {
    double taxAndFees = 0.0,
    double discount = 0.0,
  }) {
    double sum = 0.0;
    int itemCount = 0;

    final atUnitRegex = RegExp(
      r'@\s*((?:rp\.?|idr)?\s*[0-9OoDdQqIlZzSsBbG.,]+(?:\s*(?:rb|ribu|jt|juta|k))?)',
      caseSensitive: false,
    );
    final trailingQtyBeforeAtRegex = RegExp(
      r'\b([1-9][0-9]?(?:[.,][0-9]+)?)\s*(?:x|×|\*|pcs|porsi|cup|btl|bh)?\s*$',
      caseSensitive: false,
    );
    final explicitQtyBeforeAtRegex = RegExp(
      r'(?:^|\s)([1-9][0-9]?(?:[.,][0-9]+)?)\s*(?:x|×|\*|pcs|porsi|cup|btl|bh)\b',
      caseSensitive: false,
    );
    final trailingEqMathRegex = RegExp(
      r'\b([1-9][0-9]?)\s*[x×*]\s*((?:rp\.?|idr)?\s*[0-9OoDdQqIlZzSsBbG.,]+(?:\s*(?:rb|ribu|jt|juta|k))?)\s*=\s*$',
      caseSensitive: false,
    );

    for (final line in rawLines) {
      final l = _normalizeOcrKeywordText(line);
      if (l.length <= 2) continue;
      if (_isNoiseMetaLine(l) || _isAddressOrHeaderNoise(l)) continue;
      if (_isLikelyCityOrAddressLine(line)) continue;
      if (_containsAny(l, [
            'kembali',
            'kembalian',
            'change',
            'tunai',
            'cash',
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
            'ppn',
            'pb1',
            'pbi',
            'pajak',
            'tax',
            'service charge',
            'biaya layanan',
            'biaya admin',
            'biaya jasa',
            'ongkir',
            'ongkos kirim',
            'delivery fee',
            'harga/l',
            'liter',
            'npwp',
            'trace',
            'appr',
            'ref',
            'batch',
            'poin',
            'point',
            'saldo',
            'kasir',
            'meja',
          ]) ||
          RegExp(
            r'\b(?:total|subtotal|sub\s+total|jumlah|tagihan|total\s+hemat|anda\s+hemat|diskon|discount|potongan|voucher)\b',
          ).hasMatch(l)) {
        continue;
      }
      if (_datePattern.hasMatch(line) &&
          _extractMoneyTokensFromLine(line, allowPlainIntegers: false).isEmpty) {
        continue;
      }

      final lineTokens = _extractMoneyTokensFromLine(
        line,
        allowPlainIntegers: false,
      );

      // Cek ekspresi aritmetika qty @ harga atau "qty x harga ="
      final atMatch = atUnitRegex.firstMatch(line);
      if (atMatch != null) {
        final beforeAt = line.substring(0, atMatch.start);
        final qtyMatch = trailingQtyBeforeAtRegex.firstMatch(beforeAt) ??
            explicitQtyBeforeAtRegex.firstMatch(beforeAt);
        final qty = qtyMatch != null
            ? double.tryParse((qtyMatch.group(1) ?? '').replaceAll(',', '.'))
            : 1.0;
        final unitTokens = _extractMoneyTokensFromLine(
          atMatch.group(1) ?? '',
          allowPlainIntegers: true,
        );
        if (qty != null && qty > 0 && unitTokens.isNotEmpty) {
          final product = qty * unitTokens.first;
          final afterAtTokens = _extractMoneyTokensFromLine(
            line.substring(atMatch.end),
            allowPlainIntegers: false,
          );
          final resolvedLine = afterAtTokens.isNotEmpty &&
                  !_looksLikeBlurryVariant(afterAtTokens.last, product)
              ? afterAtTokens.last
              : product;
          if (resolvedLine >= 500 && resolvedLine <= 50000000) {
            sum += resolvedLine;
            itemCount++;
            continue;
          }
        }
      }

      final eqMatch = trailingEqMathRegex.firstMatch(line);
      if (eqMatch != null) {
        final qty = double.tryParse(eqMatch.group(1) ?? '');
        final unitTokens = _extractMoneyTokensFromLine(
          eqMatch.group(2) ?? '',
          allowPlainIntegers: true,
        );
        if (qty != null && qty > 0 && unitTokens.isNotEmpty) {
          final product = qty * unitTokens.first;
          if (product >= 500 && product <= 50000000) {
            sum += product;
            itemCount++;
            continue;
          }
        }
      }

      if (lineTokens.isEmpty) continue;
      // Penjumlahan eksplisit pada 1 baris tanpa "=" (mis. "Nasi 15.000 + 5.000")
      if (line.contains('+') && !line.contains('=') && lineTokens.length >= 2) {
        final lineSum = lineTokens.fold(0.0, (acc, v) => acc + v);
        if (lineSum >= 500 && lineSum <= 50000000) {
          sum += lineSum;
          itemCount++;
          continue;
        }
      }

      final lineTotal = lineTokens.last;
      if (lineTotal >= 500 && lineTotal <= 50000000) {
        sum += lineTotal;
        itemCount++;
      }
    }

    if (itemCount == 0 || sum <= 0) return 0.0;
    final adjusted = sum + taxAndFees - discount;
    return adjusted >= 500 ? adjusted : sum;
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
    // Mendukung angka standar, singkatan Rupiah (rb/ribu/k/jt/juta), & pemulihan karakter OCR buram
    final tokenRegex = RegExp(
      r'(?:(rp\.?|idr)\s*)?([0-9OoDdQqIlZzSsBbG|]+(?:[.,]\s?[0-9OoDdQqIlZzSsBbG|]{1,3})*(?:\s*(?:rb|ribu|jt|juta|k))?)',
      caseSensitive: false,
    );

    final results = <double>[];
    for (final m in tokenRegex.allMatches(sanitized)) {
      final hasPrefix = (m.group(1) ?? '').trim().isNotEmpty;
      final rawToken = (m.group(2) ?? '').trim();
      if (rawToken.isEmpty) continue;
      if (!RegExp(r'[0-9]').hasMatch(rawToken)) continue;

      if (!hasPrefix && m.start > 0) {
        final prevChar = sanitized[m.start - 1];
        if (RegExp(r'[a-zA-Z0-9]').hasMatch(prevChar)) continue;
      }

      final afterIdx = m.end;
      if (afterIdx < sanitized.length) {
        final nextChar = sanitized[afterIdx].toLowerCase();
        if (nextChar == '%' || RegExp(r'[a-zA-Z0-9]').hasMatch(nextChar)) {
          continue;
        }
      }

      final parsed = _parseMoneyCandidate(
        rawToken,
        hasCurrencyPrefix: hasPrefix,
        allowPlainIntegers: allowPlainIntegers,
      );
      if (parsed == null) continue;

      final hasSeparatorOrSuffix = rawToken.contains('.') ||
          rawToken.contains(',') ||
          RegExp(r'(?:rb|ribu|jt|juta|k)$', caseSensitive: false).hasMatch(rawToken);
      if (!hasSeparatorOrSuffix &&
          parsed >= 1900 &&
          parsed <= 2100 &&
          !line.toLowerCase().contains('rp')) {
        continue;
      }
      if (parsed >= 500 && parsed <= 100000000) {
        results.add(parsed);
      }
    }
    return results;
  }

  static double? _parseMoneyCandidate(
    String rawToken, {
    required bool hasCurrencyPrefix,
    required bool allowPlainIntegers,
  }) {
    final suffixMatch = RegExp(
      r'^([0-9OoDdQqIlZzSsBbG.,\s]+?)\s*(rb|ribu|jt|juta|k)$',
      caseSensitive: false,
    ).firstMatch(rawToken.trim());

    if (suffixMatch != null) {
      final baseRaw = (suffixMatch.group(1) ?? '').trim().replaceAll(',', '.');
      final suffix = (suffixMatch.group(2) ?? '').toLowerCase();
      final baseClean = RegExp(r'[a-zA-Z|]').hasMatch(baseRaw)
          ? _mapOcrDigitConfusables(baseRaw)
          : baseRaw;
      if (RegExp(r'[^0-9.]').hasMatch(baseClean)) return null;
      final baseVal = double.tryParse(baseClean);
      if (baseVal == null || baseVal <= 0 || baseVal > 999) return null;
      final multiplier =
          (suffix == 'jt' || suffix == 'juta') ? 1000000.0 : 1000.0;
      return baseVal * multiplier;
    }

    final compact = rawToken.replaceAll(RegExp(r'\s+'), '');
    final hasSeparator = compact.contains('.') || compact.contains(',');
    final hasLookalikeLetters = RegExp(r'[a-zA-Z|]').hasMatch(compact);

    if (hasLookalikeLetters) {
      final normalized = _mapOcrDigitConfusables(compact);
      if (RegExp(r'[^0-9.,]').hasMatch(normalized)) return null;

      final digitsOnlyLen = normalized.replaceAll(RegExp(r'[^0-9]'), '').length;
      if (hasSeparator) {
        final parts = normalized.split(RegExp(r'[.,]'));
        final validGroupedThousands = parts.length >= 2 &&
            parts.first.isNotEmpty &&
            parts.first.length <= 3 &&
            (parts.last.length == 3 ||
                (parts.length >= 3 &&
                    parts.skip(1).take(parts.length - 2).every((p) => p.length == 3) &&
                    parts.last.length <= 2));
        if (!validGroupedThousands) return null;
      } else if (!hasCurrencyPrefix || digitsOnlyLen < 4) {
        return null;
      }
      return _parseAmountToken(normalized);
    }

    if (!hasSeparator && !allowPlainIntegers) return null;
    return _parseAmountToken(compact);
  }

  static String _mapOcrDigitConfusables(String input) {
    final sb = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      switch (ch) {
        case 'O':
        case 'o':
        case 'D':
        case 'Q':
          sb.write('0');
          break;
        case 'I':
        case 'l':
        case '|':
          sb.write('1');
          break;
        case 'Z':
        case 'z':
          sb.write('2');
          break;
        case 'S':
        case 's':
          sb.write('5');
          break;
        case 'G':
          sb.write('6');
          break;
        case 'B':
          sb.write('8');
          break;
        default:
          sb.write(ch);
      }
    }
    return sb.toString();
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

  static const Set<String> _businessDictionaryWords = {
    'zamzam',
    'alfamart',
    'alfamidi',
    'indomaret',
    'pertamina',
    'starbucks',
    'kenangan',
    'nusantara',
    'sejahtera',
    'mandiri',
    'sentosa',
    'makmur',
    'berkah',
    'barokah',
    'amanah',
    'roastery',
    'espresso',
    'coffee',
    'kopi',
    'warung',
    'restoran',
    'restaurant',
    'bakery',
    'martabak',
    'bakso',
    'geprek',
    'pecel',
    'padang',
    'sunda',
    'palembang',
    'apotek',
    'laundry',
    'minimarket',
    'supermarket',
    'photocopy',
    'elektronik',
    'furniture',
    'barbershop',
    'pancake',
    'croissant',
    'gelato',
    'matcha',
    'caramel',
    'bismillah',
    'alhamdulillah',
    'alfatih',
    'hidayah',
    'syariah',
    'kencana',
    'mulia',
    'utama',
    'abadi',
    'keluarga',
    'bersama',
    'bintang',
    'cahaya',
    'pelita',
    'harmoni',
    'delima',
    'mutiara',
    'permata',
    'angkasa',
    'buana',
    'karya',
    'citra',
    'agung',
    'segar',
    'nikmat',
    'lezat',
    'sedap',
    'mantap',
    'istana',
    'pondok',
    'kedai',
    'saung',
    'dapur',
    'kampung',
    'taman',
    'puncak',
    'pesona',
    'graha',
    'wisma',
    'surya',
    'fajar',
    'senja',
    'khalifa',
    'madinah',
  };

  static const Set<String> _protectedShortWords = {
    'pak',
    'bu',
    'ibu',
    'mas',
    'mba',
    'mbak',
    'bang',
    'om',
    'kak',
    'dek',
    'haji',
    'hj',
    'sri',
    'budi',
    'adi',
    'ani',
    'eko',
    'dwi',
    'tri',
    'nusa',
    'sari',
    'jaya',
    'maju',
    'raya',
    'putra',
    'putri',
    'bunda',
    'sate',
    'mie',
    'teh',
    'es',
    'kue',
    'roti',
    'nasi',
    'ikan',
    'soto',
    'sop',
    'jus',
    'jam',
    'bar',
    'eat',
    'box',
    'hub',
    'lab',
    'new',
    'old',
    'hot',
    'ice',
    'the',
    'and',
    'for',
    'pt',
    'cv',
    'ud',
    'tb',
  };

  static const Map<String, String> _ocrTokenFixes = {
    'coffe': 'coffee',
    'cofee': 'coffee',
    'cofe': 'coffee',
    'cofffe': 'coffee',
    'c0ffee': 'coffee',
    'c0ffe': 'coffee',
    'coff3e': 'coffee',
    'restauran': 'restaurant',
    'laudry': 'laundry',
    'laundy': 'laundry',
    'bakry': 'bakery',
    'bakeky': 'bakery',
    'minimarkef': 'minimarket',
    'supermarkef': 'supermarket',
    'alfanart': 'alfamart',
    '1ndomaret': 'indomaret',
  };

  static String _compactMerchantKey(String input) {
    return _normalizeOcrKeywordText(input)
        .replaceAll('3', 'e')
        .replaceAll('8', 'b')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  static String? _matchKnownMerchant(
    String candidate,
    List<String> knownMerchants,
  ) {
    if (knownMerchants.isEmpty) return null;
    final repairedCandidate = _repairHeaderBusinessWords(
      candidate,
      knownMerchants: knownMerchants,
    );
    final candKey = _compactMerchantKey(repairedCandidate);
    final rawCandKey = _compactMerchantKey(candidate);
    if (candKey.length < 4 && rawCandKey.length < 4) return null;

    // 1. Exact compact match (mengatasi pemisahan spasi OCR: "Zamz Am Coffee" == "Zamzam Coffee")
    for (final known in knownMerchants) {
      final trimmedKnown = known.trim();
      if (trimmedKnown.isEmpty) continue;
      final knownKey = _compactMerchantKey(trimmedKnown);
      if (knownKey.length < 4) continue;
      if (knownKey == candKey || knownKey == rawCandKey) {
        return trimmedKnown;
      }
    }

    // 2. Conservative fuzzy match hanya untuk nama merchant panjang (>= 6 huruf)
    String? bestMatch;
    int bestDistance = 99;
    for (final known in knownMerchants) {
      final trimmedKnown = known.trim();
      if (trimmedKnown.isEmpty) continue;
      final knownKey = _compactMerchantKey(trimmedKnown);
      if (knownKey.length < 6 || candKey.length < 6) continue;
      if (knownKey[0] != candKey[0]) continue;

      final maxDist = (knownKey.length >= 11 && candKey.length >= 11) ? 2 : 1;
      if ((knownKey.length - candKey.length).abs() > maxDist) continue;
      if (maxDist == 2 && knownKey[1] != candKey[1]) continue;

      final dist = _levenshteinDistance(candKey, knownKey);
      if (dist <= maxDist && dist < bestDistance) {
        bestDistance = dist;
        bestMatch = trimmedKnown;
      }
    }
    return bestMatch;
  }

  static String _repairHeaderBusinessWords(
    String input, {
    List<String> knownMerchants = const [],
  }) {
    final collapsed = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.isEmpty) return collapsed;

    final knownWords = <String>{..._businessDictionaryWords};
    for (final m in knownMerchants) {
      for (final w in m.toLowerCase().split(RegExp(r'[^a-z0-9]+'))) {
        if (w.length >= 4) {
          knownWords.add(
            _normalizeOcrKeywordText(w).replaceAll('3', 'e').replaceAll('8', 'b'),
          );
        }
      }
    }

    String toOcrLetters(String s) => _normalizeOcrKeywordText(s)
        .replaceAll('3', 'e')
        .replaceAll('8', 'b');

    String repairSingleToken(String token) {
      final clean = token.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (clean.isEmpty) return token;
      if (_ocrTokenFixes.containsKey(clean)) return _ocrTokenFixes[clean]!;
      final hasLetters = RegExp(r'[a-z]').hasMatch(clean);
      final hasDigits = RegExp(r'[0-9]').hasMatch(clean);
      if (hasLetters && hasDigits) {
        final norm = toOcrLetters(clean);
        if (_ocrTokenFixes.containsKey(norm)) return _ocrTokenFixes[norm]!;
        if (knownWords.contains(norm)) return norm;
      }
      return token;
    }

    final rawTokens = collapsed.split(' ');
    final mergedTokens = <String>[];
    final alphaNumRegex = RegExp(r'^[a-zA-Z0-9]+$');

    int i = 0;
    while (i < rawTokens.length) {
      if (i + 1 < rawTokens.length &&
          alphaNumRegex.hasMatch(rawTokens[i]) &&
          alphaNumRegex.hasMatch(rawTokens[i + 1])) {
        final c1 = rawTokens[i].toLowerCase();
        final c2 = rawTokens[i + 1].toLowerCase();
        final bothHaveLetters =
            RegExp(r'[a-z]').hasMatch(c1) && RegExp(r'[a-z]').hasMatch(c2);
        final neitherIsProtected = !knownWords.contains(c1) &&
            !knownWords.contains(c2) &&
            !_protectedShortWords.contains(c1) &&
            !_protectedShortWords.contains(c2);

        if (bothHaveLetters && neitherIsProtected) {
          final joined = '$c1$c2';
          final joinedOcr = '${toOcrLetters(c1)}${toOcrLetters(c2)}';
          if (joined.length >= 5) {
            if (_ocrTokenFixes.containsKey(joined)) {
              mergedTokens.add(_ocrTokenFixes[joined]!);
              i += 2;
              continue;
            }
            if (knownWords.contains(joined)) {
              mergedTokens.add(joined);
              i += 2;
              continue;
            }
            if (_ocrTokenFixes.containsKey(joinedOcr)) {
              mergedTokens.add(_ocrTokenFixes[joinedOcr]!);
              i += 2;
              continue;
            }
            if (knownWords.contains(joinedOcr)) {
              mergedTokens.add(joinedOcr);
              i += 2;
              continue;
            }
          }
        }
      }
      mergedTokens.add(repairSingleToken(rawTokens[i]));
      i++;
    }

    return mergedTokens.join(' ');
  }

  static String _finalizeMerchantName(
    String raw, {
    List<String> knownMerchants = const [],
  }) {
    final direct = _matchKnownMerchant(raw, knownMerchants);
    if (direct != null) return direct;
    final repaired = _repairHeaderBusinessWords(
      raw,
      knownMerchants: knownMerchants,
    );
    return _matchKnownMerchant(repaired, knownMerchants) ??
        _cleanMerchantName(repaired);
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
