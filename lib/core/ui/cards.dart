import 'package:flutter/material.dart';
import 'package:rakatain/core/theme/app_colors.dart';
import 'package:rakatain/core/theme/app_theme.dart';
import 'package:rakatain/core/theme/ui_scale.dart';
import 'package:rakatain/core/ui/app_icons.dart';
import 'package:rakatain/core/ui/feature_art.dart';
import 'package:rakatain/core/ui/motion.dart';

bool isNight(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

/// Card fill and body text that follow the light or dark theme.
Color surfaceOf(BuildContext context) => isNight(context) ? AppColors.nightSurface : AppColors.card;
Color inkOf(BuildContext context) => isNight(context) ? AppColors.nightInk : AppColors.ink;

class Muted extends StatelessWidget {
  const Muted(this.text, {this.size = 9.4, this.center = false, super.key});

  final String text;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(
      fontSize: size.u,
      height: 1.45,
      color: isNight(context) ? AppColors.nightMuted : AppColors.muted,
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {this.size = 11, this.center = false, super.key});

  final String text;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(
      fontSize: size.u,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: isNight(context) ? AppColors.nightInk : AppColors.ink,
    ),
  );
}

class Body extends StatelessWidget {
  const Body(this.text, {this.size = 10.5, this.center = false, super.key});

  final String text;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(fontSize: size.u, height: 1.5),
  );
}

class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.onTap, this.padding, super.key});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final night = isNight(context);
    final box = Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.symmetric(horizontal: 10.u, vertical: 9.u),
      decoration: BoxDecoration(
        color: night ? AppColors.nightSurface : AppColors.card,
        borderRadius: BorderRadius.circular(12.u),
        // A hairline of warm gold and a soft lift, so cards sit on the page
        // like gilded paper rather than flat boxes.
        border: Border.all(color: night ? AppColors.nightLine : AppColors.goldLight.withValues(alpha: 0.55)),
        boxShadow:
            night
                ? null
                : [BoxShadow(color: AppColors.ink.withValues(alpha: 0.045), blurRadius: 10.u, offset: Offset(0, 3.u))],
      ),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, child: box);
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard({required this.child, this.color, super.key});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(horizontal: 9.u, vertical: 7.u),
    decoration: BoxDecoration(color: color ?? AppColors.sand, borderRadius: BorderRadius.circular(12.u)),
    child: child,
  );
}

/// Single choice row with an animated selected state.
class OptionTile extends StatelessWidget {
  const OptionTile(
    this.label, {
    this.selected = false,
    this.onTap,
    this.sub,
    this.trailing,
    this.multi = false,
    this.quran = false,
    super.key,
  });

  final String label;
  final String? sub;

  /// The label is mushaf text and must be set in the Quran face.
  final bool quran;
  final bool selected;
  final bool multi;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final night = isNight(context);
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: EdgeInsets.symmetric(horizontal: 9.u, vertical: 7.u),
        decoration: BoxDecoration(
          color: selected ? AppColors.sage : (night ? AppColors.nightSurface : AppColors.card),
          borderRadius: BorderRadius.circular(10.u),
          border: Border.all(
            color: selected ? AppColors.pineLight : (night ? AppColors.nightLine : AppColors.line),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    textDirection: quran ? TextDirection.rtl : null,
                    style:
                        quran
                            ? TextStyle(
                              fontFamily: AppFonts.quran,
                              fontSize: 13.u,
                              height: 1.9,
                              color: selected ? AppColors.pine : null,
                            )
                            : TextStyle(
                              fontSize: 10.5.u,
                              height: 1.35,
                              color: selected ? AppColors.pine : null,
                              fontWeight: selected ? FontWeight.w600 : null,
                            ),
                  ),
                  if (sub != null) Muted(sub!),
                ],
              ),
            ),
            SizedBox(width: 6.u),
            trailing ??
                Icon(
                  selected ? Ic.circleCheck : (multi ? Ic.square : Ic.circle),
                  size: 13.u,
                  color: selected ? AppColors.pine : AppColors.muted,
                ),
          ],
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label, {this.selected = false, this.icon, this.onTap, this.size = 9.2, super.key});

  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.pine : AppColors.sandText;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: EdgeInsets.symmetric(horizontal: 8.u, vertical: 3.u),
        decoration: BoxDecoration(
          color: selected ? AppColors.sage : AppColors.sand,
          borderRadius: BorderRadius.circular(15.u),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              if (icon != null)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: 3.u),
                    child: Icon(icon, size: size.u, color: fg),
                  ),
                ),
              TextSpan(text: label),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size.u, color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
        ),
      ),
    );
  }
}

class Segmented extends StatelessWidget {
  const Segmented({required this.items, required this.selected, required this.onChanged, super.key});

  final List<String> items;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsetsDirectional.only(end: 4.u),
              child: Pill(items[i], selected: i == selected, onTap: () => onChanged(i)),
            ),
        ],
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {this.height = 6, super.key});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AnimatedValue(
      value: value.clamp(0.0, 1.0),
      builder:
          (context, v) => ClipRRect(
            borderRadius: BorderRadius.circular(5.u),
            child: LinearProgressIndicator(
              value: v,
              minHeight: height.u,
              backgroundColor: AppColors.line,
              color: AppColors.pineLight,
            ),
          ),
    );
  }
}

class TileGrid extends StatelessWidget {
  const TileGrid({required this.children, this.columns = 2, this.spacing = 5, super.key});

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final gap = spacing.u;
    return Column(
      children: [
        for (var start = 0; start < children.length; start += columns)
          Padding(
            padding: EdgeInsets.only(top: start == 0 ? 0 : gap),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start; i < start + columns; i++) ...[
                    if (i > start) SizedBox(width: gap),
                    Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class DotGrid extends StatelessWidget {
  const DotGrid({
    required this.total,
    required this.done,
    this.columns = 10,
    this.pending = const {},
    super.key,
  });

  final int total;
  final int done;
  final int columns;
  final Set<int> pending;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 3.u,
      crossAxisSpacing: 3.u,
      children: [
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: Motion.medium,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  pending.contains(i)
                      ? AppColors.amberLight
                      : (i < done ? AppColors.pineLight : AppColors.line),
            ),
          ),
      ],
    );
  }
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 3.5.u),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Muted(label, size: 10),
        SizedBox(width: 8.u),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: 10.2.u, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {this.icon = Ic.sprout, super.key});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 16.u, horizontal: 10.u),
    child: Column(
      children: [
        FeatureArt(icon, size: 18),
        SizedBox(height: 8.u),
        Muted(text, size: 10, center: true),
      ],
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 2.u),
    child: Text(text, style: TextStyle(fontSize: 9.6.u, fontWeight: FontWeight.w600, color: AppColors.amber)),
  );
}

class Bubble extends StatelessWidget {
  const Bubble(this.text, {this.mine = false, super.key});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 170.u),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 9.u, vertical: 6.u),
          decoration: BoxDecoration(
            color: mine ? AppColors.pine : AppColors.card,
            border: mine ? null : Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(13.u),
          ),
          child: Text(
            text,
            style: TextStyle(fontSize: 10.5.u, height: 1.45, color: mine ? Colors.white : AppColors.ink),
          ),
        ),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.letter, {this.size = 26, super.key});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.u,
    height: size.u,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: AppColors.sage, shape: BoxShape.circle),
    child: Text(
      letter,
      style: TextStyle(
        fontSize: (size * 0.42).u,
        color: AppColors.pine,
        fontWeight: FontWeight.w700,
        fontFamily: AppFonts.sans,
      ),
    ),
  );
}
