import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../ui/app_theme.dart';
import '../ui/tokens.dart';

const welcomeImage = AssetImage('assets/images/welcome.webp');

/// Pagina di benvenuto: il logo, cosa fa Riff Teller e un'unica azione.
/// Al primo avvio apre l'app; dopo è raggiungibile dal pulsante "i".
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onStart, this.ctaLabel = 'Inizia ad ascoltare'});
  final VoidCallback onStart;
  final String ctaLabel;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with TickerProviderStateMixin {
  // Leggero zoom lento sullo sfondo ("Ken Burns").
  late final AnimationController _bg = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  // Entrata a cascata dei contenuti.
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(welcomeImage, context);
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final bodyStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted);

    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: DecoratedBox(
        decoration: BoxDecoration(boxShadow: Shadows.glow(AppColors.amber, strength: 0.25, blur: 60)),
        child: const Image(image: welcomeImage, fit: BoxFit.cover, semanticLabel: 'Riff Teller – Stories that Resonate'),
      ),
    );

    final copy = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        _stagger(0.15, Text('Le canzoni che hanno fatto la storia, raccontate.',
            textAlign: wide ? TextAlign.start : TextAlign.center, style: AppText.display(context).copyWith(fontSize: wide ? 40 : 30))),
        const SizedBox(height: Space.m),
        _stagger(0.25, Text(
          'Pochi minuti per scoprire come è nata una canzone, che cosa racconta e perché è diventata leggenda.',
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: bodyStyle,
        )),
        const SizedBox(height: Space.xl),
        // I tre punti allineati tra loro, come un unico blocco.
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _stagger(0.35, const _Feature(icon: Icons.mic_none_rounded, text: 'Racconti narrati da 3 a 5 minuti')),
              _stagger(0.42, const _Feature(icon: Icons.menu_book_rounded, text: 'Il testo si illumina mentre ascolti')),
              _stagger(0.49, const _Feature(icon: Icons.north_east_rounded, text: 'Poi ascolti l’originale sulle piattaforme ufficiali')),
            ],
          ),
        ),
        const SizedBox(height: Space.xl),
        _stagger(0.6, SizedBox(
          width: wide ? 280 : double.infinity,
          child: FilledButton(onPressed: widget.onStart, child: Text(widget.ctaLabel)),
        )),
      ],
    );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Sfondo: la stessa immagine, sfocata e scurita, con zoom lento.
          AnimatedBuilder(
            animation: _bg,
            builder: (context, child) => Transform.scale(scale: 1.1 + _bg.value * 0.06, child: child),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: const Image(image: welcomeImage, fit: BoxFit.cover),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x990E0B08), Color(0xE60E0B08), AppColors.bg],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.xl),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Space.maxContent),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(flex: 6, child: _stagger(0, logo)),
                            const SizedBox(width: Space.xxxl),
                            Expanded(flex: 5, child: copy),
                          ],
                        )
                      : Column(
                          children: [
                            _stagger(0, ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: logo)),
                            const SizedBox(height: Space.xxl),
                            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: copy),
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
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amber.withValues(alpha: 0.12),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
              ),
              child: Icon(icon, size: 18, color: AppColors.amber),
            ),
            const SizedBox(width: Space.s),
            Flexible(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
          ],
        ),
      );
}
