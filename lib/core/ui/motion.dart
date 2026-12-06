import 'package:flutter/material.dart';

abstract final class Motion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 460);
  static const enter = Curves.easeOutCubic;
}

/// Fades and lifts content in once, staggered by [index] within a list. Runs on
/// the compositor without rebuilding [child], and is skipped entirely when the
/// system asks for reduced motion.
class Reveal extends StatefulWidget {
  const Reveal({required this.child, this.index = 0, super.key});

  final Widget child;
  final int index;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final double _delayed;
  ScrollPosition? _position;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, 8) * 36;
    final total = Motion.medium.inMilliseconds + delay;
    _delayed = delay / total;
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    _fade = CurvedAnimation(parent: _controller, curve: Interval(_delayed, 1, curve: Motion.enter));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start(initial: true));
    }
  }

  /// Items already on screen arrive in a short cascade; the rest wait below
  /// the fold and rise into place as the reader scrolls to them.
  void _start({bool initial = false}) {
    if (!mounted || _controller.isAnimating || _controller.isCompleted) return;
    if (_onScreen()) {
      _detach();
      _controller.forward(from: initial ? 0 : _delayed);
    } else if (_position == null) {
      _position = Scrollable.maybeOf(context)?.position;
      _position?.addListener(_start);
    }
  }

  bool _onScreen() {
    final box = context.findRenderObject();
    final scrollable = Scrollable.maybeOf(context);
    final viewport = scrollable?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox || !box.attached || !viewport.attached) return true;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    return top < viewport.size.height - 6;
  }

  void _detach() {
    _position?.removeListener(_start);
    _position = null;
  }

  @override
  void dispose() {
    _detach();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: AnimatedBuilder(
        animation: _fade,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - _fade.value) * 14),
          child: Transform.scale(scale: 0.985 + 0.015 * _fade.value, child: child),
        ),
      ),
    );
  }
}

/// Press feedback shared by every tappable surface: the surface sinks and
/// tilts toward the finger in perspective, like a real card under a thumb.
class Pressable extends StatefulWidget {
  const Pressable({required this.child, this.onTap, this.semanticLabel, super.key});

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  /// A mouse click is over in a few milliseconds; the pressed look is held at
  /// least this long so every press is seen.
  static const _minimumPress = Duration(milliseconds: 130);

  bool _down = false;
  bool _hover = false;
  Offset _tilt = Offset.zero;
  final _held = Stopwatch();

  void _release() {
    _held.stop();
    final left = _minimumPress - _held.elapsed;
    if (left <= Duration.zero) return _press(null);
    Future.delayed(left, () {
      if (mounted && !_held.isRunning) _press(null);
    });
  }

  void _press(Offset? local) {
    if (widget.onTap == null) return;
    if (local != null) {
      _held
        ..reset()
        ..start();
    }
    final size = context.size;
    var tilt = Offset.zero;
    if (local != null && size != null && size.width > 0 && size.height > 0) {
      // -1..1 from the centre; wide surfaces tilt less so text stays steady.
      final dx = (local.dx / size.width - 0.5) * 2;
      final dy = (local.dy / size.height - 0.5) * 2;
      final reach = (120 / size.width).clamp(0.25, 1.0);
      tilt = Offset(dx * reach, dy * reach);
    }
    setState(() {
      _down = local != null;
      _tilt = tilt;
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: widget.onTap != null,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (d) => _press(d.localPosition),
          onTapUp: (_) => _release(),
          onTapCancel: _release,
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: _down && !still ? _tilt : Offset.zero),
            duration: _down ? Motion.fast : Motion.medium,
            curve: _down ? Curves.easeOut : Curves.easeOutBack,
            child: widget.child,
            builder: (context, tilt, child) {
              final active = widget.onTap != null;
              final depth = _down ? 0.96 : 1.0;
              return AnimatedScale(
                scale: depth,
                duration: Motion.fast,
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  duration: Motion.fast,
                  opacity: !active ? 1 : (_down ? 0.78 : (_hover ? 0.92 : 1)),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateX(tilt.dy * 0.07)
                      ..rotateY(-tilt.dx * 0.07),
                    child: child,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Progress value that animates whenever the data behind it changes.
class AnimatedValue extends StatelessWidget {
  const AnimatedValue({required this.value, required this.builder, super.key});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: Motion.slow,
      curve: Motion.enter,
      builder: (context, v, _) => builder(context, v),
    );
  }
}
