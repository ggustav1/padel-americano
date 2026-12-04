import 'package:flutter_test/flutter_test.dart';
import 'package:padel_americano/logic/standings.dart';
import 'package:padel_americano/models.dart';
import 'package:padel_americano/storage.dart';
import 'package:padel_americano/tournament_controller.dart';

const names4 = ['Anna', 'Bo', 'Carl', 'Dea'];
const names6 = ['Anna', 'Bo', 'Carl', 'Dea', 'Erik', 'Freja'];

TournamentController started(List<String> names, {KeyValueStore? store}) =>
    TournamentController(store ?? InMemoryStore(), seed: 1)
      ..startTournament(names, 21);

Standing standingOf(TournamentController c, int id) =>
    c.standings.firstWhere((s) => s.player.id == id);

void main() {
  group('scoring', () {
    test('other team gets the remainder of the round total', () {
      final c = started(names4);
      c.setScore(0, 0, 15);
      final m = c.tournament!.rounds[0].matches[0];
      expect(m.scoreA, 15);
      expect(m.scoreB, 6);
    });

    test('rejects scores outside 0..total', () {
      final c = started(names4);
      expect(() => c.setScore(0, 0, 22), throwsRangeError);
      expect(() => c.setScore(0, 0, -1), throwsRangeError);
    });

    test('players get their team points and win/loss', () {
      final c = started(names4);
      c.setScore(0, 0, 15);
      final m = c.tournament!.rounds[0].matches[0];
      for (final id in m.teamA) {
        final s = standingOf(c, id);
        expect((s.points, s.played, s.wins, s.losses), (15, 1, 1, 0));
      }
      for (final id in m.teamB) {
        final s = standingOf(c, id);
        expect((s.points, s.played, s.wins, s.losses), (6, 1, 0, 1));
      }
    });

    test('editing an earlier round recalculates the leaderboard', () {
      final c = started(names4);
      c.setScore(0, 0, 15);
      c.startNextRound();
      c.setScore(1, 0, 10);
      final a0 = c.tournament!.rounds[0].matches[0].teamA[0];
      final before = standingOf(c, a0).points;

      c.setScore(0, 0, 5);
      expect(standingOf(c, a0).points, before - 10);
      expect(c.tournament!.rounds[0].matches[0].scoreB, 16);
    });

    test('clearing a score removes it from the standings', () {
      final c = started(names4);
      c.setScore(0, 0, 15);
      c.clearScore(0, 0);
      expect(c.standings.every((s) => s.played == 0 && s.points == 0), isTrue);
      expect(c.canStartNextRound, isFalse);
    });
  });

  group('rounds', () {
    test('next round requires all scores of the current round', () {
      final c = started([...names6, 'Gry', 'Hans']);
      expect(c.tournament!.rounds[0].matches.length, 2);
      expect(c.canStartNextRound, isFalse);
      c.setScore(0, 0, 11);
      expect(c.canStartNextRound, isFalse);
      c.startNextRound();
      expect(c.tournament!.rounds.length, 1);
      c.setScore(0, 1, 11);
      expect(c.canStartNextRound, isTrue);
      c.startNextRound();
      expect(c.tournament!.rounds.length, 2);
    });

    test('no new rounds once finished, until reopened', () {
      final c = started(names4);
      c.setScore(0, 0, 11);
      c.setFinished(true);
      expect(c.canStartNextRound, isFalse);
      c.setFinished(false);
      expect(c.canStartNextRound, isTrue);
    });
  });

  group('points per round', () {
    test('applies to the current round when it has no scores yet', () {
      final c = started(names4);
      c.setPointsPerRound(32);
      expect(c.tournament!.rounds[0].pointsTotal, 32);
      c.setScore(0, 0, 20);
      expect(c.tournament!.rounds[0].matches[0].scoreB, 12);
    });

    test('applies to upcoming rounds only once scoring has begun', () {
      final c = started(names4);
      c.setScore(0, 0, 15);
      c.setPointsPerRound(32);
      expect(c.tournament!.rounds[0].pointsTotal, 21);
      expect(c.tournament!.rounds[0].matches[0].scoreB, 6);
      c.startNextRound();
      expect(c.tournament!.rounds[1].pointsTotal, 32);
      // Earlier rounds are still edited against their own total.
      c.setScore(0, 0, 21);
      expect(c.tournament!.rounds[0].matches[0].scoreB, 0);
    });

    test('rejects out-of-range totals', () {
      final c = started(names4);
      expect(() => c.setPointsPerRound(0), throwsRangeError);
      expect(() => c.setPointsPerRound(1000), throwsRangeError);
    });
  });

  group('leaderboard ranking', () {
    Tournament manual(List<(List<int>, List<int>, int, int)> matches, int n) {
      final t = Tournament(
        players: [for (var i = 0; i < n; i++) Player(id: i, name: 'P$i')],
        pointsPerRound: 21,
        seed: 0,
      );
      for (final (a, b, sa, sb) in matches) {
        t.rounds.add(
          Round(
            number: t.rounds.length + 1,
            pointsTotal: sa + sb,
            matches: [
              Match(court: 1, teamA: a, teamB: b, scoreA: sa, scoreB: sb),
            ],
            resting: [],
          ),
        );
      }
      return t;
    }

    test('ranks by average, so resting is not punished', () {
      // P4 plays once and scores 15 (avg 15). P0 plays twice: 12 + 12 = 24
      // total (avg 12). P4 must rank ahead despite fewer total points.
      final t = manual([
        ([0, 1], [2, 3], 12, 9),
        ([0, 2], [4, 1], 12, 15), // P4 avg 15
      ], 5);
      final s = computeStandings(t);
      final p4 = s.firstWhere((x) => x.player.id == 4);
      final p0 = s.firstWhere((x) => x.player.id == 0);
      expect(p0.points, greaterThan(p4.points));
      expect(p4.rank, lessThan(p0.rank));
      expect(p4.average, 15);
      expect(p0.average, 12);
    });

    test('level players share a rank; unplayed players come last', () {
      final t = manual([
        ([0, 1], [2, 3], 12, 9),
      ], 5);
      final s = computeStandings(t);
      expect([for (final x in s) x.rank], [1, 1, 3, 3, 5]);
      expect(s.last.player.id, 4);
    });

    test('draws are counted', () {
      final t = manual([
        ([0, 1], [2, 3], 12, 12),
      ], 4);
      final s = computeStandings(t);
      expect(s.every((x) => x.draws == 1 && x.rank == 1), isTrue);
    });
  });

  group('persistence', () {
    test('tournament is restored after reload', () async {
      final store = InMemoryStore();
      final c = started(names6, store: store);
      c.setScore(0, 0, 13);
      c.startNextRound();
      c.setPointsPerRound(24);
      c.renamePlayer(0, 'Annika');

      final restored = TournamentController(store);
      await restored.load();
      expect(restored.tournament!.toJson(), c.tournament!.toJson());
      expect(restored.tournament!.players[0].name, 'Annika');
      expect(restored.tournament!.rounds[0].matches[0].scoreA, 13);

      // Scheduling continues identically after a restore.
      restored.setScore(1, 0, 10);
      c.setScore(1, 0, 10);
      restored.startNextRound();
      c.startNextRound();
      expect(
        restored.tournament!.rounds[2].toJson(),
        c.tournament!.rounds[2].toJson(),
      );
    });

    test('reset clears the tournament but remembers the last setup', () async {
      final store = InMemoryStore();
      final c = started(names6, store: store);
      c.setPointsPerRound(24);
      c.reset();
      expect(c.tournament, isNull);

      final restored = TournamentController(store);
      await restored.load();
      expect(restored.tournament, isNull);
      expect(restored.lastNames, names6);
      expect(restored.lastPoints, 21);
    });

    test('corrupt saved data falls back to setup', () async {
      final store = InMemoryStore()
        ..data[TournamentController.tournamentKey] = '{not json';
      final c = TournamentController(store);
      await c.load();
      expect(c.tournament, isNull);
    });
  });

  test('player count limits are enforced', () {
    final c = TournamentController(InMemoryStore());
    expect(() => c.startTournament(['a', 'b', 'c'], 21), throwsArgumentError);
    expect(
      () => c.startTournament(List.generate(25, (i) => 'p$i'), 21),
      throwsArgumentError,
    );
  });
}
