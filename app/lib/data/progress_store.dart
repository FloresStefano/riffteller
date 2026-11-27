import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

/// Punto di ascolto di un racconto. Si salva solo la posizione e i metadati
/// per la card "Continua ad ascoltare": mai l'audio né il testo.
class ListeningProgress {
  ListeningProgress({required this.story, required this.positionMs, required this.updatedAt});
  final StorySummary story;
  final int positionMs;
  final DateTime updatedAt;

  double get fraction => story.durationMs <= 0 ? 0 : (positionMs / story.durationMs).clamp(0.0, 1.0);
  Duration get position => Duration(milliseconds: positionMs);
  Duration get remaining => story.duration - position;

  Map<String, dynamic> toJson() => {'s': story.toJson(), 'p': positionMs, 't': updatedAt.millisecondsSinceEpoch};

  static ListeningProgress? tryParse(Object? j) {
    try {
      final m = j as Map<String, dynamic>;
      return ListeningProgress(
        story: StorySummary.fromJson(m['s'] as Map<String, dynamic>),
        positionMs: (m['p'] as num).toInt(),
        updatedAt: DateTime.fromMillisecondsSinceEpoch((m['t'] as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }
}

class ProgressStore extends ChangeNotifier {
  ProgressStore(this._prefs) {
    final raw = _prefs.getString(_key);
    if (raw != null) {
      try {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) {
          final p = ListeningProgress.tryParse(e.value);
          if (p != null) _items[e.key] = p;
        }
      } catch (_) {
        // dati corrotti: si riparte da zero
      }
    }
  }

  static const _key = 'listening_progress_v1';
  static const _welcomeKey = 'welcome_seen_v1';
  static const _maxItems = 30;

  final SharedPreferences _prefs;
  final Map<String, ListeningProgress> _items = {};

  bool get welcomeSeen => _prefs.getBool(_welcomeKey) ?? false;
  Future<void> markWelcomeSeen() => _prefs.setBool(_welcomeKey, true);

  ListeningProgress? of(String id) => _items[id];

  /// Racconti iniziati e non finiti, dal più recente.
  List<ListeningProgress> get inProgress {
    final list = _items.values.where((p) => p.fraction > 0.03 && p.fraction < 0.95).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  void save(StorySummary story, Duration position) {
    final prev = _items[story.id];
    if (prev != null && (prev.positionMs - position.inMilliseconds).abs() < 1000) return;
    _items[story.id] = ListeningProgress(story: story, positionMs: position.inMilliseconds, updatedAt: DateTime.now());
    if (_items.length > _maxItems) {
      final oldest = _items.values.reduce((a, b) => a.updatedAt.isBefore(b.updatedAt) ? a : b);
      _items.remove(oldest.story.id);
    }
    _persist();
    notifyListeners();
  }

  void _persist() {
    _prefs.setString(_key, jsonEncode({for (final e in _items.entries) e.key: e.value.toJson()}));
  }
}
