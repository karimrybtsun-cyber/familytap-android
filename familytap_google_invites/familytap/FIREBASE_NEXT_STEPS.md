# FamilyTap — Firebase deployment

## Google sign-in
1. Firebase Console → Authentication → Sign-in method → Google → Enable.
2. Add SHA-1 and SHA-256 for the certificate used to sign the APK.
3. Download a fresh `google-services.json` into `android/app/`.
4. Supply the Web OAuth client ID with `--dart-define=GOOGLE_SERVER_CLIENT_ID=...` if required.

## Firestore
- Create/enable Cloud Firestore in project `familytap-75685`.
- Deploy rules: `firebase deploy --only firestore:rules`.

## HTTPS invitation links
- Hosting domain: `https://familytap-75685.web.app`.
- Deploy: `firebase deploy --only hosting`.
- Replace `REPLACE_WITH_RELEASE_SHA256_FINGERPRINT` in `public/.well-known/assetlinks.json` with the actual SHA-256 signing-certificate fingerprint, then redeploy hosting. Until this is done, Android may open the landing page instead of the app; the page provides a custom-scheme fallback.

## Shared tasks
- Sign in, open Family, and tap the family card to select the shared task space.
- Only one family is active at a time. The first connection migrates local tasks; switching to another family does not copy the previous family's tasks into it.
- Tasks are stored in SQLite and mirrored to Firestore. Other family members receive real-time updates.
- Tap “Отключить общие задачи” to return to local-only mode.

## Build and verify
```sh
flutter pub get
flutter analyze
flutter test
firebase deploy --only firestore:rules,hosting
flutter build apk --release --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID
```
