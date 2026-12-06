import 'package:rakatain/core/ui/ui.dart';

/// Calm sky backdrops for the parts of the day, painted offline and bundled.
abstract final class Sky {
  static const dawn = 'assets/sky/dawn.jpg';
  static const morning = 'assets/sky/morning.jpg';
  static const noon = 'assets/sky/noon.jpg';
  static const evening = 'assets/sky/evening.jpg';
  static const night = 'assets/sky/night.jpg';
}

/// A sky photograph with a soft shade along the bottom so white text on it
/// stays readable. [drift] slowly pans the picture for a sense of depth.
class SkyBackdrop extends StatefulWidget {
  const SkyBackdrop({required this.image, required this.child, this.radius = 12, this.drift = false, super.key});

  final String image;
  final Widget child;
  final double radius;
  final bool drift;

  @override
  State<SkyBackdrop> createState() => _SkyBackdropState();
}

class _SkyBackdropState extends State<SkyBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.drift || MediaQuery.disableAnimationsOf(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius.u),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _drift,
              builder: (context, child) => Transform.scale(
                scale: 1.06 + 0.04 * Curves.easeInOut.transform(_drift.value),
                alignment: Alignment(-0.3 + 0.6 * _drift.value, 0),
                child: child,
              ),
              child: Image.asset(widget.image, fit: BoxFit.cover, excludeFromSemantics: true),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x14000000), Color(0x8C0E1418)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// Text style for words set on a sky.
TextStyle onSky(double size, {FontWeight weight = FontWeight.w500, double alpha = 1}) => TextStyle(
  fontSize: size.u,
  fontWeight: weight,
  height: 1.4,
  color: Colors.white.withValues(alpha: alpha),
  shadows: const [Shadow(color: Color(0x66000000), blurRadius: 8)],
);
