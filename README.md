# Padel Americano

Flutter app for running a padel Americano or Mexicano tournament on one
device. No
accounts, no network: the active tournament is auto-saved locally.

## Features

- Two formats, chosen at setup: Americano (partners rotate) and Mexicano
  (paired by leaderboard position).
- 4–24 players. Courts = players / 4 (rounded down); extra players rest,
  rotated so everyone rests equally often.
- Rounds are generated one at a time and can continue for as long as you like.
- Enter one team's score; the other team gets the rest of the round's points.
- Scores of earlier rounds can be corrected at any time.
- Points per round can be changed between rounds.
- Leaderboard ranked by average points per match (then total points, wins).

## Finals (optional)

`lib/logic/playoffs.dart`

After any fully scored round, "Start finals instead" seeds teams from the
leaderboard: 1st + 2nd, 3rd + 4th, and so on.

- Players are split by rank into blocks of 8. In each block 1+2 play 3+4 and
  5+6 play 7+8 (semifinals); the winners then meet in the final and the losers
  play for the place below.
- A leftover block of 4 plays a single match (1+2 v 3+4); a leftover 1–3
  players sit out and place last.
- The finals decide the final placement. Their points are not added to the
  leaderboard, and a finals match cannot end in a draw.
- Correcting a semifinal so that another team advances replaces the affected
  finals matches. Finals can be cancelled from the menu.

## Scheduling

`lib/logic/scheduler.dart`

### Mexicano

The first round is random. After that the non-resting players are taken in
leaderboard order, four per court (court 1 gets ranks 1–4), and on each court
1st + 4th play 2nd + 3rd. Extra players rest in fair rotation.

### Americano

- **4k and 4k+1 players** (4, 5, 8, 9, 12, ...): round-robin partner schedule.
  Everyone partners everyone exactly once per cycle of `n-1` (or `n`) rounds.
- **Other counts** (6, 7, 10, 11, ...): no perfect schedule exists, so resting
  is rotated fairly and a local search minimises repeated partners first and
  repeated opponents second.

## Structure

| Path | Purpose |
| --- | --- |
| `lib/models.dart` | Player, Match, Round, Tournament (+ JSON) |
| `lib/logic/` | Scheduler and leaderboard calculation |
| `lib/tournament_controller.dart` | App state and auto-save |
| `lib/storage.dart` | Local key-value storage (`shared_preferences`) |
| `lib/ui/` | Setup, round and leaderboard screens |

## Run

```sh
flutter run -d chrome        # web preview
flutter test                 # unit and widget tests
flutter analyze
```

## Web deploy

The web app is hosted on GitHub Pages from the `gh-pages` branch:
<https://ggustav1.github.io/padel-americano/> (privacy policy at
`/privacy.html`). To publish the current commit:

```sh
tool/deploy_web.sh
```

## Release

```sh
flutter build appbundle --release   # Google Play
flutter build ipa --release         # App Store (needs Xcode)
```

See `docs/RELEASE.md` for the full store checklist and `store/` for listing
text, privacy policy, screenshots and graphics.
