import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/app_theme.dart';
import '../ui/tokens.dart';

/// Immagine del logo: microfono, chitarre incrociate, "Riff Teller – La tua
/// storia, il tuo suono". Usata nella welcome page e nella testata di Scopri.
const heroImage = AssetImage('assets/images/hero.webp');

/// Pagina di benvenuto: il logo a tutta altezza, cosa fa Riff Teller e
/// un'unica azione. Al primo avvio apre l'app; dopo è raggiungibile dal "i".
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onStart, this.ctaLabel = 'Inizia ad ascoltare'});
  final VoidCallback onStart;
  final String ctaLabel;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with TickerProviderStateMixin {
  // Leggero "respiro" dell'immagine e scintille che pulsano.
  late final AnimationController _bg = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(heroImage, context);
    if (Motion.reduced(context)) {
      _in.value = 1;
    } else {
      if (!_bg.isAnimating) _bg.repeat(reverse: true);
      if (_in.value == 0) _in.forward();
    }
  }

  @override
  void dispose() {
    _bg.dispose();
    _in.dispose();
    super.dispose();
  }

  Widget _stagger(double from, Widget child) {
    final a = CurvedAnimation(parent: _in, curve: Interval(from, (from + 0.5).clamp(0, 1), curve: Motion.curve));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a), child: child),
    );
  }

  Widget _image({BoxFit fit = BoxFit.cover, Alignment alignment = Alignment.center}) => AnimatedBuilder(
        animation: _bg,
        builder: (context, child) => Transform.scale(scale: 1.0 + _bg.value * 0.04, child: child),
        child: Image(image: heroImage, fit: fit, alignment: alignment, semanticLabel: 'Riff Teller – La tua storia, il tuo suono'),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final bodyStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted);

    final copy = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _stagger(0.15, Text('Le storie dietro le canzoni famose',
            textAlign: wide ? TextAlign.start : TextAlign.center, style: AppText.display(context).copyWith(fontSize: wide ? 44 : 30))),
        const SizedBox(height: Space.s),
        _stagger(0.25, Text(
          'Pochi minuti per scoprire come è nata una canzone, che cosa racconta e perché è diventata leggenda.',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: bodyStyle,
        )),
        const SizedBox(height: Space.l),
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stagger(0.35, const _Feature(icon: Icons.graphic_eq_rounded, text: 'Racconti narrati da 3 a 5 minuti')),
              _stagger(0.42, const _Feature(icon: Icons.mic_none_rounded, text: 'Artisti, formazioni e momenti chiave')),
              _stagger(0.49, const _Feature(icon: Icons.timeline_rounded, text: 'La storia della musica su una linea del tempo')),
            ],
          ),
        ),
        const SizedBox(height: Space.xl),
        _stagger(0.6, SizedBox(
          width: wide ? 300 : double.infinity,
          child: FilledButton(onPressed: widget.onStart, child: Text(widget.ctaLabel)),
        )),
      ],
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(flex: 5, child: ClipRect(child: _image(alignment: const Alignment(0, 0.3)))),
            Expanded(
              flex: 6,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(center: Alignment(-1, 0.4), radius: 1.2, colors: [Color(0x33FF8A2B), AppColors.bg]),
                ),
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Space.xxxl),
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: copy),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Telefono: l'immagine in alto (microfono, chitarre e logo), il testo sotto.
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: const Image(image: heroImage, fit: BoxFit.cover),
          ),
          const ColoredBox(color: Color(0xB30C0C0E)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Column(
                    children: [
                      SizedBox(
                        height: (c.maxHeight * 0.58).clamp(320.0, 560.0),
                        width: double.infinity,
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (r) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white, Colors.white, Colors.transparent],
                            stops: [0, 0.85, 1],
                          ).createShader(r),
                          child: ClipRect(child: _image(alignment: const Alignment(0, 0.75))),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.xl),
                        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: copy),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs + 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amber.withValues(alpha: 0.12),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
              ),
              child: Icon(icon, size: 17, color: AppColors.amber),
            ),
            const SizedBox(width: Space.s),
            Flexible(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          ],
        ),
      );
}
