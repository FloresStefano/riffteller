import 'dart:math' as math;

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
const brandBarHeight = 64.0;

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

BoxDecoration _barDecoration(double opacity) => BoxDecoration(color: AppColors.bg.withValues(alpha: opacity));

/// Il microfono del logo, ritagliato in tondo.
const micImage = AssetImage('assets/images/mic.webp');

/// Badge del marchio: più alto della barra, "galleggia" sporgendo sotto.
const micBadgeSize = 88.0;
const _badgeTop = 6.0;

/// Quanto sporge il badge sotto la barra: chi sta sotto lascia questo spazio.
const micBadgeOverhang = _badgeTop + micBadgeSize - brandBarHeight;

/// Il microfono in un medaglione di rame, con bagliore e ombra.
class MicBadge extends StatelessWidget {
  const MicBadge({super.key, this.size = micBadgeSize});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.metal,
          boxShadow: [
            BoxShadow(color: AppColors.amber.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1),
            const BoxShadow(color: Color(0x99000000), blurRadius: 14, offset: Offset(0, 6)),
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.bg),
          padding: const EdgeInsets.all(1.5),
          child: const ClipOval(
            child: Image(image: micImage, fit: BoxFit.cover, semanticLabel: 'Riff Teller'),
          ),
        ),
      );
}

/// Contenuto della barra: badge a sinistra (sporge sotto) e scritta al centro,
/// spostata a destra solo se lo schermo è così stretto da toccare il badge.
class _BarContent extends StatelessWidget {
  const _BarContent({required this.inset, required this.badge, required this.wordOpacity});
  final double inset;
  final double badge; // 0 = nascosto, 1 = pieno
  final double wordOpacity;

  static const _wordHeight = 44.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          const ww = _wordHeight * wordmarkAspect;
          final minLeft = inset + micBadgeSize + Space.s;
          final left = math.max((c.maxWidth - ww) / 2, minLeft);
          final pop = Curves.easeOutBack.transform(badge);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                top: (brandBarHeight - _wordHeight) / 2,
                child: Opacity(opacity: wordOpacity, child: const Wordmark(height: _wordHeight)),
              ),
              if (badge > 0)
                Positioned(
                  left: inset,
                  top: _badgeTop,
                  child: Opacity(
                    opacity: badge,
                    child: Transform.scale(scale: 0.5 + 0.5 * pop, alignment: Alignment.topCenter, child: const MicBadge()),
                  ),
                ),
            ],
          );
        },
      );
}

/// Barra in alto con badge e scritta, fissa durante lo scorrimento (Artisti, Linea del tempo).
class BrandBarDelegate extends SliverPersistentHeaderDelegate {
  const BrandBarDelegate({required this.inset});
  final double inset;

  @override
  double get minExtent => brandBarHeight;
  @override
  double get maxExtent => brandBarHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          DecoratedBox(decoration: _barDecoration(1)),
          _BarContent(inset: inset, badge: 1, wordOpacity: 1),
        ],
      );

  @override
  bool shouldRebuild(BrandBarDelegate old) => old.inset != inset;
}

/// Scorrimento oltre il quale in Scopri compare il badge (la scritta è agganciata).
double logoBadgeThreshold(double logoSize, {double topPadding = Space.xs}) =>
    topPadding + logoSize * (_logoWordTop + _logoWordBottom) / 2 - brandBarHeight / 2;

/// Testata di Scopri: il logo intero che scorre via; quando la sua scritta
/// arriva in cima si "aggancia" alla barra, e compare il badge col microfono.
class LogoHeaderDelegate extends SliverPersistentHeaderDelegate {
  const LogoHeaderDelegate({required this.logoSize, required this.inset, this.topPadding = Space.xs});
  final double logoSize;
  final double inset;
  final double topPadding;

  @override
  double get minExtent => brandBarHeight;
  @override
  double get maxExtent => logoSize + topPadding;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    // La scritta del logo comincia a passare sotto la barra: compare quella della barra.
    final start = topPadding + logoSize * _logoWordTop - brandBarHeight;
    final end = topPadding + logoSize * (_logoWordTop + _logoWordBottom) / 2 - brandBarHeight / 2;
    final t = ((shrinkOffset - start) / (end - start)).clamp(0.0, 1.0);
    // Il badge arriva subito dopo, mentre la testata finisce di agganciarsi.
    final range = maxExtent - minExtent;
    final b = range <= end ? t : ((shrinkOffset - end) / (range - end).clamp(1.0, 60.0)).clamp(0.0, 1.0);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        ClipRect(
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
                child: DecoratedBox(decoration: _barDecoration(t)),
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: brandBarHeight,
          child: IgnorePointer(child: _BarContent(inset: inset, badge: b, wordOpacity: t)),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(LogoHeaderDelegate old) =>
      old.logoSize != logoSize || old.topPadding != topPadding || old.inset != inset;
}
