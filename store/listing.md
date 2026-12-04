# Store listing text

Copy-paste text for App Store Connect and Google Play Console. Character
limits are noted per field.

## Name

- **App Store name (30):** `Padel Americano`
- **Google Play title (30):** `Padel Americano`

The name may already be taken on the App Store (names must be unique there).
Fallbacks: `Padel Americano Tournament`, `Americano: Padel Tournaments`.

## Short texts

- **App Store subtitle (30):** `Tournaments, scores & finals`
- **Google Play short description (80):**
  `Padel Americano and Mexicano tournaments: fair rounds, leaderboard and finals.`
- **App Store promotional text (170):**
  `Set up a padel Americano in seconds. Fair partner rotation, quick score entry, a live leaderboard and optional finals. No account, no ads, works offline.`

## Keywords (App Store, 100 characters, comma separated)

```
padel,americano,tournament,score,scoreboard,leaderboard,tennis,turnering,mexicano,match,court
```

## Description (both stores)

```
Padel Americano runs your Americano or Mexicano tournament from start to finish, right on your phone.

Add the players, choose how many points each round is played to, and start. The app decides who plays with and against whom, so everyone gets to partner with everyone.

TWO FORMATS
• Americano: partners rotate so everyone plays with and against each other
• Mexicano: after a random first round, players are matched by leaderboard position, so matches get more even

FAIR ROUNDS
• 4 to 24 players, on as many courts as you have groups of four
• With extra players, sitting out is rotated evenly

QUICK SCORING
• Tap a score and pick the points – the other team's score is filled in for you
• Correct any earlier round at any time
• Change the points per round between rounds

LIVE LEADERBOARD
• Ranked by average points per match, so sitting out never costs you
• Matches played, wins and total points for every player

FINALS
• Finish with semifinals and finals seeded from the leaderboard: 1st + 2nd play 3rd + 4th, and so on
• Final placement for every team

PRIVATE AND SIMPLE
• No account, no ads, no tracking
• Works without an internet connection
• Your tournament is saved on your device, so nothing is lost if the app closes
```

## Categories and rating

| Field | Value |
| --- | --- |
| Primary category | Sports |
| Price | Free |
| Age rating | 4+ (App Store) / Everyone (Play). Answer "none" to every content question. |
| Contains ads | No |
| In-app purchases | No |
| Sign-in required | No (no demo account needed for review) |

## Privacy answers

- **App Store "App Privacy":** Data Not Collected.
- **Google Play "Data safety":** No data collected, no data shared.
- **Export compliance (App Store):** no non-exempt encryption (already declared
  in `ios/Runner/Info.plist`).
- **Privacy policy URL:** host `store/privacy-policy.html` somewhere public and
  paste the URL. Required by both stores.

## Support

Both stores need a support contact: an email address, and on the App Store
also a support URL (the privacy policy page or a simple page is enough).

## Assets in this repo

| Asset | Path |
| --- | --- |
| iPhone 6.9" screenshots, 1290×2796 | `store/screenshots/ios-6.9/` |
| Android phone screenshots, 1080×1920 | `store/screenshots/android-phone/` |
| App Store icon, 1024×1024 | `store/graphics/app-store-icon-1024.png` |
| Play icon, 512×512 | `store/graphics/play-icon-512.png` |
| Play feature graphic, 1024×500 | `store/graphics/play-feature-graphic-1024x500.png` |

The screenshots are captured from the web build at phone sizes, so they have
no status bar. They are valid for upload; replace them with device captures
later if you prefer.
