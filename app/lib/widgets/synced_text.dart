import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../api/models.dart';
import '../ui/app_theme.dart';
import '../ui/tokens.dart';

/// Testo sincronizzato con l'audio, impaginato come la pagina di un libro.
/// - la frase in lettura è in crema, quelle passate attenuate, le future più tenui;
/// - la parola in lettura è evidenziata in ambra;
/// - segue l'audio scorrendo da solo; se l'utente scorre a mano smette di
///   seguirlo e compare "Torna al punto di lettura";
/// - toccando una frase l'audio salta lì.
/// Il testo non è selezionabile né copiabile.
class SyncedText extends StatefulWidget {
  const SyncedText({
    super.key,
    required this.text,
    required this.timing,
    required this.position,
    required this.onSeek,
    this.active = true,
    this.padding = EdgeInsets.zero,
    this.footer,
    this.labels = const {},
  });

  final String text;
  final Timing timing;
  final ValueNotifier<Duration> position;
  final ValueChanged<Duration> onSeek;
  final bool active;
  final EdgeInsets padding;

  /// Contenuto sotto il testo narrato (es. le fonti), non sincronizzato con la voce.
  final Widget? footer;

  /// Etichette sopra alcune frasi (indice della frase → widget), es. chi parla nelle interviste.
  final Map<int, Widget> labels;

  @override
  State<SyncedText> createState() => _SyncedTextState();
}

class _SyncedTextState extends State<SyncedText> {
  final _scroll = ScrollController();
  late List<GlobalKey> _keys;
  int _sentence = -1;
  int _word = -1;
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.timing.sentences.length, (_) => GlobalKey());
    widget.position.addListener(_onPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onPosition(initial: true));
  }

  @override
  void didUpdateWidget(SyncedText old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      old.position.removeListener(_onPosition);
      widget.position.addListener(_onPosition);
    }
    if (old.timing != widget.timing) {
      _keys = List.generate(widget.timing.sentences.length, (_) => GlobalKey());
    }
    if (!old.active && widget.active) _onPosition(initial: true);
  }

  @override
  void dispose() {
    widget.position.removeListener(_onPosition);
    _scroll.dispose();
    super.dispose();
  }

  void _onPosition({bool initial = false}) {
    if (!mounted) return;
    final ms = widget.position.value.inMilliseconds;
    final s = widget.active ? Timing.indexAt(widget.timing.sentences, ms) : -1;
    final w = widget.active ? Timing.indexAt(widget.timing.words, ms) : -1;
    if (s == _sentence && w == _word && !initial) return;
    final changed = s != _sentence;
    setState(() {
      _sentence = s;
      _word = w;
    });
    if ((changed || initial) && s >= 0 && _follow) _scrollTo(s, jump: initial);
  }

  void _scrollTo(int i, {bool jump = false}) {
    final ctx = _keys[i].currentContext;
    if (ctx == null) return;
    final reduced = Motion.reduced(context);
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.28,
      duration: jump || reduced ? Duration.zero : const Duration(milliseconds: 500),
      curve: Motion.curve,
    );
  }

  void _resume() {
    setState(() => _follow = true);
    if (_sentence >= 0) _scrollTo(_sentence);
  }

  @override
  Widget build(BuildContext context) {
    final sentences = widget.timing.sentences;
    final base = AppText.reading(context);
    final showResume = !_follow && widget.active && _sentence >= 0;

    return Stack(
      children: [
        NotificationListener<UserScrollNotification>(
          onNotification: (n) {
            if (n.direction != ScrollDirection.idle && _follow) setState(() => _follow = false);
            return false;
          },
          child: ShaderMask(
            // dissolvenza in alto e in basso, come una pagina che scorre
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
              stops: [0, 0.05, 0.88, 1],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: widget.padding.copyWith(top: widget.padding.top + Space.xl, bottom: widget.padding.bottom + 200),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Space.maxReading),
                  child: SelectionContainer.disabled(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < sentences.length; i++) ...[
                          if (i > 0 && _paragraphBreak(sentences[i - 1], sentences[i])) const SizedBox(height: Space.l),
                          ?widget.labels[i],
                          _sentenceWidget(i, sentences[i], base),
                        ],
                        ?widget.footer,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: Space.l,
          child: Center(
            child: AnimatedSlide(
              offset: showResume ? Offset.zero : const Offset(0, 1.5),
              duration: Motion.medium,
              curve: Motion.curve,
              child: AnimatedOpacity(
                opacity: showResume ? 1 : 0,
                duration: Motion.medium,
                child: IgnorePointer(
                  ignoring: !showResume,
                  child: FilledButton.icon(
                    onPressed: _resume,
                    icon: const Icon(Icons.my_location_rounded, size: 18),
                    label: const Text('Torna al punto di lettura'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  bool _paragraphBreak(TimedSentence a, TimedSentence b) => widget.text.substring(a.c1, b.c0).contains('\n');

  Widget _sentenceWidget(int i, TimedSentence s, TextStyle base) {
    final isCurrent = widget.active && i == _sentence;
    final isPast = widget.active && i < _sentence;
    final color = isCurrent ? AppColors.text : (isPast ? AppColors.textMuted : AppColors.textFaint);

    final spans = <InlineSpan>[];
    if (isCurrent) {
      for (var w = s.w0; w <= s.w1; w++) {
        final word = widget.timing.words[w];
        if (w > s.w0) spans.add(TextSpan(text: widget.text.substring(widget.timing.words[w - 1].c1, word.c0)));
        final reading = w == _word;
        spans.add(TextSpan(
          text: widget.text.substring(word.c0, word.c1),
          style: reading
              ? TextStyle(color: AppColors.goldSoft, backgroundColor: AppColors.amber.withValues(alpha: 0.16))
              : null,
        ));
      }
    } else {
      spans.add(TextSpan(text: widget.text.substring(s.c0, s.c1)));
    }

    return Padding(
      key: _keys[i],
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.chip),
          onTap: () {
            setState(() => _follow = true);
            widget.onSeek(Duration(milliseconds: s.start));
          },
          child: AnimatedDefaultTextStyle(
            duration: Motion.medium,
            style: base.copyWith(color: color),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.xxs),
              child: Text.rich(TextSpan(children: spans)),
            ),
          ),
        ),
      ),
    );
  }
}
