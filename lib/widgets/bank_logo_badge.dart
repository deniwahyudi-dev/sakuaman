import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Preset Bank & E-Wallet Logo Badge
/// Menampilkan logo otentik & ikonik perbankan Indonesia (BCA, BRI, Mandiri, DANA, GoPay, dll)
/// 100% Vector Native Flutter — Tanpa ketergantungan aset gambar luar, tajam di semua DPI, 144Hz smooth.
class BankLogoBadge extends StatelessWidget {
  final String bankKey;
  final String? name;
  final Color? color;
  final double size;
  final double? borderRadius;
  final bool showShadow;

  const BankLogoBadge({
    super.key,
    required this.bankKey,
    this.name,
    this.color,
    this.size = 38,
    this.borderRadius,
    this.showShadow = false,
  });

  _BankType get _type {
    final k = bankKey.toLowerCase().trim();
    final n = (name ?? '').toLowerCase().trim();

    if (k.contains('bca') || n.contains('bca') || n.contains('central asia')) {
      if (k.contains('blu') || n.contains('blu')) return _BankType.blu;
      return _BankType.bca;
    }
    if (k.contains('dana') || n.contains('dana')) return _BankType.dana;
    if (k.contains('bri') || n.contains('bri') || n.contains('rakyat indonesia')) return _BankType.bri;
    if (k.contains('mandiri') || n.contains('mandiri')) return _BankType.mandiri;
    if (k.contains('bni') || n.contains('bni') || n.contains('negara indonesia')) return _BankType.bni;
    if (k.contains('gopay') || n.contains('gopay') || n.contains('gojek')) return _BankType.gopay;
    if (k.contains('ovo') || n.contains('ovo')) return _BankType.ovo;
    if (k.contains('shopee') || n.contains('shopee')) return _BankType.shopeepay;
    if (k.contains('jago') || n.contains('jago')) return _BankType.jago;
    if (k.contains('seabank') || n.contains('seabank')) return _BankType.seabank;
    if (k.contains('jenius') || n.contains('jenius')) return _BankType.jenius;
    if (k.contains('bsi') || n.contains('bsi') || n.contains('syariah indonesia')) return _BankType.bsi;
    if (k.contains('cimb') || n.contains('cimb') || n.contains('niaga')) return _BankType.cimb;
    if (k.contains('permata') || n.contains('permata')) return _BankType.permata;
    if (k.contains('danamon') || n.contains('danamon')) return _BankType.danamon;
    if (k.contains('btn') || n.contains('btn')) return _BankType.btn;
    if (k.contains('cash') || k.contains('tunai') || n.contains('cash') || n.contains('tunai') || n.contains('dompet')) return _BankType.cash;

    return _BankType.generic;
  }

  Color _getBrandColor(_BankType type) {
    if (color != null) return color!;
    switch (type) {
      case _BankType.bca:
        return const Color(0xFF005BAC);
      case _BankType.dana:
        return const Color(0xFF118EEA);
      case _BankType.bri:
        return const Color(0xFF00529C);
      case _BankType.mandiri:
        return const Color(0xFF0A3977);
      case _BankType.bni:
        return const Color(0xFFF15A24);
      case _BankType.gopay:
        return const Color(0xFF00AED6);
      case _BankType.ovo:
        return const Color(0xFF4C3494);
      case _BankType.shopeepay:
        return const Color(0xFFEE4D2D);
      case _BankType.jago:
        return const Color(0xFFFFC72C);
      case _BankType.seabank:
        return const Color(0xFFFF5C26);
      case _BankType.blu:
        return const Color(0xFF00E5FF);
      case _BankType.jenius:
        return const Color(0xFF0096D6);
      case _BankType.bsi:
        return const Color(0xFF00A39D);
      case _BankType.cimb:
        return const Color(0xFFED1C24);
      case _BankType.permata:
        return const Color(0xFF008272);
      case _BankType.danamon:
        return const Color(0xFFE35205);
      case _BankType.btn:
        return const Color(0xFF003B70);
      case _BankType.cash:
        return const Color(0xFF34C759);
      case _BankType.generic:
        return const Color(0xFF5856D6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = _type;
    final brandColor = _getBrandColor(type);
    final radius = borderRadius ?? (size * 0.28);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: brandColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 0.8,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: brandColor.withValues(alpha: 0.35),
                  blurRadius: size * 0.3,
                  offset: Offset(0, size * 0.1),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: _buildLogoContent(type, size),
      ),
    );
  }

  Widget _buildLogoContent(_BankType type, double s) {
    switch (type) {
      // ── 1. BCA (Bank Central Asia) ──
      case _BankType.bca:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s * 0.08),
            child: Text(
              'BCA',
              style: TextStyle(
                color: Colors.white,
                fontSize: s * 0.38,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
          ),
        );

      // ── 2. DANA ──
      case _BankType.dana:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s * 0.08),
            child: Text(
              'DANA',
              style: TextStyle(
                color: Colors.white,
                fontSize: s * 0.31,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
        );

      // ── 3. BRI (Bank Rakyat Indonesia) ──
      case _BankType.bri:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'BRI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: s * 0.36,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
              ),
              SizedBox(width: s * 0.05),
              Container(
                width: s * 0.08,
                height: s * 0.28,
                decoration: BoxDecoration(
                  color: const Color(0xFFF58220), // Aksen oranye khas BRI
                  borderRadius: BorderRadius.circular(s * 0.03),
                ),
              ),
            ],
          ),
        );

      // ── 4. MANDIRI ──
      case _BankType.mandiri:
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              bottom: s * 0.16,
              child: CustomPaint(
                size: Size(s * 0.60, s * 0.18),
                painter: _MandiriWavePainter(),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'mandırı',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: s * 0.26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ],
        );

      // ── 5. BNI ──
      case _BankType.bni:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'BNI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: s * 0.36,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(width: s * 0.04),
              Transform.rotate(
                angle: 0.28,
                child: Container(
                  width: s * 0.08,
                  height: s * 0.30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF005E5D), // Aksen teal khas BNI
                    borderRadius: BorderRadius.circular(s * 0.02),
                  ),
                ),
              ),
            ],
          ),
        );

      // ── 6. GOPAY ──
      case _BankType.gopay:
        return CustomPaint(
          size: Size(s * 0.52, s * 0.52),
          painter: _GoPayRingPainter(),
        );

      // ── 7. OVO ──
      case _BankType.ovo:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'ovo',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.36,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
        );

      // ── 8. SHOPEEPAY ──
      case _BankType.shopeepay:
        return Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              CupertinoIcons.bag_fill,
              color: Colors.white,
              size: s * 0.50,
            ),
            Padding(
              padding: EdgeInsets.only(top: s * 0.06),
              child: Text(
                'S',
                style: TextStyle(
                  color: const Color(0xFFEE4D2D),
                  fontSize: s * 0.22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );

      // ── 9. BANK JAGO ──
      case _BankType.jago:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'jago',
            style: TextStyle(
              color: const Color(0xFF18181B), // Warna hitam arang khas Jago
              fontSize: s * 0.34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
        );

      // ── 10. SEABANK ──
      case _BankType.seabank:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Sea',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
        );

      // ── 11. BLU BY BCA ──
      case _BankType.blu:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'blu',
            style: TextStyle(
              color: const Color(0xFF002B66),
              fontSize: s * 0.36,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
        );

      // ── 12. JENIUS ──
      case _BankType.jenius:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'jenius',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.26,
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              letterSpacing: -0.4,
            ),
          ),
        );

      // ── 13. BSI (Bank Syariah Indonesia) ──
      case _BankType.bsi:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BSI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: s * 0.34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              Container(
                width: s * 0.10,
                height: s * 0.10,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1B434), // Aksen bintang emas BSI
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        );

      // ── 14. CIMB NIAGA ──
      case _BankType.cimb:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'CIMB',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.27,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
        );

      // ── 15. PERMATA ──
      case _BankType.permata:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Permata',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        );

      // ── 16. DANAMON ──
      case _BankType.danamon:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Danamon',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        );

      // ── 17. BTN ──
      case _BankType.btn:
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'BTN',
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.35,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.2,
            ),
          ),
        );

      // ── 18. CASH / DOMPET TUNAI ──
      case _BankType.cash:
        return Icon(
          CupertinoIcons.money_dollar,
          color: Colors.white,
          size: s * 0.54,
        );

      // ── FALLBACK UMUM (Inisial 2 Huruf) ──
      case _BankType.generic:
        final initials = _extractInitials(name ?? bankKey);
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            initials,
            style: TextStyle(
              color: Colors.white,
              fontSize: s * 0.38,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        );
    }
  }

  String _extractInitials(String str) {
    final words = str.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'BK';
    if (words.length == 1) {
      return words.first.substring(0, math.min(2, words.first.length)).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
}

enum _BankType {
  bca,
  dana,
  bri,
  mandiri,
  bni,
  gopay,
  ovo,
  shopeepay,
  jago,
  seabank,
  blu,
  jenius,
  bsi,
  cimb,
  permata,
  danamon,
  btn,
  cash,
  generic,
}

/// Custom Vector Painter untuk Cincin "G" GoPay yang Otentik
class _GoPayRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.23;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Lingkaran G GoPay: sudut dari ~65 deg ke ~360 deg
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi * 0.38,
      math.pi * 1.68,
      false,
      ringPaint,
    );

    // Titik pusat putih khas GoPay
    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, strokeWidth * 0.65, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom Vector Painter untuk Gelombang Emas Ikonik Bank Mandiri
class _MandiriWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFDB813) // Golden yellow khas Mandiri
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.40
      ..strokeCap = StrokeCap.round;

    final path = Path();
    path.moveTo(0, size.height * 0.85);
    path.quadraticBezierTo(
      size.width * 0.45,
      size.height * 0.05,
      size.width,
      size.height * 0.75,
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
