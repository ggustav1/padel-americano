import 'package:flutter_test/flutter_test.dart';
import 'package:padel_americano/logic/scheduler.dart';
import 'package:padel_americano/logic/standings.dart';
import 'package:padel_americano/models.dart';
import 'package:padel_americano/storage.dart';
import 'package:padel_americano/tournament_controller.dart';

Tournament mexicano(int n, {int seed = 42}) => Tournament(
  players: [for (var i = 0; i < n; i++) Player(id: i, name: 'P$i')],
  pointsPerRound: 21,
  seed: seed,
  format: TournamentFormat.mexicano,
);

/// Adds a round and scores it so that team A wins court c by 12+c : 9-c.
Round playRound(Tournament t) {
  final round = Scheduler.nextRound(t);
  for (final m in round.matches) {
    m.scoreA = 12 + m.court;
    m.scoreB = 9 - m.court;
  }
  t.rounds.add(round);
  return round;
}

void main() {
  group('Mexicano scheduling', () {
    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      test('$n players: each round uses everyone once, rests stay fair', () {
        final t = mexicano(n);
        for (var r = 0; r < 2 * n; r++) {
          final round = playRound(t);
          expect(round.matches.length, n ~/ 4);
          expect(round.resting.length, n % 4);
          final seen = <int>[
            ...round.resting,
            for (final m in round.matches) ...m.playerIds,
          ]..sort();
          expect(seen, List.generate(n, (i) => i));
          final rests = PairStats(t).rests;
          final spread =
              rests.reduce((a, b) => a > b ? a : b) -
              rests.reduce((a, b) => a < b ? a : b);
          expect(spread, lessThanOrEqualTo(1));
        }
      });
    }

    test('first round is random but repeatable for a seed', () {
      final a = Scheduler.nextRound(mexicano(8, seed: 1));
      final b = Scheduler.nextRound(mexicano(8, seed: 1));
      expect(a.toJson(), b.toJson());
      final orders = {
        for (var seed = 0; seed < 10; seed++)
          Scheduler.nextRound(mexicano(8, seed: seed)).toJson().toString(),
      };
      expect(orders.length, greaterThan(1));
    });

    test('later rounds: ranks 1-4 on court 1 as 1+4 v 2+3, and so on', () {
      final t = mexicano(8);
      playRound(t);
      playRound(t);
      final ranked = [for (final s in computeStandings(t)) s.player.id];
      final next = Scheduler.nextRound(t);
      expect(next.matches[0].court, 1);
      expect(next.matches[0].teamA, [ranked[0], ranked[3]]);
      expect(next.matches[0].teamB, [ranked[1], ranked[2]]);
      expect(next.matches[1].teamA, [ranked[4], ranked[7]]);
      expect(next.matches[1].teamB, [ranked[5], ranked[6]]);
    });

    test('with resting players the rest are grouped by rank', () {
      final t = mexicano(6);
      playRound(t);
      playRound(t);
      final next = Scheduler.nextRound(t);
      expect(next.resting.length, 2);
      final ranked = [
        for (final s in computeStandings(t))
          if (!next.resting.contains(s.player.id)) s.player.id,
      ];
      expect(next.matches.single.teamA, [ranked[0], ranked[3]]);
      expect(next.matches.single.teamB, [ranked[1], ranked[2]]);
    });

    test('Americano tournaments are unaffected by the format switch', () {
      Tournament americano() => Tournament(
        players: [for (var i = 0; i < 8; i++) Player(id: i, name: 'P$i')],
        pointsPerRound: 21,
        seed: 42,
      );
      final t = americano();
      for (var r = 0; r < 7; r++) {
        playRound(t);
      }
      expect(t.format, TournamentFormat.americano);
      expect(PairStats(t).everyonePartnered, isTrue);
    });
  });

  group('controller', () {
    const names = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];

    test('format is stored, restored and remembered for next setup', () async {
      final store = InMemoryStore();
      final c = TournamentController(store, seed: 3)
        ..startTournament(names, 21, format: TournamentFormat.mexicano);
      c.setScore(0, 0, 15);
      c.setScore(0, 1, 9);
      c.startNextRound();

      final restored = TournamentController(store);
      await restored.load();
      expect(restored.tournament!.format, TournamentFormat.mexicano);
      expect(restored.lastFormat, TournamentFormat.mexicano);
      expect(restored.tournament!.toJson(), c.tournament!.toJson());

      // The restored tournament keeps pairing by leaderboard.
      restored.setScore(1, 0, 11);
      restored.setScore(1, 1, 11);
      final ranked = [for (final s in restored.standings) s.player.id];
      restored.startNextRound();
      expect(restored.tournament!.rounds[2].matches[0].teamA, [
        ranked[0],
        ranked[3],
      ]);
    });

    test('default format is Americano; old saves load as Americano', () async {
      final store = InMemoryStore();
      final c = TournamentController(store, seed: 3)
        ..startTournament(names, 21);
      expect(c.tournament!.format, TournamentFormat.americano);

      final json = c.tournament!.toJson()..remove('format');
      expect(Tournament.fromJson(json).format, TournamentFormat.americano);
    });

    test('finals work after Mexicano rounds', () {
      final c = TournamentController(InMemoryStore(), seed: 3)
        ..startTournament(names, 21, format: TournamentFormat.mexicano);
      c.setScore(0, 0, 15);
      c.setScore(0, 1, 9);
      final ranked = [for (final s in c.standings) s.player.id];
      c.startPlayoffs();
      expect(c.tournament!.playoffs!.seeds, ranked);
    });
  });
}
