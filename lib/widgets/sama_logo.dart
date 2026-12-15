import 'package:flutter/material.dart';

class SamaLogo extends StatelessWidget {
  const SamaLogo({super.key, this.height = 64});
  final double height;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/design/v2/sama.png',
    height: height,
    fit: BoxFit.contain,
    alignment: AlignmentDirectional.centerStart,
    semanticLabel: 'SAMA',
  );
}
