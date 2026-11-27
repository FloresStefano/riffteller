import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../api/models.dart';
import '../theme.dart';

/// Testo sincronizzato: evidenzia la frase e la parola in lettura, scorre da
/// solo e permette di toccare una frase per saltare a quel punto dell'audio.
/// Il testo non è selezionabile né copiabile.
class SyncedText extends StatefulWidget {
  const SyncedText({
    super.key,
    required this.text,
    required this.timing,
    required this.position,
    required this.onSeek,
    required this.accent,
    this.active = true,
  });

  final String text;
  final Timing timing;
  final ValueNotifier<Duration> position;
  final ValueChanged<Duration> onSeek;
  final Color accent;

  /// Se false (racconto non in riproduzione) non evidenzia nulla.
  final bool active;

  @override
  State<SyncedText> createState() => _SyncedTextState();
}

class _SyncedTextState extends State<SyncedText> {
  late List<GlobalKey> _keys;
  int _sentence = -1;
  int _word = -1;
  bool _userScrolling = false;
  DateTime _lastUserScroll = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.timing.sentences.length, (_) => GlobalKey());
    widget.position.addListener(_onPosition);
    _onPosition();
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
  }

  @override
  void dispose() {
    widget.position.removeListener(_onPosition);
    super.dispose();
  }

  void _onPosition() {
    if (!widget.active) return;
    final ms = widget.position.value.inMilliseconds;
    final s = Timing.indexAt(widget.timing.sentences, ms);
    final w = Timing.indexAt(widget.timing.words, ms);
    if (s == _sentence && w == _word) return;
    final sentenceChanged = s != _sentence;
    setState(() {
      _sentence = s;
      _word = w;
    });
    if (sentenceChanged && s >= 0) _scrollTo(s);
  }

  void _scrollTo(int i) {
    // Se l'utente ha appena scorso a mano, non riportarlo indietro subito.
    if (_userScrolling || DateTime.now().difference(_lastUserScroll) < const Duration(seconds: 4)) return;
    final ctx = _keys[i].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.3,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sentences = widget.timing.sentences;
    final base = Theme.of(context).textTheme.titleLarge!.copyWith(
          fontSize: 21,
          height: 1.45,
          fontWeight: FontWeight.w600,
        );

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is UserScrollNotification) {
          _userScrolling = n.direction != ScrollDirection.idle;
          _lastUserScroll = DateTime.now();
        }
        return false;
      },
      // Nessuna selezione del testo, nemmeno se un antenato la abilita.
      child: SelectionContainer.disabled(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < sentences.length; i++) ...[
              if (i > 0 && _paragraphBreak(sentences[i - 1], sentences[i])) const SizedBox(height: 18),
              _sentence_(i, sentences[i], base),
            ],
          ],
        ),
      ),
    );
  }

  bool _paragraphBreak(TimedSentence a, TimedSentence b) =>
      widget.text.substring(a.c1, b.c0).contains('\n');

  Widget _sentence_(int i, TimedSentence s, TextStyle base) {
    final isCurrent = widget.active && i == _sentence;
    final isPast = widget.active && i < _sentence;
    final color = isCurrent ? RT.text : (isPast ? RT.textDim : RT.textFaint);

    final spans = <InlineSpan>[];
    if (isCurrent) {
      for (var w = s.w0; w <= s.w1; w++) {
        final word = widget.timing.words[w];
        if (w > s.w0) spans.add(TextSpan(text: widget.text.substring(widget.timing.words[w - 1].c1, word.c0)));
        final reading = w == _word;
        spans.add(TextSpan(
          text: widget.text.substring(word.c0, word.c1),
          style: reading
              ? TextStyle(
                  color: widget.accent,
                  shadows: [Shadow(color: widget.accent.withValues(alpha: 0.7), blurRadius: 14)],
                )
              : null,
        ));
      }
    } else {
      spans.add(TextSpan(text: widget.text.substring(s.c0, s.c1)));
    }

    return Padding(
      key: _keys[i],
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onSeek(Duration(milliseconds: s.start)),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 250),
            style: base.copyWith(color: color),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text.rich(TextSpan(children: spans)),
            ),
          ),
        ),
      ),
    );
  }
}
