import 'package:flutter/material.dart';
import '../../widgets/aurora/aurora_layout.dart';

/// Stable Wrap children retain field/focus identity while column widths change.
class ProfileCard extends StatelessWidget {
  final Widget? child;
  final List<Widget>? children;
  final EdgeInsetsGeometry? padding, margin;
  final CrossAxisAlignment crossAxisAlignment;
  const ProfileCard({
    super.key,
    this.child,
    this.children,
    this.padding,
    this.margin,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: margin ?? EdgeInsets.zero,
    child: Padding(
      padding: padding ?? EdgeInsets.zero,
      child:
          child ??
          AuroraAdaptiveGrid(minWidth: 300, gap: 24, children: children ?? []),
    ),
  );
}
