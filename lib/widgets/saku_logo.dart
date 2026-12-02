import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Komponen Logo resmi SakuAman (Sapphire Liquid Glass Pocket "S")
class SakuLogo extends StatelessWidget {
  final double size;
  final bool isDark;

  const SakuLogo({
    super.key,
    this.size = 36,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF007AFF).withValues(alpha: 0.34),
            blurRadius: size * 0.28,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/saku_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF007AFF),
                  Color(0xFF00C6FF),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Icon(
                CupertinoIcons.creditcard_fill,
                color: Colors.white,
                size: size * 0.52,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
