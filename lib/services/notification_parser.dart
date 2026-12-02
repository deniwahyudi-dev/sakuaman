import '../models/transaction.dart';

class ParsedNotificationResult {
  final String title;
  final double amount;
  final TransactionType type;
  final String category;
  final String source;
  final String rawBody;

  ParsedNotificationResult({
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.source,
    required this.rawBody,
  });

  TransactionModel toTransaction() {
    return TransactionModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: DateTime.now(),
      source: source,
      note: "Auto-catat via Notif $source",
    );
  }
}

class _SourceRule {
  final String sourceKey;
  final List<String> packageTokens;
  final List<String> textTokens;

  const _SourceRule({
    required this.sourceKey,
    required this.packageTokens,
    required this.textTokens,
  });
}

class NotificationParserEngine {
  static const List<_SourceRule> _sourceRules = [
    // Bank Digital spesifik harus diperiksa SEBELUM induk/token singkat (blu < BCA, Danamon < DANA).
    _SourceRule(
      sourceKey: 'blu',
      packageTokens: ['bcadigital', 'blu'],
      textTokens: ['blu by bca', 'bcadigital', 'bluaccount', 'blu'],
    ),
    _SourceRule(
      sourceKey: 'SeaBank',
      packageTokens: ['seabank'],
      textTokens: ['seabank'],
    ),
    _SourceRule(
      sourceKey: 'Jago',
      packageTokens: ['jago'],
      textTokens: ['bank jago', 'kantong jago', 'jago'],
    ),
    _SourceRule(
      sourceKey: 'Jenius',
      packageTokens: ['btpn', 'jenius'],
      textTokens: ['jenius', 'btpn'],
    ),
    _SourceRule(
      sourceKey: 'Allo',
      packageTokens: ['allobank'],
      textTokens: ['allo bank', 'allo prime', 'allo pay'],
    ),
    _SourceRule(
      sourceKey: 'Danamon',
      packageTokens: ['danamon', 'dbank'],
      textTokens: ['danamon', 'd-bank'],
    ),
    _SourceRule(
      sourceKey: 'CIMB',
      packageTokens: ['cimbniaga', 'cimb', 'octo'],
      textTokens: ['cimb niaga', 'cimb', 'octo mobile', 'octo pay', 'octo'],
    ),
    _SourceRule(
      sourceKey: 'Permata',
      packageTokens: ['permata', 'permatamobile'],
      textTokens: ['permatamobile', 'permatame', 'permata'],
    ),
    _SourceRule(
      sourceKey: 'BTN',
      packageTokens: ['btn'],
      textTokens: ['btn mobile', 'bank btn', 'btn'],
    ),
    _SourceRule(
      sourceKey: 'BSI',
      packageTokens: ['bsi', 'bsimobile', 'byond'],
      textTokens: ['byond', 'bsi mobile', 'bsi'],
    ),
    _SourceRule(
      sourceKey: 'Muamalat',
      packageTokens: ['muamalat'],
      textTokens: ['muamalat', 'mdin'],
    ),
    _SourceRule(
      sourceKey: 'BCA',
      packageTokens: ['mybca', 'bcamobile', 'bca'],
      textTokens: ['mybca', 'bca mobile', 'klikbca', 'flazz', 'bca'],
    ),
    _SourceRule(
      sourceKey: 'Mandiri',
      packageTokens: ['mandiri', 'livin'],
      textTokens: ['mandiri', 'livin'],
    ),
    _SourceRule(
      sourceKey: 'BRI',
      packageTokens: ['brimo', 'bri'],
      textTokens: ['brimo', 'brizzi', 'bri'],
    ),
    _SourceRule(
      sourceKey: 'BNI',
      packageTokens: ['wondr', 'bni'],
      textTokens: ['wondr', 'bni'],
    ),
    _SourceRule(
      sourceKey: 'GoPay',
      packageTokens: ['gopay', 'gojek'],
      textTokens: ['gopay', 'gojek'],
    ),
    _SourceRule(
      sourceKey: 'OVO',
      packageTokens: ['ovo'],
      textTokens: ['ovo'],
    ),
    _SourceRule(
      sourceKey: 'ShopeePay',
      packageTokens: ['shopeepay', 'spay', 'shopee'],
      textTokens: ['shopeepay', 'spay', 'shopee'],
    ),
    _SourceRule(
      sourceKey: 'LinkAja',
      packageTokens: ['linkaja', 'telkom.mwallet'],
      textTokens: ['linkaja', 'link aja'],
    ),
  ];

  /// Membaca teks notifikasi masuk dan mengekstrak transaksi keuangan secara lokal di HP.
  static ParsedNotificationResult? parseNotification({
    required String appOrSender,
    required String title,
    required String body,
  }) {
    final originalCombined = '$title $body';
    final combined = originalCombined.toLowerCase();

    // 0. Tolak OTP, gagal/kadaluarsa, pending, dan promo non-transaksi
    if (_isIgnoredNotification(combined)) return null;

    // 1. Filter awal: Apakah ini notifikasi transaksi finansial?
    final bool isFinancial = _containsAny(combined, [
      'rp',
      'idr',
      'berhasil',
      'sukses',
      'transaksi',
      'transfer',
      'pembayaran',
      'qris',
      'top up',
      'diterima',
      'debit',
      'kredit',
      'kamu telah membayar',
      'kamu menerima',
      'payment of',
      'payment to',
      'paid',
      'uang keluar',
      'uang masuk',
    ]);
    if (!isFinancial) return null;

    // 2. Ekstrak Nominal Rupiah
    final double? amount = _extractAmount(combined);
    if (amount == null || amount <= 0) return null;

    // 3. Tentukan Provider / Sumber Transaksi (prioritas paket aplikasi pengirim -> fallback teks)
    final String source = _detectSource(appOrSender, originalCombined, combined);

    // 4. Tentukan Jenis: Pemasukan atau Pengeluaran
    final bool isIncome = _detectIsIncome(combined);
    final TransactionType type =
        isIncome ? TransactionType.income : TransactionType.expense;

    // 5. Ekstrak Nama Merchant / Penerima / Pengirim
    final String cleanTitle = _extractMerchantOrTitle(combined, source, isIncome);

    // 6. Prediksi Kategori Otomatis berdasarkan nama merchant & kata kunci
    final String category = _predictCategory(cleanTitle, combined, isIncome);

    return ParsedNotificationResult(
      title: cleanTitle,
      amount: amount,
      type: type,
      category: category,
      source: source,
      rawBody: body,
    );
  }

  static bool _isIgnoredNotification(String text) {
    if (_containsWord(text, 'otp') ||
        _containsAny(text, [
          'kode otp',
          'kode verifikasi',
          'kode keamanan',
          'jangan berikan',
          'kode rahasia',
        ])) {
      return true;
    }

    if (_containsWord(text, 'gagal') ||
        _containsWord(text, 'dibatalkan') ||
        _containsWord(text, 'ditolak') ||
        _containsWord(text, 'kadaluarsa') ||
        _containsWord(text, 'kedaluwarsa') ||
        _containsWord(text, 'expired') ||
        _containsAny(text, [
          'menunggu pembayaran',
          'selesaikan pembayaran',
          'menunggu konfirmasi',
          'belum dibayar',
        ])) {
      return true;
    }

    if (_containsAny(text, ['sedang diproses', 'memproses pembayaran']) &&
        !_containsAny(text, ['berhasil', 'sukses'])) {
      return true;
    }

    final hasCompletedPayment = _containsAny(text, [
      'pembayaran berhasil',
      'pembayaran qris berhasil',
      'transaksi berhasil',
      'transaksi qris sukses',
      'kamu telah membayar',
      'berhasil dibayar',
      'berhasil dikirim',
      'uang masuk',
      'kamu menerima',
    ]);
    if (!hasCompletedPayment &&
        (_containsAny(text, ['s/d rp', 'hingga rp', 'gratis biaya']) ||
            _containsWord(text, 'promo') ||
            _containsWord(text, 'cashback') ||
            _containsWord(text, 'voucher') ||
            _containsWord(text, 'diskon'))) {
      return true;
    }

    return false;
  }

  /// Ekstraksi nominal uang fleksibel (e.g. Rp 50.000, Rp50.000, IDR 35,000.00)
  static double? _extractAmount(String text) {
    final patterns = [
      RegExp(r'(?:rp|idr)\.?\s*([0-9][0-9.,]*)'),
      RegExp(r'sebesar\s*(?:rp|idr)?\.?\s*([0-9][0-9.,]*)'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null && match.groupCount >= 1) {
        final raw = match.group(1)!.replaceFirst(RegExp(r'[.,]+$'), '');
        final val = _parseLocalizedNumber(raw);
        if (val != null && val > 0) return val;
      }
    }
    return null;
  }

  static double? _parseLocalizedNumber(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;

    final hasDot = cleaned.contains('.');
    final hasComma = cleaned.contains(',');

    if (hasDot && hasComma) {
      final lastDot = cleaned.lastIndexOf('.');
      final lastComma = cleaned.lastIndexOf(',');
      if (lastComma > lastDot) {
        // Format ID: 1.500.000,50
        return double.tryParse(cleaned.replaceAll('.', '').replaceAll(',', '.'));
      }
      // Format EN: 1,500,000.50
      return double.tryParse(cleaned.replaceAll(',', ''));
    }

    if (hasDot) {
      if (RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(cleaned)) {
        return double.tryParse(cleaned.replaceAll('.', ''));
      }
      return double.tryParse(cleaned);
    }

    if (hasComma) {
      if (RegExp(r'^\d{1,3}(?:,\d{3})+$').hasMatch(cleaned)) {
        return double.tryParse(cleaned.replaceAll(',', ''));
      }
      return double.tryParse(cleaned.replaceAll(',', '.'));
    }

    return double.tryParse(cleaned);
  }

  static bool _isGenericSmsPackage(String lowerApp) {
    return lowerApp == 'com.android.mms' ||
        lowerApp == 'com.google.android.apps.messaging' ||
        lowerApp == 'sms' ||
        lowerApp.endsWith('.mms') ||
        lowerApp.endsWith('.sms');
  }

  static bool _containsWord(String text, String token) {
    if (token.isEmpty) return false;
    return RegExp(
      '(?:^|[^a-z0-9])${RegExp.escape(token)}(?:\$|[^a-z0-9])',
      caseSensitive: false,
    ).hasMatch(text);
  }

  static bool _isDanaEwalletInText(String originalCombined, String lowerCombined) {
    // Cek token persis huruf besar 'DANA' atau konteks eksplisit dompet DANA
    // agar kata umum bahasa Indonesia ("menerima dana") tidak salah diklasifikasikan.
    if (RegExp(r'(?:^|[^A-Za-z0-9])DANA(?:$|[^A-Za-z0-9])')
        .hasMatch(originalCombined)) {
      return true;
    }
    return RegExp(
      r'\b(?:saldo|dompet|aplikasi|pakai|via|pembayaran|qris|akun)\s+dana\b|\bdana\s+(?:indonesia|kaget)\b',
    ).hasMatch(lowerCombined);
  }

  /// Deteksi sumber Bank atau E-Wallet dengan prioritas paket aplikasi pengirim.
  static String _detectSource(
    String appOrSender,
    String originalCombined,
    String lowerCombined,
  ) {
    final lowerApp = appOrSender.toLowerCase().trim();

    // Tier 1: Identitas paket/pengirim aplikasi (lewati jika kontainer SMS generik)
    if (lowerApp.isNotEmpty && !_isGenericSmsPackage(lowerApp)) {
      for (final rule in _sourceRules) {
        if (rule.packageTokens.any(
          (tok) => lowerApp.contains(tok) || _containsWord(lowerApp, tok),
        )) {
          return rule.sourceKey;
        }
      }
      if (lowerApp == 'id.dana' ||
          lowerApp.contains('dana.id') ||
          _containsWord(lowerApp, 'dana')) {
        return 'DANA';
      }
    }

    // Tier 2: Fallback analisis kata pada teks notifikasi dengan word-boundary
    for (final rule in _sourceRules) {
      if (rule.textTokens.any((tok) => _containsWord(lowerCombined, tok))) {
        return rule.sourceKey;
      }
    }
    if (_isDanaEwalletInText(originalCombined, lowerCombined)) {
      return 'DANA';
    }

    return 'Bank / E-Wallet';
  }

  /// Deteksi apakah transaksi adalah Pemasukan atau Pengeluaran.
  static bool _detectIsIncome(String text) {
    final hasExplicitIncome = _containsAny(text, [
      'uang masuk',
      'transfer masuk',
      'dana masuk',
      'kamu menerima',
      'terima transfer',
      'menerima dana',
      'saldo bertambah',
      'berhasil diisi',
      'berhasil ditambahkan',
      'terima uang',
      'pembayaran masuk',
      'kredit',
    ]);
    if (hasExplicitIncome) return true;

    final hasExplicitExpense = _containsAny(text, [
      'pembayaran qris',
      'pembayaran berhasil',
      'kamu telah membayar',
      'telah membayar',
      'membayar rp',
      'membayar idr',
      'bayar qris',
      'bayar ke',
      'uang keluar',
      'saldo terpotong',
      'terdebit',
      'pembelian',
      'payment to',
      'paid rp',
      'paid idr',
      'top up ke',
    ]) ||
        _containsWord(text, 'debit');
    if (hasExplicitExpense) return false;

    if (_containsAny(text, ['top up berhasil'])) return true;
    if (_containsWord(text, 'diterima') &&
        !_containsAny(text, ['ke ', 'pembayaran', 'membayar', 'bayar'])) {
      return true;
    }
    return false;
  }

  /// Ekstrak nama tempat belanja / pengirim
  static String _extractMerchantOrTitle(String text, String source, bool isIncome) {
    if (isIncome) {
      if (_containsWord(text, 'dari')) {
        final match = RegExp(
          r'\bdari\s+([a-zA-Z0-9\s\.\-_]+?)(?=\s+(?:sebesar|ke|pada|telah|berhasil|sukses|senilai|a\.n\.?)\b|\.(?:\s|$)|$)',
        ).firstMatch(text);
        if (match != null) {
          final candidate = _sanitizeMerchantCandidate(match.group(1)!);
          if (candidate.isNotEmpty) {
            return "Transfer dari ${_capitalize(candidate)}";
          }
        }
      }
      return "Pemasukan $source";
    }

    // Pola Pengeluaran (wajib word boundary `\b` agar kata seperti "membayar"
    // tidak memicu `bayar` lalu menangkap nominal "Rp 18" dari "Rp 18.500").
    final merchantPatterns = [
      RegExp(
        r'\b(?:ke|kepada|di|merchant|bayar|to)\s+(?!rp\b|idr\b|[0-9.,]+\b)([a-zA-Z0-9\s\.\-_&]+?)(?=\s+(?:sebesar|pada|berhasil|sukses|menggunakan|melalui|via|pakai|dengan|oleh|senilai|telah|of)\b|\s+(?:rp|idr)(?=\.?\s*\d)|\.(?:\s|$)|$)',
      ),
      RegExp(
        r'\bqris\s+(?!rp\b|idr\b|[0-9.,]+\b)([a-zA-Z0-9\s\.\-_&]+?)(?=\s+(?:sebesar|berhasil|sukses|pada|via|pakai|menggunakan|melalui|telah)\b|\s+(?:rp|idr)(?=\.?\s*\d)|\.(?:\s|$)|$)',
      ),
    ];

    for (final pattern in merchantPatterns) {
      for (final match in pattern.allMatches(text)) {
        final raw = match.group(1) ?? '';
        final name = _sanitizeMerchantCandidate(raw);
        if (name.length > 2 && name.length < 35) {
          return _capitalize(name);
        }
      }
    }

    return "Pengeluaran $source";
  }

  static String _sanitizeMerchantCandidate(String raw) {
    var name = raw.replaceAll(RegExp(r"""^[\s:'"]+|[\s:'"]+$"""), '');
    name = name.replaceAll(
      RegExp(r'^(?:merchant|qris|pt|cv|toko|outlet)\s+', caseSensitive: false),
      '',
    );
    name = name
        .replaceFirst(
          RegExp(r'\s*(?:rp|idr)\.?\s*[0-9.,]+\s*$', caseSensitive: false),
          '',
        )
        .trim();
    if (name.isEmpty) return '';
    if (RegExp(r'^(?:rp|idr)\.?\s*[0-9.,\s]+$', caseSensitive: false)
            .hasMatch(name) ||
        RegExp(r'^[0-9.,\s]+$').hasMatch(name)) {
      return '';
    }
    return name;
  }

  /// Prediksi kategori pintar berbasis kata kunci lokal
  static String _predictCategory(String merchant, String fullText, bool isIncome) {
    if (isIncome) return 'Gaji';

    final text = "$merchant $fullText".toLowerCase();

    if (_containsAny(text, [
      'kopi', 'coffee', 'makan', 'resto', 'cafe', 'food', 'bakso', 'mie',
      'burger', 'pizza', 'ayam', 'teh', 'boba', 'kenangan', 'gofood',
      'shopeefood', 'grabfood', 'fore', 'janji jiwa', 'tomoro', 'mixue',
      'solaria', 'kfc', 'mcd', 'hokben', 'chatime', 'warteg', 'sate', 'bakmi',
    ])) {
      return 'Makanan';
    }

    if (_containsAny(text, [
      'goride', 'gocar', 'grab', 'gojek', 'maxim', 'krl', 'mrt', 'lrt', 'kereta',
      'kai', 'pertamina', 'spbu', 'shell', 'bensin', 'tol', 'parkir', 'bluebird',
    ])) {
      return 'Transportasi';
    }

    if (_containsAny(text, [
      'indomaret', 'alfamart', 'alfamidi', 'lawson', 'familymart', 'circle k',
      'minimarket', 'superindo', 'hypermart', 'lottemart', 'ranch market',
      'tokopedia', 'shopee', 'lazada', 'blibli', 'belanja', 'uniqlo', 'zara', 'h&m',
    ])) {
      return 'Belanja';
    }

    if (_containsAny(text, [
      'pln', 'listrik', 'pdam', 'air', 'indihome', 'biznet', 'wifi',
      'pulsa', 'telkomsel', 'xl', 'indosat', 'bpjs', 'tagihan', 'pbb',
    ])) {
      return 'Tagihan';
    }

    if (_containsAny(text, [
      'cinema', 'xxi', 'cgv', 'bioskop', 'netflix', 'spotify', 'youtube',
      'steam', 'playstation', 'game', 'tiket', 'konser',
    ])) {
      return 'Hiburan';
    }

    if (_containsAny(text, [
      'apotek', 'kimia farma', 'k24', 'dokter', 'rumah sakit', 'klinik', 'obat',
    ])) {
      return 'Kesehatan';
    }

    if (_containsAny(text, [
      'bibit', 'bareksa', 'ajaib', 'stockbit', 'pluang', 'reksadana', 'saham',
    ])) {
      return 'Investasi';
    }

    return 'Lainnya';
  }

  static bool _containsAny(String source, List<String> keywords) {
    for (final k in keywords) {
      if (source.contains(k)) return true;
    }
    return false;
  }

  static String _capitalize(String input) {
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
      'BTN',
      'BSI',
      'CIMB',
      'OVO',
      'DANA',
      'PLN',
      'PDAM',
      'BPJS',
      'K24',
      'MRDIY',
      'ACE',
    };
    const preserveBrandCase = {
      'goride': 'GoRide',
      'gocar': 'GoCar',
      'gofood': 'GoFood',
      'gopay': 'GoPay',
      'shopeepay': 'ShopeePay',
      'spay': 'SPay',
      'seabank': 'SeaBank',
      'linkaja': 'LinkAja',
      'indomaret': 'Indomaret',
      'alfamart': 'Alfamart',
      'alfamidi': 'Alfamidi',
      'hokben': 'HokBen',
    };
    final collapsed = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.isEmpty) return collapsed;
    return collapsed.split(' ').map((word) {
      final clean = word.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      final lower = clean.toLowerCase();
      if (preserveBrandCase.containsKey(lower)) {
        return preserveBrandCase[lower]!;
      }
      if (keepUpper.contains(clean.toUpperCase())) return word.toUpperCase();
      if (word.length <= 1) return word.toUpperCase();
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }
}
