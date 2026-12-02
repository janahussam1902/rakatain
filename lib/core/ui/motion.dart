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

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, 8) * 36;
    final total = Motion.medium.inMilliseconds + delay;
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    final curve = CurvedAnimation(parent: _controller, curve: Interval(delay / total, 1, curve: Motion.enter));
    _fade = curve;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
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
        builder: (context, child) => Transform.translate(offset: Offset(0, (1 - _fade.value) * 10), child: child),
      ),
    );
  }
}

/// Slight press-down feedback shared by every tappable surface.
class Pressable extends StatefulWidget {
  const Pressable({required this.child, this.onTap, this.semanticLabel, super.key});

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (widget.onTap != null) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.975 : 1,
          duration: Motion.fast,
          curve: Curves.easeOut,
          child: widget.child,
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
