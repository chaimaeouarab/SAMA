import 'package:flutter/material.dart';

import '../core/colors.dart';

class Illustration extends StatelessWidget {
  const Illustration(this.nom, {super.key, this.taille = 64});
  final String nom;
  final double taille;

  @override
  Widget build(BuildContext context) => Icon(
    switch (nom) {
      'rain' => Icons.grain,
      'spray' => Icons.layers_outlined,
      'harvest' => Icons.shopping_basket_outlined,
      'warning' => Icons.warning_amber,
      'water-drop' || 'watering-can' => Icons.water_drop_outlined,
      'calendar' => Icons.calendar_today_outlined,
      'ai-sprout' => Icons.auto_awesome_outlined,
      'wheat' || 'barley' => Icons.grass_outlined,
      _ => Icons.spa_outlined,
    },
    color: SamaColors.green,
    size: taille.clamp(22, 38).toDouble(),
  );
}

class Salutation extends StatelessWidget {
  const Salutation(this.nom, {super.key});
  final String nom;
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Semantics(
        header: true,
        child: Text.rich(
          TextSpan(
            text: rtl ? 'سلام ' : 'Salam, ',
            children: [
              TextSpan(
                text: rtl ? '\u2068$nom\u2069' : nom,
                style: TextStyle(
                  color: const Color(0xffffdb92),
                  fontStyle: rtl ? FontStyle.normal : FontStyle.italic,
                  fontVariations: rtl
                      ? null
                      : const [FontVariation('wght', 450)],
                ),
              ),
            ],
          ),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: (MediaQuery.sizeOf(context).width * .097)
                .clamp(31, 48)
                .toDouble(),
          ),
        ),
      ),
    );
  }
}

class Canopy extends StatelessWidget {
  const Canopy(this.asset, {super.key, required this.child});
  final String asset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: SamaColors.bg),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: asset == 'dew' ? 360 : 490,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(asset),
                duration: Duration(milliseconds: still ? 0 : 4500),
                tween: Tween(begin: still ? 1.0 : 0.0, end: 1.0),
                curve: Curves.easeOutCubic,
                child: Image.asset(
                  'assets/design/v2/$asset.webp',
                  fit: BoxFit.cover,
                  alignment: asset == 'dew'
                      ? const Alignment(0, -.64)
                      : const Alignment(.42, 0),
                  cacheHeight: 980,
                  excludeFromSemantics: true,
                ),
                builder: (context, t, image) => Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform.scale(scale: 1.04 - .04 * t, child: image),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black54,
                            Color.lerp(Colors.black38, Colors.transparent, t)!,
                            SamaColors.bg,
                          ],
                          stops: const [0, .26, 1],
                        ),
                      ),
                    ),
                    if (asset != 'dew') ...[
                      Positioned(
                        top: 104,
                        left: 15,
                        width: 255,
                        height: 90,
                        child: Transform.rotate(
                          angle: -.21,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(150),
                              border: const Border(
                                top: BorderSide(color: Color(0x88ffdb92)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 123 - 40 * t,
                        left: 22 + 60 * t,
                        width: 85,
                        child: Image.asset(
                          'assets/design/v2/satellite.webp',
                          cacheWidth: 200,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
