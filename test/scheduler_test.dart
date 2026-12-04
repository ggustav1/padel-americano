import 'package:flutter_test/flutter_test.dart';
import 'package:padel_americano/logic/scheduler.dart';
import 'package:padel_americano/models.dart';

Tournament makeTournament(int n, {int seed = 42}) => Tournament(
  players: [for (var i = 0; i < n; i++) Player(id: i, name: 'P$i')],
  pointsPerRound: 21,
  seed: seed,
);

void playRounds(Tournament t, int count) {
  for (var i = 0; i < count; i++) {
    t.rounds.add(Scheduler.nextRound(t));
  }
}

void main() {
  group('round structure', () {
    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      test('$n players: every round uses each player exactly once', () {
        final t = makeTournament(n);
        playRounds(t, 2 * n);
        for (final round in t.rounds) {
          expect(round.matches.length, n ~/ 4);
          expect(round.resting.length, n % 4);
          final seen = <int>[
            ...round.resting,
            for (final m in round.matches) ...m.playerIds,
          ]..sort();
          expect(seen, List.generate(n, (i) => i));
          for (final m in round.matches) {
            expect(m.teamA.length, 2);
            expect(m.teamB.length, 2);
          }
        }
        expect([
          for (final r in t.rounds) r.number,
        ], List.generate(2 * n, (i) => i + 1));
      });
    }
  });

  group('rest fairness', () {
    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      if (n % 4 == 0) continue;
      test('$n players: rest counts never differ by more than one', () {
        final t = makeTournament(n);
        for (var i = 0; i < 3 * n; i++) {
          t.rounds.add(Scheduler.nextRound(t));
          final rests = PairStats(t).rests;
          final spread =
              rests.reduce((a, b) => a > b ? a : b) -
              rests.reduce((a, b) => a < b ? a : b);
          expect(spread, lessThanOrEqualTo(1), reason: 'after round ${i + 1}');
        }
      });
    }
  });

  group('partner coverage', () {
    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      if (n % 4 > 1) continue;
      final cycle = n.isEven ? n - 1 : n;
      test('$n players: everyone partners everyone exactly once '
          'in $cycle rounds', () {
        for (final seed in [1, 42, 999]) {
          final t = makeTournament(n, seed: seed);
          playRounds(t, cycle);
          final stats = PairStats(t);
          for (var i = 0; i < n; i++) {
            for (var j = i + 1; j < n; j++) {
              expect(stats.partner[i][j], 1, reason: 'pair $i-$j seed $seed');
            }
          }
          expect(stats.everyonePartnered, isTrue);

          // A second cycle keeps it perfectly even.
          playRounds(t, cycle);
          final again = PairStats(t);
          for (var i = 0; i < n; i++) {
            for (var j = i + 1; j < n; j++) {
              expect(again.partner[i][j], 2);
            }
          }
        }
      });
    }

    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      if (n % 4 <= 1) continue;
      test('$n players: everyone partners everyone within 3n rounds, '
          'and partner counts stay balanced', () {
        final t = makeTournament(n);
        var roundsNeeded = 0;
        while (!PairStats(t).everyonePartnered) {
          t.rounds.add(Scheduler.nextRound(t));
          roundsNeeded++;
          expect(roundsNeeded, lessThanOrEqualTo(3 * n));
        }
        final stats = PairStats(t);
        var maxCount = 0;
        for (var i = 0; i < n; i++) {
          for (var j = i + 1; j < n; j++) {
            if (stats.partner[i][j] > maxCount) maxCount = stats.partner[i][j];
          }
        }
        expect(maxCount, lessThanOrEqualTo(3));
      });
    }
  });

  group('opponent coverage', () {
    for (final n in [4, 5, 6, 7, 8, 9, 12, 16]) {
      test('$n players: everyone has faced everyone after 2n rounds', () {
        final t = makeTournament(n);
        playRounds(t, 2 * n);
        final stats = PairStats(t);
        expect(stats.opposedPairs, stats.totalPairs);
      });
    }
  });

  test('generation is deterministic for the same seed and history', () {
    final a = makeTournament(10, seed: 7);
    final b = makeTournament(10, seed: 7);
    playRounds(a, 12);
    playRounds(b, 12);
    expect(
      a.rounds.map((r) => r.toJson()).toList(),
      b.rounds.map((r) => r.toJson()).toList(),
    );
  });

  test('rejects fewer than 4 players', () {
    expect(() => Scheduler.nextRound(makeTournament(3)), throwsArgumentError);
  });
}
