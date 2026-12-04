import '../models.dart';

class Standing {
  Standing(this.player);

  final Player player;
  int rank = 0;
  int points = 0;
  int played = 0;
  int wins = 0;
  int draws = 0;
  int losses = 0;

  double get average => played == 0 ? 0 : points / played;
}

/// Leaderboard from all scored matches. Ranked by average points per match
/// (so resting neither helps nor hurts), then total points, wins and name.
/// Players that are level on average, points and wins share a rank.
List<Standing> computeStandings(Tournament t) {
  final byId = {for (final p in t.players) p.id: Standing(p)};

  for (final round in t.rounds) {
    for (final m in round.matches) {
      if (!m.isScored) continue;
      final a = m.scoreA!, b = m.scoreB!;
      void apply(List<int> team, int own, int other) {
        for (final id in team) {
          final s = byId[id]!;
          s.points += own;
          s.played++;
          if (own > other) {
            s.wins++;
          } else if (own == other) {
            s.draws++;
          } else {
            s.losses++;
          }
        }
      }

      apply(m.teamA, a, b);
      apply(m.teamB, b, a);
    }
  }

  final standings = byId.values.toList()
    ..sort((x, y) {
      final c = _compareRank(x, y);
      if (c != 0) return c;
      return x.player.name.toLowerCase().compareTo(y.player.name.toLowerCase());
    });

  for (var i = 0; i < standings.length; i++) {
    final tied = i > 0 && _compareRank(standings[i - 1], standings[i]) == 0;
    standings[i].rank = tied ? standings[i - 1].rank : i + 1;
  }
  return standings;
}

/// Negative when [x] ranks ahead of [y]; 0 when level.
int _compareRank(Standing x, Standing y) {
  // Compare averages exactly: x.points/x.played vs y.points/y.played.
  final xp = x.played == 0 ? 1 : x.played;
  final yp = y.played == 0 ? 1 : y.played;
  var c = (y.points * xp).compareTo(x.points * yp);
  if (c != 0) return c;
  c = y.points.compareTo(x.points);
  if (c != 0) return c;
  return y.wins.compareTo(x.wins);
}
