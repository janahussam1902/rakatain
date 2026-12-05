import 'package:flutter/material.dart';
import 'package:rakatain/core/theme/app_colors.dart';
import 'package:rakatain/core/theme/ui_scale.dart';

/// The badge that introduces a feature: a thin line icon in warm gold inside
/// a soft paper disc with a hairline gold ring, the way printed mushafs frame
/// their ornaments. Controls keep plain icons; only feature entries use this.
class FeatureArt extends StatelessWidget {
  const FeatureArt(this.icon, {this.size = 15, this.color, this.breathe = false, super.key});

  final IconData icon;

  /// The line-icon size this replaces; the disc is twice that, the glyph a bit smaller.
  final double size;
  final Color? color;
  final bool breathe;

  @override
  Widget build(BuildContext context) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final disc = size.u * 2;
    final badge = Container(
      width: disc,
      height: disc,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.9,
          colors:
              night
                  ? const [AppColors.nightSurface, AppColors.night]
                  : const [AppColors.card, AppColors.goldSoft],
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: night ? 0.45 : 0.55), width: 0.8),
      ),
      child: Icon(icon, size: size.u * 0.9, color: color ?? (night ? AppColors.goldLight : AppColors.gold)),
    );
    return breathe ? Breathing(depth: 0.025, child: badge) : badge;
  }
}

/// Grows and settles by a few percent every few seconds, like a slow breath.
/// Stays still when the system asks for reduced motion.
class Breathing extends StatefulWidget {
  const Breathing({required this.child, this.depth = 0.04, super.key});

  final Widget child;
  final double depth;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(seconds: 5));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1 + widget.depth).animate(CurvedAnimation(parent: _breath, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// A faint lattice of eight-pointed stars, the khatam of Islamic geometry,
/// laid under a surface as texture. Drawn once and cached by the raster cache.
class StarLattice extends StatelessWidget {
  const StarLattice({required this.color, this.cell = 34, super.key});

  final Color color;
  final double cell;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: _StarLatticePainter(color, cell.u), size: Size.infinite)),
  );
}

class _StarLatticePainter extends CustomPainter {
  _StarLatticePainter(this.color, this.cell);

  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
    final r = cell * 0.32;
    final square = Path()..addRect(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2));
    final star =
        Path()
          ..addPath(square, Offset.zero)
          ..addPath(square.transform((Matrix4.identity()..rotateZ(0.7853981634)).storage), Offset.zero);
    for (var y = 0.0; y < size.height + cell; y += cell) {
      final shift = ((y / cell).round().isOdd) ? cell / 2 : 0.0;
      for (var x = -cell; x < size.width + cell; x += cell) {
        canvas.drawPath(star.shift(Offset(x + shift, y)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarLatticePainter old) => old.color != color || old.cell != cell;
}
