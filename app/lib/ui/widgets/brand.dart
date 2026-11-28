import 'package:flutter/material.dart';

import '../tokens.dart';

/// Logo completo: microfono, chitarre incrociate, scritta e targhetta.
const logoImage = AssetImage('assets/images/logo.webp');

/// Solo la scritta "Riff Teller", su fondo trasparente (larghezza/altezza ≈ 3,56).
const wordmarkImage = AssetImage('assets/images/wordmark.webp');
const wordmarkAspect = 1200 / 337;

/// Dove sta la scritta dentro [logoImage], in frazioni dell'altezza.
const _logoWordTop = 0.67;
const _logoWordBottom = 0.87;

/// Altezza della barra con la scritta, uguale in tutte le pagine.
const brandBarHeight = 60.0;

/// La scritta del marchio, da usare al posto di un testo "Riff Teller".
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.height = 36});
  final double height;

  @override
  Widget build(BuildContext context) => Image(
        image: wordmarkImage,
        height: height,
        width: height * wordmarkAspect,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Riff Teller',
      );
}

/// Il logo intero, con i bordi che sfumano nel fondo dell'app.
class LogoImage extends StatelessWidget {
  const LogoImage({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
            stops: [0, 0.06, 0.94, 1],
          ).createShader(r),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
              stops: [0, 0.05, 0.95, 1],
            ).createShader(r),
            // Gli angoli sfumano: il quadrato dell'immagine non si vede.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const RadialGradient(
                radius: 0.72,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.84, 1],
              ).createShader(r),
              child: const Image(
                image: logoImage,
                fit: BoxFit.contain,
                semanticLabel: 'Riff Teller – La tua storia, il tuo suono',
              ),
            ),
          ),
        ),
      );
}

BoxDecoration _barDecoration(double opacity, bool border) => BoxDecoration(
      color: AppColors.bg.withValues(alpha: opacity),
      border: Border(
        bottom: BorderSide(color: border ? AppColors.outline.withValues(alpha: opacity) : Colors.transparent),
      ),
    );

/// Barra in alto con la scritta, fissa durante lo scorrimento (Artisti, Linea del tempo).
class BrandBarDelegate extends SliverPersistentHeaderDelegate {
  const BrandBarDelegate();

  @override
  double get minExtent => brandBarHeight;
  @override
  double get maxExtent => brandBarHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        decoration: _barDecoration(1, overlapsContent || shrinkOffset > 0),
        alignment: Alignment.center,
        child: const Wordmark(),
      );

  @override
  bool shouldRebuild(BrandBarDelegate old) => false;
}

/// Testata di Scopri: il logo intero che scorre via; quando la sua scritta
/// arriva in cima si "aggancia" alla barra e resta lì.
class LogoHeaderDelegate extends SliverPersistentHeaderDelegate {
  const LogoHeaderDelegate({required this.logoSize, this.topPadding = Space.xs});
  final double logoSize;
  final double topPadding;

  @override
  double get minExtent => brandBarHeight;
  @override
  double get maxExtent => logoSize + topPadding;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    // La scritta del logo comincia a passare sotto la barra → compare quella della barra.
    final start = topPadding + logoSize * _logoWordTop - brandBarHeight;
    final end = topPadding + logoSize * (_logoWordTop + _logoWordBottom) / 2 - brandBarHeight / 2;
    final t = ((shrinkOffset - start) / (end - start)).clamp(0.0, 1.0);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Bagliore del fuoco dietro il logo.
          Positioned(
            top: topPadding - shrinkOffset,
            left: 0,
            right: 0,
            height: logoSize,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(radius: 0.6, colors: [Color(0x26FF8A2B), Color(0x000C0C0E)]),
              ),
            ),
          ),
          Positioned(
            top: topPadding - shrinkOffset,
            left: 0,
            right: 0,
            height: logoSize,
            child: Center(child: LogoImage(size: logoSize)),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: brandBarHeight,
            child: IgnorePointer(
              child: Container(
                decoration: _barDecoration(t, t >= 1),
                alignment: Alignment.center,
                child: Opacity(opacity: t, child: const Wordmark()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(LogoHeaderDelegate old) => old.logoSize != logoSize || old.topPadding != topPadding;
}
