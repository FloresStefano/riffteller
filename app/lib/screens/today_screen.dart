import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/cover_art.dart';
import '../widgets/waveform.dart';
import 'common.dart';

/// Tab "Accadde oggi": episodio del giorno e archivio a calendario.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> with AutomaticKeepAliveClientMixin {
  Future<TodayInfo>? _today;
  late DateTime _month;
  Future<List<StorySummary>>? _monthStories;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_today == null) {
      final now = DateTime.now();
      _month = DateTime(now.year, now.month);
      _load();
    }
  }

  void _load() {
    final api = AppScope.of(context).api;
    setState(() {
      _today = api.today();
      _monthStories = api.month(_month);
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _monthStories = AppScope.of(context).api.month(_month);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      color: RT.magenta,
      onRefresh: () async => _load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          const _Header(),
          const SizedBox(height: 18),
          Text('Accadde oggi', style: RT.display(34)),
          const SizedBox(height: 6),
          Text('La storia della musica, giorno per giorno.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: RT.textDim)),
          const SizedBox(height: 20),
          FutureBuilder<TodayInfo>(
            future: _today,
            builder: (context, snap) {
              if (snap.hasError) return ErrorRetry(message: errorText(snap.error!), onRetry: _load);
              if (!snap.hasData) return const SizedBox(height: 220, child: NeonLoader());
              return _TodayHero(info: snap.data!);
            },
          ),
          SectionTitle(
            'Archivio',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_left_rounded), tooltip: 'Mese precedente'),
                Text('${itMonths[_month.month - 1]} ${_month.year}', style: const TextStyle(fontWeight: FontWeight.w600)),
                IconButton(
                  onPressed: DateTime(_month.year, _month.month + 1).isAfter(DateTime.now()) ? null : () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                  tooltip: 'Mese successivo',
                ),
              ],
            ),
          ),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: FutureBuilder<List<StorySummary>>(
              future: _monthStories,
              builder: (context, snap) {
                if (snap.hasError) {
                  return ErrorRetry(message: errorText(snap.error!), onRetry: () => _changeMonth(0));
                }
                return _MonthGrid(month: _month, stories: snap.data, loading: !snap.hasData);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) => Row(
        children: [
          ShaderMask(
            shaderCallback: (r) => RT.neon.createShader(r),
            child: Text('RIFF TELLER', style: RT.display(18, color: Colors.white)),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: RT.magenta.withValues(alpha: 0.6)),
            ),
            child: const Text('ON AIR', style: TextStyle(color: RT.magenta, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.5)),
          ),
        ],
      );
}

class _TodayHero extends StatelessWidget {
  const _TodayHero({required this.info});
  final TodayInfo info;

  @override
  Widget build(BuildContext context) {
    final ep = info.episode;
    if (ep == null) {
      return const GlassCard(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text('Nessun episodio pubblicato per ora. Torna presto!', style: TextStyle(color: RT.textDim)),
        ),
      );
    }
    final colors = RT.paletteFor(ep.id);
    return GlassCard(
      padding: EdgeInsets.zero,
      radius: 28,
      onTap: () => openStory(context, ep),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors[0].withValues(alpha: 0.22), Colors.transparent, colors[1].withValues(alpha: 0.18)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Hero(tag: 'cover-${ep.id}', child: CoverArt(seed: ep.id, size: 112, radius: 20, label: itDate(ep.date).toUpperCase())),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.isToday ? 'OGGI · ${itDate(info.date).toUpperCase()}' : 'ULTIMO EPISODIO · ${itDate(ep.date).toUpperCase()}',
                    style: TextStyle(color: colors[0], fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(ep.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.play_arrow_rounded, color: RT.bg, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Text(formatDuration(ep.duration), style: const TextStyle(color: RT.textDim)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.stories, required this.loading});
  final DateTime month;
  final List<StorySummary>? stories;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final byDay = {for (final s in stories ?? const <StorySummary>[]) s.date.day: s};
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1; // lunedì = 0
    final today = DateTime.now();
    const names = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];

    return Column(
      children: [
        Row(
          children: [
            for (final n in names)
              Expanded(child: Center(child: Text(n, style: const TextStyle(color: RT.textFaint, fontWeight: FontWeight.w700)))),
          ],
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          // Celle più basse sugli schermi larghi.
          childAspectRatio: MediaQuery.sizeOf(context).width > 600 ? 1.6 : 1,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++)
              _DayCell(
                day: d,
                story: byDay[d],
                isToday: today.year == month.year && today.month == month.month && today.day == d,
              ),
          ],
        ),
        if (loading) const LinearProgressIndicator(minHeight: 2, color: RT.magenta, backgroundColor: Colors.transparent),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.story, required this.isToday});
  final int day;
  final StorySummary? story;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final has = story != null;
    final c = has ? RT.paletteFor(story!.id) : null;
    return Tooltip(
      message: has ? story!.title : '',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: has ? () => openStory(context, story!) : null,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: has ? LinearGradient(colors: [c![0].withValues(alpha: 0.85), c[1].withValues(alpha: 0.85)]) : null,
            border: isToday ? Border.all(color: RT.cyan, width: 1.5) : null,
            boxShadow: has ? [BoxShadow(color: c![0].withValues(alpha: 0.35), blurRadius: 12)] : null,
          ),
          child: Text(
            '$day',
            style: TextStyle(
              fontWeight: has ? FontWeight.w800 : FontWeight.w500,
              color: has ? Colors.white : RT.textFaint,
            ),
          ),
        ),
      ),
    );
  }
}
