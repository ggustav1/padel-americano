# Release checklist: App Store and Google Play

What is already done, and what needs you (accounts, payments, signing keys,
uploads). Work top to bottom; Android and iOS are independent of each other.

Facts about store rules and fees below are from memory, not checked against
the stores today. Each one is marked **(verify)**.

## Already done

| Area | State |
| --- | --- |
| App ID | `com.vingtoft.padelamericano` on both platforms |
| Version | `1.0.0+1` in `pubspec.yaml` |
| Display name | "Padel Americano" (iOS, Android, web) |
| App icon | Generated for iOS, Android (adaptive) and web from `assets/icon/` |
| Android release build | `flutter build apk` and `flutter build appbundle` both succeed |
| Android signing | `android/app/build.gradle.kts` reads `android/key.properties`; falls back to the debug key when the file is missing |
| Android permissions | None (no INTERNET permission in the release APK) |
| iOS project settings | iPhone only, portrait only, export-compliance flag set. **Not built: Xcode is not installed** |
| Store text | `store/listing.md` |
| Privacy policy | `store/privacy-policy.md` and `.html` (needs your contact email and hosting) |
| Screenshots and graphics | `store/screenshots/`, `store/graphics/` |
| Tooling on this Mac | Flutter (Homebrew), Android SDK at `~/homebrew/share/android-commandlinetools`, Temurin JDK 17; Android SDK licenses accepted |

Decisions I made that you may want to change **before** the first upload:

- **iPhone only.** iPad can be added in a later version, but cannot be removed
  once released. To include iPad now, set `TARGETED_DEVICE_FAMILY = "1,2"` in
  `ios/Runner.xcodeproj/project.pbxproj` (3 places) and add 13" iPad
  screenshots.
- **Portrait only** on both platforms.
- **App ID** is permanent after registration.

## 1. Shared preparation (15 min)

1. Decide the contact email shown publicly on both stores.
2. Put it in `store/privacy-policy.md` and `store/privacy-policy.html`
   (replace `YOUR-CONTACT-EMAIL`).
3. Host `store/privacy-policy.html` at a public URL (GitHub Pages, your own
   site, anything that stays up). Both stores require the URL.
4. Commit the work. Nothing is committed yet; branch `feature/americano-mvp`.

## 2. Google Play

### 2.1 Account

1. Register at <https://play.google.com/console/signup>. One-time fee of
   USD 25 **(verify)**; identity verification can take a few days.
2. **Personal accounts must run a closed test before production**: at least
   12 testers opted in for 14 consecutive days **(verify the current
   numbers)**. Organisation accounts are exempt but need a D-U-N-S number.
   Plan for this: it is the longest lead time on the Android side.

### 2.2 Upload key (you create this; I have not created any keys)

```sh
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA \
  -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` (git-ignored):

```properties
storePassword=<password from keytool>
keyPassword=<password from keytool>
keyAlias=upload
storeFile=/Users/<you>/upload-keystore.jks
```

Back up the keystore and passwords somewhere safe. With Play App Signing
(default) a lost upload key can be reset by Google, but it takes a support
request.

### 2.3 Build

```sh
flutter build appbundle --release
# -> build/app/outputs/bundle/release/app-release.aab
```

Check it is signed with your key, not the debug key:

```sh
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

The owner must be what you entered in `keytool`, not "Android Debug".

### 2.4 Play Console

1. Create app: name "Padel Americano", default language English, App, Free.
2. **App content**: privacy policy URL; ads: no; app access: no login;
   content rating questionnaire (all "no"); target audience 13+ is simplest;
   data safety: no data collected or shared.
3. **Store listing**: texts from `store/listing.md`, icon
   `store/graphics/play-icon-512.png`, feature graphic, phone screenshots
   from `store/screenshots/android-phone/`.
4. **Testing → Closed testing**: create a track, upload the `.aab`, add
   tester emails, share the opt-in link. Accept Play App Signing when asked.
5. After the test period: **Apply for production**, then create a production
   release from the same build.

## 3. Apple App Store

### 3.1 Account and tools

1. Enrol at <https://developer.apple.com/programs/enroll/>. USD 99 per year
   **(verify)**. Individual enrolment is usually approved within 48 hours.
2. Install **Xcode** from the Mac App Store (large download; this Mac only has
   the Command Line Tools). Then:

   ```sh
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   flutter doctor
   ```

   Follow anything `flutter doctor` still reports for iOS (for example
   CocoaPods: `brew install cocoapods`).

### 3.2 First iOS build (unverified until now)

```sh
flutter build ios --release --no-codesign
```

If this fails, give me the error; the iOS project has never been compiled on
this machine.

### 3.3 Signing

1. `open ios/Runner.xcworkspace`
2. Runner target → **Signing & Capabilities** → sign in with your Apple ID,
   choose your Team, keep "Automatically manage signing" on. Xcode registers
   the bundle ID `com.vingtoft.padelamericano` and creates the certificates.
3. Run once on your iPhone or a simulator and play a few rounds.

### 3.4 App Store Connect

1. <https://appstoreconnect.apple.com> → Apps → **New App**: iOS, name
   "Padel Americano" (if taken, see alternatives in `store/listing.md`),
   bundle ID from the list, SKU e.g. `padelamericano`.
2. Build and upload:

   ```sh
   flutter build ipa --release
   # -> build/ios/ipa/*.ipa
   ```

   Upload with the **Transporter** app (Mac App Store), or
   `open build/ios/archive/Runner.xcarchive` → Distribute App.
3. Fill in: texts from `store/listing.md`, screenshots from
   `store/screenshots/ios-6.9/`, privacy policy URL, support URL,
   App Privacy = "Data Not Collected", age rating (all "none"), price Free.
4. Optional but recommended: add yourself as an internal **TestFlight**
   tester and install the build on your phone first.
5. Select the build and **Submit for Review**. Review usually takes 1–3 days
   **(verify)**.

## 4. Later releases

1. Bump `version:` in `pubspec.yaml` (e.g. `1.0.1+2`). The number after `+`
   must increase for every upload to either store.
2. `flutter test`, then rebuild (`appbundle` / `ipa`) and upload.

## 5. Things I could not do or verify

- Any iOS build or run (no Xcode).
- Running the app on an Android device or emulator: the release APK builds
  and its manifest is correct, but nobody has launched it yet. To try it:
  `flutter install --release` with an Android phone connected over USB, or
  copy `build/app/outputs/flutter-apk/app-release.apk` to the phone.
- Whether the name "Padel Americano" is free on the App Store.
- Current store fees, review times and Google's tester requirement.
