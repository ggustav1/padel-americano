import 'dart:math';

import '../models.dart';
import 'standings.dart';

/// How often players have partnered, opposed and rested so far.
///
/// Player ids are assumed to be `0..n-1` (the roster is locked at start).
class PairStats {
  PairStats(Tournament t)
    : n = t.players.length,
      partner = _matrix(t.players.length),
      opponent = _matrix(t.players.length),
      rests = List.filled(t.players.length, 0),
      lastRest = List.filled(t.players.length, -1) {
    for (var r = 0; r < t.rounds.length; r++) {
      final round = t.rounds[r];
      for (final id in round.resting) {
        rests[id]++;
        lastRest[id] = r;
      }
      for (final m in round.matches) {
        _inc(partner, m.teamA[0], m.teamA[1]);
        _inc(partner, m.teamB[0], m.teamB[1]);
        for (final a in m.teamA) {
          for (final b in m.teamB) {
            _inc(opponent, a, b);
          }
        }
      }
    }
  }

  final int n;
  final List<List<int>> partner;
  final List<List<int>> opponent;
  final List<int> rests;

  /// Index of the last round each player rested in, or -1.
  final List<int> lastRest;

  int get totalPairs => n * (n - 1) ~/ 2;

  /// Number of distinct pairs that have partnered at least once.
  int get partneredPairs => _countPairs(partner);

  /// Number of distinct pairs that have faced each other at least once.
  int get opposedPairs => _countPairs(opponent);

  bool get everyonePartnered => partneredPairs == totalPairs;

  int _countPairs(List<List<int>> m) {
    var count = 0;
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (m[i][j] > 0) count++;
      }
    }
    return count;
  }

  static List<List<int>> _matrix(int n) =>
      List.generate(n, (_) => List.filled(n, 0));

  static void _inc(List<List<int>> m, int a, int b) {
    m[a][b]++;
    m[b][a]++;
  }
}

/// Generates rounds one at a time, for Americano or Mexicano.
///
/// **Mexicano:** the first round is random. After that the players are taken
/// in leaderboard order, four per court (court 1 gets ranks 1-4), and on each
/// court the best and the worst of the four play the two in the middle
/// (1st + 4th v 2nd + 3rd). Extra players rest in fair rotation.
///
/// **Americano:**
///
/// * Player counts `4k` and `4k+1` use a round-robin (circle method) partner
///   schedule: every player partners every other player exactly once per
///   cycle of `n-1` (resp. `n`) rounds, and with `4k+1` each player rests
///   exactly once per cycle.
/// * Other counts have no such perfect schedule, so resting players are
///   rotated fairly and the remaining players are arranged by a local search
///   that minimises repeated partners first and repeated opponents second.
///
/// In both cases teams are placed on courts so that opponents repeat as
/// little as possible. Generation is deterministic for a given tournament
/// state and seed.
class Scheduler {
  static Round nextRound(Tournament t) {
    final n = t.players.length;
    if (n < Tournament.minPlayers) {
      throw ArgumentError('Need at least ${Tournament.minPlayers} players');
    }
    final roundIndex = t.rounds.length;
    final stats = PairStats(t);
    final rng = Random(t.seed + roundIndex * 104729);

    final List<List<int>> teams;
    final List<int> resting;
    if (t.format == TournamentFormat.mexicano) {
      resting = _pickResting(n, stats, rng);
      teams = _mexicanoTeams(t, resting, rng);
    } else if (n % 4 <= 1) {
      final result = _circleRound(n, roundIndex, t.seed);
      teams = _groupTeams(result.teams, stats, rng);
      resting = result.resting;
    } else {
      resting = _pickResting(n, stats, rng);
      final active = [
        for (var i = 0; i < n; i++)
          if (!resting.contains(i)) i,
      ];
      teams = _searchArrangement(active, stats, rng);
    }

    final matches = <Match>[
      for (var c = 0; c < teams.length ~/ 2; c++)
        Match(court: c + 1, teamA: teams[2 * c], teamB: teams[2 * c + 1]),
    ];
    return Round(
      number: roundIndex + 1,
      pointsTotal: t.pointsPerRound,
      matches: matches,
      resting: resting..sort(),
    );
  }

  /// Mexicano pairing: the non-resting players in leaderboard order (random
  /// in the first round), four per court, 1st + 4th against 2nd + 3rd.
  static List<List<int>> _mexicanoTeams(
    Tournament t,
    List<int> resting,
    Random rng,
  ) {
    final List<int> order;
    if (t.rounds.isEmpty) {
      order = [for (final p in t.players) p.id]..shuffle(rng);
    } else {
      order = [for (final s in computeStandings(t)) s.player.id];
    }
    final active = [
      for (final id in order)
        if (!resting.contains(id)) id,
    ];
    return [
      for (var i = 0; i < active.length; i += 4) ...[
        [active[i], active[i + 3]],
        [active[i + 1], active[i + 2]],
      ],
    ];
  }

  /// Partner pairs for [roundIndex] from a round-robin over a per-cycle
  /// shuffled player order. For odd [n] the player paired with the dummy rests.
  static ({List<List<int>> teams, List<int> resting}) _circleRound(
    int n,
    int roundIndex,
    int seed,
  ) {
    final m = n.isEven ? n : n + 1;
    final cycleLength = m - 1;
    final cycle = roundIndex ~/ cycleLength;
    final k = roundIndex % cycleLength;

    final order = List.generate(n, (i) => i)
      ..shuffle(Random(seed + cycle * 7919));
    // Slot index n (only when n is odd) is the dummy "bye" slot.
    int? playerAt(int slot) => slot < n ? order[slot] : null;

    // Slot 0 is fixed, the rest rotate.
    final slots = [0, for (var i = 0; i < m - 1; i++) 1 + (i + k) % (m - 1)];
    final teams = <List<int>>[];
    final resting = <int>[];
    for (var i = 0; i < m ~/ 2; i++) {
      final a = playerAt(slots[i]);
      final b = playerAt(slots[m - 1 - i]);
      if (a == null) {
        resting.add(b!);
      } else if (b == null) {
        resting.add(a);
      } else {
        teams.add([a, b]);
      }
    }
    return (teams: teams, resting: resting);
  }

  /// Orders [teams] so that consecutive pairs (0v1, 2v3, ...) minimise the
  /// number of repeated opponent meetings. Exhaustive over all pairings.
  static List<List<int>> _groupTeams(
    List<List<int>> teams,
    PairStats stats,
    Random rng,
  ) {
    final pool = [...teams]..shuffle(rng);
    final count = pool.length;
    int cost(int x, int y) {
      var c = 0;
      for (final a in pool[x]) {
        for (final b in pool[y]) {
          c += stats.opponent[a][b];
        }
      }
      return c;
    }

    final costs = [
      for (var x = 0; x < count; x++)
        [for (var y = 0; y < count; y++) cost(x, y)],
    ];

    var bestCost = 1 << 30;
    var best = <int>[];
    final used = List.filled(count, false);
    final current = <int>[];

    void search(int running) {
      if (running >= bestCost) return;
      final first = used.indexOf(false);
      if (first == -1) {
        bestCost = running;
        best = [...current];
        return;
      }
      used[first] = true;
      for (var other = first + 1; other < count; other++) {
        if (used[other]) continue;
        used[other] = true;
        current
          ..add(first)
          ..add(other);
        search(running + costs[first][other]);
        current
          ..removeLast()
          ..removeLast();
        used[other] = false;
      }
      used[first] = false;
    }

    search(0);
    return [for (final i in best) pool[i]];
  }

  /// Chooses who sits out: fewest rests so far, then longest since last rest,
  /// then random.
  static List<int> _pickResting(int n, PairStats stats, Random rng) {
    final restCount = n % 4;
    final tieBreak = List.generate(n, (_) => rng.nextDouble());
    final candidates = List.generate(n, (i) => i)
      ..sort((a, b) {
        var c = stats.rests[a].compareTo(stats.rests[b]);
        if (c != 0) return c;
        c = stats.lastRest[a].compareTo(stats.lastRest[b]);
        if (c != 0) return c;
        return tieBreak[a].compareTo(tieBreak[b]);
      });
    return candidates.take(restCount).toList();
  }

  static const int _partnerWeight = 100;
  static const int _restarts = 40;

  /// Random-restart hill climbing over seat assignments. Seats `4c..4c+3`
  /// form court `c`, with seats `4c,4c+1` against `4c+2,4c+3`.
  static List<List<int>> _searchArrangement(
    List<int> active,
    PairStats stats,
    Random rng,
  ) {
    int cost(List<int> s) {
      var total = 0;
      for (var c = 0; c < s.length; c += 4) {
        final a = s[c], b = s[c + 1], x = s[c + 2], y = s[c + 3];
        total +=
            _partnerWeight * (stats.partner[a][b] + stats.partner[x][y]) +
            stats.opponent[a][x] +
            stats.opponent[a][y] +
            stats.opponent[b][x] +
            stats.opponent[b][y];
      }
      return total;
    }

    List<int>? best;
    var bestCost = 1 << 30;
    for (var restart = 0; restart < _restarts && bestCost > 0; restart++) {
      final seats = [...active]..shuffle(rng);
      var current = cost(seats);
      var improved = true;
      while (improved) {
        improved = false;
        for (var i = 0; i < seats.length; i++) {
          for (var j = i + 1; j < seats.length; j++) {
            if (i ~/ 2 == j ~/ 2) continue; // same team: no effect
            final tmp = seats[i];
            seats[i] = seats[j];
            seats[j] = tmp;
            final candidate = cost(seats);
            if (candidate < current) {
              current = candidate;
              improved = true;
            } else {
              seats[j] = seats[i];
              seats[i] = tmp;
            }
          }
        }
      }
      if (current < bestCost) {
        bestCost = current;
        best = [...seats];
      }
    }

    return [
      for (var i = 0; i < best!.length; i += 2) [best[i], best[i + 1]],
    ];
  }
}
