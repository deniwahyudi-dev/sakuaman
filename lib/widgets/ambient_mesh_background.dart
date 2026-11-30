import 'package:flutter/material.dart';
import '../services/promotion_manager.dart';

/// Dynamic Ambient Breathing Mesh Orbs
///
/// Paints vibrant, multi-layered glowing light pools in the background.
/// These colors provide rich visual data for Liquid Glass lenses to refract,
/// distort, and disperse with prismatic chromatic aberration!
class AmbientMeshBackground extends StatefulWidget {
  final bool isDark;
  final Widget child;
  final bool paused;

  const AmbientMeshBackground({
    super.key,
    required this.isDark,
    required this.child,
    this.paused = false,
  });

  @override
  State<AmbientMeshBackground> createState() => _AmbientMeshBackgroundState();
}

class _AmbientMeshBackgroundState extends State<AmbientMeshBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _meshController;

  bool get _shouldPause =>
      widget.paused ||
      (ProMotionManager.instance.isIdle.value &&
          ProMotionManager.instance.isEngineEnabled.value);

  @override
  void initState() {
    super.initState();
    _meshController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    _syncMeshAnimation();

    ProMotionManager.instance.isIdle.addListener(_handleProMotionIdleChange);
  }

  @override
  void didUpdateWidget(covariant AmbientMeshBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) {
      _syncMeshAnimation();
    }
  }

  void _handleProMotionIdleChange() {
    if (!mounted) return;
    _syncMeshAnimation();
  }

  void _syncMeshAnimation() {
    if (_shouldPause) {
      if (_meshController.isAnimating) {
        _meshController.stop(canceled: false);
      }
    } else {
      if (!_meshController.isAnimating) {
        _meshController.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    ProMotionManager.instance.isIdle.removeListener(_handleProMotionIdleChange);
    _meshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isDark
        ? const Color(0xFF03050D)
        : const Color(0xFFF6F8FC);

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Color Base
          Container(color: bgColor),

          // Animated Ambient Mesh Orbs
          AnimatedBuilder(
            animation: _meshController,
            builder: (context, _) {
              final t = _meshController.value;

              if (widget.isDark) {
                // Apple iOS 26 Midnight Nebula: dasar gelap mendalam dengan kolam cahaya
                // Sapphire, Indigo, & Violet yang cukup bercahaya agar Liquid Glass benar-benar membiaskan warna.
                return Stack(
                  children: [
                    Positioned(
                      top: -70 + (t * 18),
                      right: -50 + (t * 12),
                      child: Container(
                        width: 380,
                        height: 380,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF0A84FF).withValues(alpha: 0.30),
                              const Color(0xFF1D4ED8).withValues(alpha: 0.11),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.52, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 230 - (t * 14),
                      left: -80,
                      child: Container(
                        width: 340,
                        height: 340,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF5E5CE6).withValues(alpha: 0.25),
                              const Color(0xFF3730A3).withValues(alpha: 0.09),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -60 + (t * 12),
                      right: -20,
                      left: -20,
                      child: Center(
                        child: Container(
                          width: 380,
                          height: 260,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFF7C3AED).withValues(alpha: 0.22),
                                const Color(0xFF0E7490).withValues(alpha: 0.10),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.52, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              } else {
                // Light Mode: Soft Studio Glow Orbs (Native GPU Radial Gradient Glow)
                return Stack(
                  children: [
                    Positioned(
                      top: -60 + (t * 20),
                      right: -40 + (t * 10),
                      child: Container(
                        width: 340,
                        height: 340,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF007AFF).withValues(alpha: 0.15),
                              const Color(0xFF007AFF).withValues(alpha: 0.05),
                              const Color(0xFF007AFF).withValues(alpha: 0.0),
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 240 - (t * 15),
                      left: -60 + (t * 15),
                      child: Container(
                        width: 310,
                        height: 310,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF5856D6).withValues(alpha: 0.12),
                              const Color(0xFF5856D6).withValues(alpha: 0.04),
                              const Color(0xFF5856D6).withValues(alpha: 0.0),
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 100 + (t * 10),
                      right: -30,
                      child: Container(
                        width: 290,
                        height: 290,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF00C4FF).withValues(alpha: 0.12),
                              const Color(0xFF00C4FF).withValues(alpha: 0.04),
                              const Color(0xFF00C4FF).withValues(alpha: 0.0),
                            ],
                            stops: const [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }
            },
          ),

          // Main Screen Foreground Content
          widget.child,
        ],
      ),
    );
  }
}
