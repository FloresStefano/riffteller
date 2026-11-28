import 'package:flutter/foundation.dart';

/// Sezioni del menù principale.
enum AppTab { scopri, artisti, tempo }

/// Stato del menù: sezione attiva e artisti preselezionati nella linea del
/// tempo (es. "Vedi nella linea del tempo" dalla pagina di un artista).
class NavController extends ChangeNotifier {
  AppTab tab = AppTab.scopri;
  List<String> timelineArtists = const [];
  int _timelineRequest = 0;

  /// Cambia ogni volta che qualcuno chiede di aprire la linea del tempo con
  /// un filtro: la pagina lo usa per applicarlo una sola volta.
  int get timelineRequest => _timelineRequest;

  void go(AppTab t) {
    if (tab == t) return;
    tab = t;
    notifyListeners();
  }

  void showTimeline(List<String> artistIds) {
    timelineArtists = artistIds.take(2).toList();
    _timelineRequest++;
    tab = AppTab.tempo;
    notifyListeners();
  }
}
