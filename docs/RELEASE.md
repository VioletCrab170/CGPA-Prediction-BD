# Release guide

Steps to take a build from this repository to the Google Play Store. Do the
one-time setup once, then follow the checklist for every release.

## One-time setup

### 1. Choose the application ID

The ID is currently `com.cgpapredictor.cgpa_predictor_bd` (pro adds `.pro`).
Once an app is published, its ID can never change. Pick your final one now,
for example `com.yourname.cgpapredictor`, and change it in:

- `android/app/build.gradle.kts` → `namespace` and `applicationId`
- `android/app/src/main/kotlin/.../MainActivity.kt` → move the file to the new
  package folder and update its `package` line
- iOS: the bundle identifier in Xcode (Runner target → Signing & Capabilities)

Then run `flutter clean` and build once to confirm.

### 2. Create an upload key

```bash
keytool -genkey -v -keystore C:/Users/you/keys/cgpa-predictor-upload.jks ^
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Store the `.jks` file and both passwords somewhere safe, outside the
repository. If you lose them, you can't publish updates without going through
Google support. Then:

```bash
copy android\key.properties.example android\key.properties
```

and fill in the four values. `key.properties`, `*.jks` and `*.keystore` are
git-ignored. Without `key.properties`, release builds silently fall back to
the debug key, which Play will reject.

Turn on **Play App Signing** when creating the app in Play Console. Google
then holds the real app signing key, and your upload key can be reset if it's
lost.

### 3. AdMob (ads edition only)

1. Create an AdMob account and add the app (Android, and iOS later).
2. Create two ad units: an **adaptive banner** and an **interstitial**.
3. Replace Google's test IDs:
   - App ID in `android/app/src/main/AndroidManifest.xml`
     (`com.google.android.gms.ads.APPLICATION_ID`) and in
     `ios/Runner/Info.plist` (`GADApplicationIdentifier`).
   - Ad unit IDs in `lib/ads/ad_service.dart` → `AdIds`.
4. Never click your own live ads. Test on your phone with test IDs, or
   register it as a test device in AdMob.
5. Set up the consent message (GDPR/US states) under **Privacy & messaging**
   in AdMob. The app already shows the UMP form where it's required.
6. Add an `app-ads.txt` file to your developer website once you have one.

The pro edition contains no ad configuration that runs, so none of this
applies to it.

### 4. Play Console listing

For each edition, create a separate app: "CGPA Predictor" (free with ads) and
"CGPA Predictor Pro" (paid or free, no ads). You'll need:

- Icon: `assets/branding/play_store_icon_512.png`
- Feature graphic 1024×500 and at least two phone screenshots
- Privacy policy URL. Say that course data stays on the device, and (ads
  edition) that AdMob may collect device identifiers for ads.
- Data safety form: for the ads edition, declare advertising ID / device
  identifiers collected by AdMob. The pro edition collects nothing.
- Content rating questionnaire, target audience (13+ is typical for
  university students), and the "Contains ads" flag for the ads edition only.

## Every release

1. **Version.** Bump `version:` in `pubspec.yaml`. The part after `+` is the
   version code and must go up on every upload: `1.0.1+2`, `1.1.0+3`, …
2. **Changelog.** Move the **Unreleased** notes in `CHANGELOG.md` under the
   new version with today's date.
3. **Checks.**
   ```bash
   flutter analyze
   flutter test
   flutter test --dart-define=ADS=false
   ```
4. **Build both bundles.**
   ```bash
   flutter build appbundle --release --flavor ads
   flutter build appbundle --release --flavor pro
   ```
   Output: `build/app/outputs/bundle/<flavor>Release/app-<flavor>-release.aab`.
5. **Smoke test on a real phone.** Release builds are shrunk by R8, and that
   has already caused one launch crash that debug builds hid. Install the
   release APK, open it, add a course, finish a semester, switch university,
   and toggle dark mode:
   ```bash
   flutter build apk --release --split-per-abi --flavor ads
   adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-ads-release.apk
   adb logcat -b crash
   ```
6. **Upload** each `.aab` to its Play Console app, internal testing track
   first, then production.
7. **Tag** the release commit:
   ```bash
   git tag -a v1.0.1 -m "v1.0.1"
   git push origin v1.0.1
   ```
   and create a GitHub release from the tag with the changelog notes.

## iOS (not set up yet)

The iOS project builds the ads edition only. Before an App Store release you
need a Mac with Xcode, an Apple Developer account, a final bundle ID, the
real `GADApplicationIdentifier`, and an Xcode scheme and configuration per
edition if Pro should ship on iOS too.
