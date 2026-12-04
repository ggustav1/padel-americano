import 'package:flutter_test/flutter_test.dart';
import 'package:padel_americano/logic/playoffs.dart';
import 'package:padel_americano/models.dart';
import 'package:padel_americano/storage.dart';
import 'package:padel_americano/tournament_controller.dart';

/// Seeds 10, 11, 12... so ids are distinct from seed positions.
PlayoffBracket bracket(int n) =>
    PlayoffBracket([for (var i = 0; i < n; i++) 10 + i]);

void scoreAll(Round round, {bool teamAWins = true}) {
  for (final m in round.matches) {
    m.scoreA = teamAWins ? 15 : 6;
    m.scoreB = teamAWins ? 6 : 15;
  }
}

/// Plays normal rounds so that lower ids always score more, giving a
/// leaderboard in id order (0 best).
TournamentController played(int n, {int rounds = 1, KeyValueStore? store}) {
  final c = TournamentController(store ?? InMemoryStore(), seed: 5)
    ..startTournament([for (var i = 0; i < n; i++) 'P$i'], 21);
  for (var r = 0; r < rounds; r++) {
    if (r > 0) c.startNextRound();
    final round = c.tournament!.rounds[r];
    for (var m = 0; m < round.matches.length; m++) {
      c.setScore(r, m, 11);
    }
  }
  return c;
}

void main() {
  group('bracket', () {
    test('8 players: semifinals 1+2 v 3+4 and 5+6 v 7+8', () {
      final b = bracket(8);
      final semis = b.buildFirstRound(number: 4, pointsTotal: 21);
      expect(semis.title, 'Semifinals');
      expect(semis.resting, isEmpty);
      expect(semis.matches.length, 2);
      expect(semis.matches[0].teamA, [10, 11]);
      expect(semis.matches[0].teamB, [12, 13]);
      expect(semis.matches[1].teamA, [14, 15]);
      expect(semis.matches[1].teamB, [16, 17]);
      expect(semis.matches[0].label, 'Semifinal · places 1–4');
      expect([for (final m in semis.matches) m.court], [1, 2]);
    });

    test('8 players: the example from the request', () {
      // 1+2 beat 3+4, 7+8 beat 5+6 -> final 1+2 v 7+8, and 3+4 v 5+6.
      final b = bracket(8);
      final semis = b.buildFirstRound(number: 4, pointsTotal: 21);
      semis.matches[0]
        ..scoreA = 15
        ..scoreB = 6;
      semis.matches[1]
        ..scoreA = 9
        ..scoreB = 12;
      final finals = b.buildFinalsRound(semis, number: 5, pointsTotal: 21);
      expect(finals.title, 'Finals');
      expect(finals.matches[0].teamA, [10, 11]);
      expect(finals.matches[0].teamB, [16, 17]);
      expect(finals.matches[0].label, 'Final for 1st place');
      expect(finals.matches[1].teamA, [12, 13]);
      expect(finals.matches[1].teamB, [14, 15]);
      expect(finals.matches[1].label, 'Match for 3rd place');

      expect(b.placements([semis, finals]), isNull);
      scoreAll(finals, teamAWins: false);
      final places = b.placements([semis, finals])!;
      expect(
        [
          for (final p in places) [p.place, p.playerIds],
        ],
        [
          [
            1,
            [16, 17],
          ],
          [
            2,
            [10, 11],
          ],
          [
            3,
            [14, 15],
          ],
          [
            4,
            [12, 13],
          ],
        ],
      );
    });

    test('4 players: a single final, no second round', () {
      final b = bracket(4);
      expect(b.hasFinalsRound, isFalse);
      final round = b.buildFirstRound(number: 4, pointsTotal: 21);
      expect(round.title, 'Final');
      expect(round.matches.single.label, 'Match for 1st place');
      scoreAll(round);
      final places = b.placements([round])!;
      expect(
        [
          for (final p in places) [p.place, p.playerIds],
        ],
        [
          [
            1,
            [10, 11],
          ],
          [
            2,
            [12, 13],
          ],
        ],
      );
    });

    test('6 players: top 4 play, bottom 2 sit out and place last', () {
      final b = bracket(6);
      final round = b.buildFirstRound(number: 4, pointsTotal: 21);
      expect(round.matches.length, 1);
      expect(round.resting, [14, 15]);
      scoreAll(round, teamAWins: false);
      expect(
        [
          for (final p in b.placements([round])!) [p.place, p.playerIds],
        ],
        [
          [
            1,
            [12, 13],
          ],
          [
            2,
            [10, 11],
          ],
          [
            3,
            [14],
          ],
          [
            4,
            [15],
          ],
        ],
      );
    });

    test('13 players: bracket for 1-8, one match for 9-12, one sits out', () {
      final b = bracket(13);
      final semis = b.buildFirstRound(number: 1, pointsTotal: 21);
      expect(semis.matches.length, 3);
      expect(semis.matches[2].teamA, [18, 19]);
      expect(semis.matches[2].teamB, [20, 21]);
      expect(semis.matches[2].label, 'Match for 5th place');
      expect(semis.resting, [22]);
      scoreAll(semis);

      final finals = b.buildFinalsRound(semis, number: 2, pointsTotal: 21);
      expect(finals.matches.length, 2);
      // The 9-12 block is done after its single match.
      expect(finals.resting, [18, 19, 20, 21, 22]);
      scoreAll(finals);
      final places = b.placements([semis, finals])!;
      expect([for (final p in places) p.place], [1, 2, 3, 4, 5, 6, 7]);
      expect(places[4].playerIds, [18, 19]);
      expect(places[5].playerIds, [20, 21]);
      expect(places[6].playerIds, [22]);
    });

    test('16 players: two brackets, places 1-4 and 5-8', () {
      final b = bracket(16);
      final semis = b.buildFirstRound(number: 1, pointsTotal: 21);
      expect(semis.matches.length, 4);
      expect(semis.matches[2].label, 'Semifinal · places 5–8');
      scoreAll(semis);
      final finals = b.buildFinalsRound(semis, number: 2, pointsTotal: 21);
      expect(
        [for (final m in finals.matches) m.label],
        [
          'Final for 1st place',
          'Match for 3rd place',
          'Final for 5th place',
          'Match for 7th place',
        ],
      );
    });

    for (var n = Tournament.minPlayers; n <= Tournament.maxPlayers; n++) {
      test('$n players: everyone gets exactly one place', () {
        final b = bracket(n);
        final first = b.buildFirstRound(number: 1, pointsTotal: 21);
        scoreAll(first);
        final rounds = [first];
        if (b.hasFinalsRound) {
          final finals = b.buildFinalsRound(first, number: 2, pointsTotal: 21);
          scoreAll(finals);
          rounds.add(finals);
        }
        for (final r in rounds) {
          final seen = [...r.resting, for (final m in r.matches) ...m.playerIds]
            ..sort();
          expect(seen, [for (var i = 0; i < n; i++) 10 + i]);
          expect(r.matches.length, lessThanOrEqualTo(n ~/ 4));
        }
        final places = b.placements(rounds)!;
        expect([for (final p in places) ...p.playerIds]..sort(), [
          for (var i = 0; i < n; i++) 10 + i,
        ]);
        expect([
          for (final p in places) p.place,
        ], List.generate(places.length, (i) => i + 1));
      });
    }

    test('ordinals', () {
      expect([1, 2, 3, 4, 11, 12, 13, 21, 22].map(ordinal).toList(), [
        '1st',
        '2nd',
        '3rd',
        '4th',
        '11th',
        '12th',
        '13th',
        '21st',
        '22nd',
      ]);
    });
  });

  group('controller', () {
    test('finals are seeded from the leaderboard order', () {
      final c = played(8, rounds: 3);
      final order = [for (final s in c.standings) s.player.id];
      expect(c.canStartPlayoffs, isTrue);
      c.startPlayoffs();
      final p = c.tournament!.playoffs!;
      expect(p.seeds, order);
      expect(p.rounds.single.matches[0].teamA, order.sublist(0, 2));
      expect(p.rounds.single.matches[1].teamB, order.sublist(6, 8));
      expect(c.canStartNextRound, isFalse);
      expect(c.canStartPlayoffs, isFalse);
    });

    test('finals need a fully scored current round', () {
      final c = TournamentController(InMemoryStore(), seed: 5)
        ..startTournament([for (var i = 0; i < 8; i++) 'P$i'], 21);
      expect(c.canStartPlayoffs, isFalse);
      c.setScore(0, 0, 11);
      expect(c.canStartPlayoffs, isFalse);
      c.setScore(0, 1, 11);
      expect(c.canStartPlayoffs, isTrue);
    });

    test('an untouched current round is dropped when finals start', () {
      final c = played(8, rounds: 2);
      c.startNextRound();
      expect(c.tournament!.rounds.length, 3);
      expect(c.canStartPlayoffs, isTrue);
      c.startPlayoffs();
      expect(c.tournament!.rounds.length, 2);
      expect(c.tournament!.playoffs!.rounds.single.number, 3);
    });

    test('finals points do not change the leaderboard', () {
      final c = played(8, rounds: 2);
      final before = [for (final s in c.standings) (s.player.id, s.points)];
      c.startPlayoffs();
      c.setScore(2, 0, 21);
      c.setScore(2, 1, 0);
      expect([for (final s in c.standings) (s.player.id, s.points)], before);
    });

    test('finals matches cannot be drawn', () {
      final c = played(8)..setPointsPerRound(24);
      c.startPlayoffs();
      expect(c.tournament!.playoffs!.rounds[0].pointsTotal, 24);
      expect(() => c.setScore(1, 0, 12), throwsArgumentError);
      c.setScore(1, 0, 13);
      expect(c.tournament!.playoffs!.rounds[0].matches[0].scoreB, 11);
    });

    test('full run: semifinals, finals, placement, finish', () {
      final c = played(8, rounds: 2);
      c.startPlayoffs();
      final seeds = c.tournament!.playoffs!.seeds;
      expect(c.canAdvancePlayoffs, isFalse);
      c.setScore(2, 0, 15);
      c.setScore(2, 1, 6);
      expect(c.canAdvancePlayoffs, isTrue);
      expect(c.playoffsComplete, isFalse);
      c.advancePlayoffs();
      expect(c.canAdvancePlayoffs, isFalse);
      expect(c.tournament!.allRounds.length, 4);
      expect(c.placements, isNull);

      c.setScore(3, 0, 10);
      c.setScore(3, 1, 20);
      expect(c.playoffsComplete, isTrue);
      expect(
        [for (final p in c.placements!) p.playerIds],
        [
          [seeds[6], seeds[7]],
          [seeds[0], seeds[1]],
          [seeds[2], seeds[3]],
          [seeds[4], seeds[5]],
        ],
      );
    });

    test('correcting a semifinal replaces only the affected finals', () {
      final c = played(8, rounds: 2);
      c.startPlayoffs();
      final seeds = c.tournament!.playoffs!.seeds;
      c.setScore(2, 0, 15);
      c.setScore(2, 1, 15);
      c.advancePlayoffs();
      c.setScore(3, 0, 15);
      c.setScore(3, 1, 15);
      expect(c.playoffsComplete, isTrue);

      // Same winner, different score: finals untouched.
      c.setScore(2, 0, 20);
      expect(c.playoffsComplete, isTrue);

      // Winner flips: both finals matches get new teams and lose scores.
      c.setScore(2, 0, 5);
      final finals = c.tournament!.playoffs!.rounds[1];
      expect(finals.matches[0].teamA, [seeds[2], seeds[3]]);
      expect(finals.matches[1].teamA, [seeds[0], seeds[1]]);
      expect(finals.hasAnyScore, isFalse);
      expect(c.playoffsComplete, isFalse);

      // Clearing a semifinal removes the finals round.
      c.clearScore(2, 1);
      expect(c.tournament!.playoffs!.rounds.length, 1);
    });

    test('cancelling returns to normal rounds', () {
      final c = played(8, rounds: 2);
      c.startPlayoffs();
      c.setScore(2, 0, 15);
      c.cancelPlayoffs();
      expect(c.tournament!.playoffs, isNull);
      expect(c.tournament!.allRounds.length, 2);
      expect(c.canStartNextRound, isTrue);
    });

    test('finals survive a reload', () async {
      final store = InMemoryStore();
      final c = played(13, rounds: 2, store: store);
      c.startPlayoffs();
      for (var m = 0; m < 3; m++) {
        c.setScore(2, m, 15);
      }
      c.advancePlayoffs();
      c.setScore(3, 0, 4);

      final restored = TournamentController(store);
      await restored.load();
      expect(restored.tournament!.toJson(), c.tournament!.toJson());
      expect(restored.tournament!.playoffs!.rounds[1].matches[0].scoreB, 17);
      expect(
        restored.tournament!.playoffs!.rounds[1].matches[0].label,
        'Final for 1st place',
      );
    });

    test('points change applies to an unscored finals round', () {
      final c = played(8);
      c.startPlayoffs();
      c.setPointsPerRound(32);
      expect(c.tournament!.playoffs!.rounds[0].pointsTotal, 32);
      expect(c.tournament!.rounds[0].pointsTotal, 21);
    });
  });
}
