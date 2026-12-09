import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';

class AuthPageFrame extends StatelessWidget {
  final Widget form;
  final String headline;
  final String subtitle;

  const AuthPageFrame({
    super.key,
    required this.form,
    this.headline = 'WorkPulse',
    this.subtitle =
        'Goals, tasks, and performance — managed in one secure workspace.',
  });

  static const _deep = Color(0xFF0F2E1C);
  static const _mid = Color(0xFF1A4D2E);
  static const _leaf = Color(0xFF2C6737);

  @override
  Widget build(BuildContext context) {
    if (!AppLayout.isDesktop(context)) {
      return ColoredBox(
        color: _leaf,
        child: SafeArea(child: form),
      );
    }

    return ColoredBox(
      color: const Color(0xFFF3F6F4),
      child: Row(
        children: [
          Expanded(flex: 5, child: _brandPanel()),
          Expanded(
            flex: 4,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 48,
                    vertical: 48,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 96,
                      maxWidth: 420,
                    ),
                    child: Center(child: form),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _brandPanel() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(-24 * (1 - value), 0),
            child: child,
          ),
        );
      },
      child: SizedBox.expand(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_deep, _mid, _leaf],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -80,
                right: -60,
                child: _orb(220, Colors.white.withValues(alpha: 0.06)),
              ),
              Positioned(
                bottom: -40,
                left: -50,
                child: _orb(180, Colors.white.withValues(alpha: 0.05)),
              ),
              Positioned(
                top: 120,
                left: 80,
                child: _orb(
                  90,
                  const Color(0xFF86EFAC).withValues(alpha: 0.12),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: _GridPainter()),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(56, 48, 56, 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Image.asset(
                                'assets/flower.png',
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(
                                  Icons.eco_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            headline,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) {
                          return Opacity(
                            opacity: value,
                            child: Transform.translate(
                              offset: Offset(0, 18 * (1 - value)),
                              child: child,
                            ),
                          );
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              headline,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.95),
                                fontSize: 56,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                                letterSpacing: -1.8,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: 420),
                              child: Text(
                                subtitle,
                                style: TextStyle(
                                  color:
                                      Colors.white.withValues(alpha: 0.78),
                                  fontSize: 17,
                                  height: 1.55,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                            const SizedBox(height: 36),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: const [
                                _FeatureChip(label: 'Goals'),
                                _FeatureChip(label: 'Tasks'),
                                _FeatureChip(label: 'Productivity'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Poornasree Equipments',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final String label;
  const _FeatureChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.9),
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;

    const step = 48.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
