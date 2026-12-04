import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padel_americano/main.dart';
import 'package:padel_americano/storage.dart';
import 'package:padel_americano/tournament_controller.dart';

Future<TournamentController> pumpApp(
  WidgetTester tester, {
  KeyValueStore? store,
}) async {
  // Phone-sized surface.
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final controller = TournamentController(store ?? InMemoryStore(), seed: 3);
  await controller.load();
  await tester.pumpWidget(PadelApp(controller: controller));
  return controller;
}

Future<void> enterPlayers(WidgetTester tester, List<String> names) async {
  for (var i = 0; i < names.length; i++) {
    if (i >= 4) {
      await tester.ensureVisible(find.byKey(const Key('add-player')));
      await tester.tap(find.byKey(const Key('add-player')));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byKey(Key('player-field-$i')));
    await tester.enterText(find.byKey(Key('player-field-$i')), names[i]);
    await tester.pump();
  }
}

Future<void> score(WidgetTester tester, int round, int match, int a) async {
  final box = find.byKey(Key('score-r$round-m$match-A'));
  await tester.ensureVisible(box);
  await tester.tap(box);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('pick-$a')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('start is blocked until four unique players are entered', (
    tester,
  ) async {
    await pumpApp(tester);
    FilledButton start() =>
        tester.widget(find.byKey(const Key('start-tournament')));

    expect(start().onPressed, isNull);
    await enterPlayers(tester, ['Anna', 'Bo', 'Carl']);
    expect(start().onPressed, isNull);
    expect(find.text('Add 1 more player to start'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('player-field-3')), 'anna');
    await tester.pump();
    expect(find.text('Player names must be unique'), findsOneWidget);
    expect(start().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('player-field-3')), 'Dea');
    await tester.pump();
    expect(find.text('4 players · 1 court'), findsOneWidget);
    expect(start().onPressed, isNotNull);
  });

  testWidgets('full flow: play rounds, edit a score, finish, restore', (
    tester,
  ) async {
    final store = InMemoryStore();
    final c = await pumpApp(tester, store: store);

    await enterPlayers(tester, ['Anna', 'Bo', 'Carl', 'Dea', 'Erik', 'Freja']);
    expect(find.text('6 players · 1 court · 2 rest each round'), findsOne);
    await tester.tap(find.byKey(const Key('start-tournament')));
    await tester.pumpAndSettle();

    // Round 1.
    expect(find.text('Round 1'), findsOneWidget);
    expect(find.text('Playing to 21 points'), findsOneWidget);
    expect(find.text('Resting'), findsOneWidget);
    expect(find.text('Enter all scores to continue'), findsOneWidget);
    expect(c.tournament!.rounds.length, 1);

    // No new-tournament button while the tournament is still running.
    await tester.tap(find.byKey(const Key('tab-leaderboard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-tournament')), findsNothing);
    await tester.tap(find.byKey(const Key('tab-rounds')));
    await tester.pumpAndSettle();

    await score(tester, 0, 0, 15);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);

    await tester.tap(find.byKey(const Key('next-round')));
    await tester.pumpAndSettle();
    expect(find.text('Round 2'), findsOneWidget);

    // Change points for the (unscored) current round via the menu.
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Points per round'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('points-32')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('points-save')));
    await tester.pumpAndSettle();
    expect(find.text('Playing to 32 points'), findsOneWidget);

    await score(tester, 1, 0, 20);
    expect(c.tournament!.rounds[1].matches[0].scoreB, 12);

    // Go back and correct round 1; it still plays to 21.
    await tester.tap(find.byKey(const Key('prev-round')));
    await tester.pumpAndSettle();
    expect(find.text('Round 1'), findsOneWidget);
    await score(tester, 0, 0, 10);
    expect(c.tournament!.rounds[0].matches[0].scoreA, 10);
    expect(c.tournament!.rounds[0].matches[0].scoreB, 11);
    await tester.tap(find.byKey(const Key('go-to-latest')));
    await tester.pumpAndSettle();
    expect(find.text('Round 2'), findsOneWidget);

    // Leaderboard reflects the edited scores.
    await tester.tap(find.byKey(const Key('tab-leaderboard')));
    await tester.pumpAndSettle();
    final leader = c.standings.first;
    expect(
      find.descendant(
        of: find.byKey(Key('standing-${leader.player.id}')),
        matching: find.text(leader.average.toStringAsFixed(1)),
      ),
      findsOneWidget,
    );

    // Finish shows the winner.
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish tournament'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('winner-name')), findsOneWidget);
    expect(c.tournament!.finished, isTrue);

    // A fresh app instance on the same storage restores everything.
    final restored = await pumpApp(tester, store: store);
    await tester.pumpAndSettle();
    expect(restored.tournament!.toJson(), c.tournament!.toJson());
    expect(find.byKey(const Key('winner-name')), findsOneWidget);

    // New tournament returns to setup with the names prefilled.
    await tester.tap(find.byKey(const Key('menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New tournament'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete and start new'));
    await tester.pumpAndSettle();
    expect(find.text('Padel Americano'), findsOneWidget);
    expect(find.text('Freja'), findsOneWidget);
    expect(await store.read(TournamentController.tournamentKey), isNull);
  });

  testWidgets('finals: semifinals, finals and final placement', (tester) async {
    final store = InMemoryStore();
    final c = await pumpApp(tester, store: store);
    c.startTournament([for (var i = 1; i <= 8; i++) 'Player$i'], 24);
    await tester.pumpAndSettle();

    // Finals are not offered until the round is scored.
    expect(find.byKey(const Key('start-finals')), findsNothing);
    await score(tester, 0, 0, 14);
    await score(tester, 0, 1, 20);
    await tester.tap(find.byKey(const Key('start-finals')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start finals'));
    await tester.pumpAndSettle();

    expect(find.text('Semifinals'), findsOneWidget);
    expect(find.text('COURT 1 · SEMIFINAL · PLACES 1–4'), findsOneWidget);
    expect(find.byKey(const Key('coverage')), findsNothing);
    final seeds = c.tournament!.playoffs!.seeds;
    String name(int seed) => c.tournament!.playerById(seeds[seed]).name;

    // A drawn score cannot be picked in the finals.
    await tester.tap(find.byKey(const Key('score-r1-m0-A')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('pick-12'))).onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('pick-15')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('advance-finals')))
          .onPressed,
      isNull,
    );
    await score(tester, 1, 1, 4); // 7+8 beat 5+6
    await tester.tap(find.byKey(const Key('advance-finals')));
    await tester.pumpAndSettle();

    expect(find.text('Finals'), findsOneWidget);
    expect(find.text('COURT 1 · FINAL FOR 1ST PLACE'), findsOneWidget);
    expect(find.text('COURT 2 · MATCH FOR 3RD PLACE'), findsOneWidget);
    await score(tester, 2, 0, 16); // 1+2 win the final
    await score(tester, 2, 1, 10); // 5+6 beat 3+4
    await tester.tap(find.byKey(const Key('finish-tournament')));
    await tester.pumpAndSettle();

    expect(c.tournament!.finished, isTrue);
    expect(find.text('Final placement'.toUpperCase()), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('winner-name'))).data,
      '${name(0)} & ${name(1)}',
    );
    Finder place(int n, String names) => find.descendant(
      of: find.byKey(Key('placement-$n')),
      matching: find.text(names),
    );
    expect(place(1, '${name(0)} & ${name(1)}'), findsOneWidget);
    expect(place(2, '${name(6)} & ${name(7)}'), findsOneWidget);
    expect(place(3, '${name(4)} & ${name(5)}'), findsOneWidget);
    expect(place(4, '${name(2)} & ${name(3)}'), findsOneWidget);

    // Restored after a restart, including the final placement.
    await pumpApp(tester, store: store);
    await tester.pumpAndSettle();
    expect(place(1, '${name(0)} & ${name(1)}'), findsOneWidget);

    // The finished leaderboard offers a new tournament, with the names kept.
    await tester.tap(find.byKey(const Key('new-tournament')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete and start new'));
    await tester.pumpAndSettle();
    expect(find.text('Padel Americano'), findsOneWidget);
    expect(find.text('Player1'), findsOneWidget);
    expect(await store.read(TournamentController.tournamentKey), isNull);
  });

  testWidgets('Mexicano can be chosen at setup', (tester) async {
    final c = await pumpApp(tester);
    await enterPlayers(tester, ['Anna', 'Bo', 'Carl', 'Dea']);
    expect(find.textContaining('Partners rotate'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('format-mexicano')));
    await tester.tap(find.byKey(const Key('format-mexicano')));
    await tester.pumpAndSettle();
    expect(find.textContaining('leaderboard position'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-tournament')));
    await tester.pumpAndSettle();
    expect(c.tournament!.format.name, 'mexicano');
    expect(find.text('Mexicano'), findsOneWidget);
    expect(find.byKey(const Key('mexicano-note')), findsOneWidget);
    expect(find.byKey(const Key('coverage')), findsNothing);

    // The choice is remembered for the next setup.
    c.reset();
    await tester.pumpAndSettle();
    expect(find.textContaining('leaderboard position'), findsOneWidget);
  });

  testWidgets('many players and long names fit a small phone', (tester) async {
    final c = await pumpApp(tester);
    tester.view.physicalSize = const Size(320, 568);
    c.startTournament([
      for (var i = 0; i < 23; i++) 'Maximilian Longname Number $i',
    ], 99);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('score-r0-m0-A')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('pick-0')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab-leaderboard')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
