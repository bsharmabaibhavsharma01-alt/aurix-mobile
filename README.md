# AURIX Life Assistant (mobile)

A personal AI life assistant for Android and iPhone, built with Flutter.
Black background, deep purple and neon cyan accents.

Blueprint (architecture, stack, roadmap): https://claude.ai/artifact/6NzVowKhZzrPHnrWRbgWW9

## How a build happens

1. Code is pushed to `main`.
2. GitHub Actions (`.github/workflows/build.yml`) analyzes the code, runs the
   tests, takes screenshots at four phone sizes and builds the Android APK.
3. The APK is published on the **Releases** page as `AURIX-0.1.<n>.apk`.
4. The run's report (step results, logs, screenshots) is pushed to the
   `ci-report` branch.

Add `[ios]` to a commit message to also build an unsigned iPhone version. It is kept as a run artifact on the Actions tab, not on Releases, so Releases only lists Android APKs.

## Install on an Android phone

1. On the phone, open this repo's **Releases** page (signed in to GitHub).
2. Download the newest `AURIX-0.1.<n>.apk` and open it.
3. The first time, allow **Install unknown apps** for your browser.

Every build is signed with the same development key
(`tooling/signing/`), so a new APK installs over the old one and keeps data.

## iPhone

The same code builds for iOS. An iPhone only installs apps signed by Apple:
either sign the unsigned `.ipa` with a free Apple ID through AltStore or
SideStore (re-sign every 7 days), or use a paid Apple Developer account and
TestFlight.

## Project layout

```text
lib/
  app/        root widget, theme, build info
  core/       shared widgets now; AI, safety, memory and data engines later
  features/   one folder per feature (splash, home, ...)
test/         unit, widget and screenshot (golden) tests
assets/       fonts (Orbitron, Inter; SIL Open Font License) and icon art
tooling/      icon generator, development signing key
docs/         dev log, feature tracker, devices
```

## Run locally (optional)

```bash
flutter pub get
flutter test --exclude-tags golden
flutter run
```
