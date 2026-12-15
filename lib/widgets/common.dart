import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/colors.dart';
import '../core/strings.dart';
import '../state/settings.dart';

/// Short translation helper for widgets.
String Function(String) trOf(WidgetRef ref) {
  final l = ref.watch(langProvider);
  return (k) => tr(k, l);
}

class SamaCard extends StatelessWidget {
  const SamaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = const Color(0xED081E13),
  });
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: SamaColors.line),
      borderRadius: BorderRadius.circular(20),
      boxShadow: samaCardShadow,
    ),
    // A transparent Material gives ListTile/ExpansionTile their own ink surface above the coloured box.
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.height = 80});
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
    decoration: BoxDecoration(
      color: SamaColors.line,
      borderRadius: BorderRadius.circular(18),
    ),
  );
}
