# Development signing key

`aurix-dev.keystore` signs every development APK, so each new build installs
over the previous one and keeps the app's data. CI copies it to
`~/.android/debug.keystore` before `flutter build apk`.

- Store and key password: `android`, alias `androiddebugkey` (the standard
  Android debug values).
- Development only. Before V1 a separate release key is created and kept in
  GitHub Secrets, never in the repo.
- Keep this repository private.
