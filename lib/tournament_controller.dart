import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'logic/playoffs.dart';
import 'logic/scheduler.dart';
import 'logic/standings.dart';
import 'models.dart';
import 'storage.dart';

/// Holds the single active tournament and auto-saves it after every change.
class TournamentController extends ChangeNotifier {
  TournamentController(this._store, {int? seed}) : _fixedSeed = seed;

  static const String tournamentKey = 'active_tournament';
  static const String lastSetupKey = 'last_setup';
  static const int defaultPoints = 21;

  final KeyValueStore _store;
  final int? _fixedSeed;

  Tournament? _tournament;
  Tournament? get tournament => _tournament;

  /// Names and points from the previous tournament, to prefill setup.
  List<String> lastNames = const [];
  int lastPoints = defaultPoints;
  TournamentFormat lastFormat = TournamentFormat.americano;

  Future<void> load() async {
    try {
      final setup = await _store.read(lastSetupKey);
      if (setup != null) {
        final json = jsonDecode(setup) as Map<String, dynamic>;
        lastNames = (json['names'] as List).cast<String>();
        lastPoints = json['points'] as int;
        lastFormat = TournamentFormat.values.firstWhere(
          (f) => f.name == json['format'],
          orElse: () => TournamentFormat.americano,
        );
      }
      final raw = await _store.read(tournamentKey);
      if (raw != null) {
        _tournament = Tournament.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
    } catch (e) {
      // Corrupt or incompatible saved data: start fresh rather than crash.
      debugPrint('Could not restore saved tournament: $e');
      _tournament = null;
    }
    notifyListeners();
  }

  // --- Derived state -------------------------------------------------------

  List<Standing> get standings =>
      _tournament == null ? const [] : computeStandings(_tournament!);

  PairStats? get pairStats =>
      _tournament == null ? null : PairStats(_tournament!);

  bool get canStartNextRound {
    final t = _tournament;
    return t != null &&
        !t.finished &&
        t.playoffs == null &&
        t.rounds.isNotEmpty &&
        t.rounds.last.isComplete;
  }

  PlayoffBracket? get _bracket {
    final p = _tournament?.playoffs;
    return p == null ? null : PlayoffBracket(p.seeds);
  }

  /// Finals can start once the current round is fully scored. A current
  /// round without any score (started by mistake) is dropped instead.
  bool get canStartPlayoffs {
    final t = _tournament;
    if (t == null || t.finished || t.playoffs != null) return false;
    final last = t.rounds.last;
    return last.isComplete || (!last.hasAnyScore && t.rounds.length > 1);
  }

  /// True when the semifinals are scored and the finals round can be made.
  bool get canAdvancePlayoffs {
    final t = _tournament;
    final p = t?.playoffs;
    return p != null &&
        !t!.finished &&
        p.rounds.length == 1 &&
        _bracket!.hasFinalsRound &&
        p.rounds[0].isComplete;
  }

  bool get playoffsComplete {
    final p = _tournament?.playoffs;
    return p != null && _bracket!.isComplete(p.rounds);
  }

  /// Final places from the finals, or null if there are none or they are
  /// still being played.
  List<Placement>? get placements {
    final p = _tournament?.playoffs;
    return p == null ? null : _bracket!.placements(p.rounds);
  }

  // --- Mutations -----------------------------------------------------------

  void startTournament(
    List<String> names,
    int pointsPerRound, {
    TournamentFormat format = TournamentFormat.americano,
  }) {
    if (names.length < Tournament.minPlayers ||
        names.length > Tournament.maxPlayers) {
      throw ArgumentError('Player count out of range: ${names.length}');
    }
    _checkPoints(pointsPerRound);
    final t = Tournament(
      players: [
        for (var i = 0; i < names.length; i++) Player(id: i, name: names[i]),
      ],
      pointsPerRound: pointsPerRound,
      format: format,
      seed: _fixedSeed ?? Random().nextInt(1 << 31),
    );
    t.rounds.add(Scheduler.nextRound(t));
    _tournament = t;
    lastNames = [...names];
    lastPoints = pointsPerRound;
    lastFormat = format;
    _store.write(
      lastSetupKey,
      jsonEncode({
        'names': lastNames,
        'points': lastPoints,
        'format': lastFormat.name,
      }),
    );
    _changed();
  }

  /// Sets team A's score; team B gets the rest of the round's points.
  void setScore(int roundIndex, int matchIndex, int scoreA) {
    final t = _tournament!;
    final round = t.allRounds[roundIndex];
    if (scoreA < 0 || scoreA > round.pointsTotal) {
      throw RangeError.range(scoreA, 0, round.pointsTotal, 'scoreA');
    }
    if (isPlayoffRound(roundIndex) && scoreA * 2 == round.pointsTotal) {
      throw ArgumentError('A finals match cannot end in a draw');
    }
    final match = round.matches[matchIndex];
    match.scoreA = scoreA;
    match.scoreB = round.pointsTotal - scoreA;
    _syncFinalsRound();
    _changed();
  }

  void clearScore(int roundIndex, int matchIndex) {
    final match = _tournament!.allRounds[roundIndex].matches[matchIndex];
    match.scoreA = null;
    match.scoreB = null;
    _syncFinalsRound();
    _changed();
  }

  /// [roundIndex] is an index into [Tournament.allRounds].
  bool isPlayoffRound(int roundIndex) =>
      roundIndex >= _tournament!.rounds.length;

  /// Seeds the finals from the current leaderboard. No more normal rounds
  /// can be played unless the finals are cancelled.
  void startPlayoffs() {
    if (!canStartPlayoffs) return;
    final t = _tournament!;
    if (!t.rounds.last.isComplete) t.rounds.removeLast();
    final seeds = [for (final s in computeStandings(t)) s.player.id];
    final playoffs = Playoffs(seeds: seeds);
    playoffs.rounds.add(
      PlayoffBracket(seeds).buildFirstRound(
        number: t.rounds.length + 1,
        pointsTotal: t.pointsPerRound,
      ),
    );
    t.playoffs = playoffs;
    _changed();
  }

  void advancePlayoffs() {
    if (!canAdvancePlayoffs) return;
    final t = _tournament!;
    final p = t.playoffs!;
    p.rounds.add(
      _bracket!.buildFinalsRound(
        p.rounds[0],
        number: t.rounds.length + 2,
        pointsTotal: t.pointsPerRound,
      ),
    );
    _changed();
  }

  /// Removes the finals and their scores, returning to normal rounds.
  void cancelPlayoffs() {
    final t = _tournament!;
    if (t.playoffs == null) return;
    t.playoffs = null;
    t.finished = false;
    _changed();
  }

  /// The finals round is derived from the semifinal results: when a
  /// semifinal is corrected so that other teams advance, the affected finals
  /// matches are replaced (losing their scores), and if a semifinal score is
  /// cleared the finals round is removed.
  void _syncFinalsRound() {
    final p = _tournament!.playoffs;
    if (p == null || p.rounds.length < 2) return;
    final first = p.rounds[0], finals = p.rounds[1];
    if (!first.isComplete) {
      p.rounds.removeLast();
      return;
    }
    final fresh = _bracket!.buildFinalsRound(
      first,
      number: finals.number,
      pointsTotal: finals.pointsTotal,
    );
    for (var i = 0; i < fresh.matches.length; i++) {
      final a = fresh.matches[i], b = finals.matches[i];
      if (!listEquals(a.teamA, b.teamA) || !listEquals(a.teamB, b.teamB)) {
        finals.matches[i] = a;
      }
    }
  }

  void startNextRound() {
    if (!canStartNextRound) return;
    final t = _tournament!;
    t.rounds.add(Scheduler.nextRound(t));
    _changed();
  }

  /// Applies to rounds generated from now on, and to the current round too if
  /// no score has been entered in it yet.
  void setPointsPerRound(int points) {
    _checkPoints(points);
    final t = _tournament!;
    t.pointsPerRound = points;
    final current = t.allRounds.last;
    if (!current.hasAnyScore) current.pointsTotal = points;
    _changed();
  }

  void renamePlayer(int id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _tournament!.playerById(id).name = trimmed;
    _changed();
  }

  void setFinished(bool finished) {
    _tournament!.finished = finished;
    _changed();
  }

  /// Discards the active tournament and returns to setup.
  void reset() {
    _tournament = null;
    _store.remove(tournamentKey);
    notifyListeners();
  }

  void _checkPoints(int points) {
    if (points < Tournament.minPoints || points > Tournament.maxPoints) {
      throw RangeError.range(
        points,
        Tournament.minPoints,
        Tournament.maxPoints,
        'points',
      );
    }
  }

  void _changed() {
    _store.write(tournamentKey, jsonEncode(_tournament!.toJson()));
    notifyListeners();
  }
}
