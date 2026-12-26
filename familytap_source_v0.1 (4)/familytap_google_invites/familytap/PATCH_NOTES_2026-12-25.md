# FamilyTap source review — 2026-12-25

## Changes in this patch
- Light-theme task cards now use the active Material color scheme for titles, metadata, controls, and time chips instead of hard-coded white/dark-palette colors.
- The family icon in the app bar now follows the active theme's primary color.
- Natural-language date parsing now recognizes one-time weekdays such as `в пятницу в 18:30`.
- Regression tests were added for weekday parsing and for the existing rule that a weekday without an explicit time is not silently scheduled.

## Important implementation gap
This source archive is a local-only Flutter app. `pubspec.yaml` contains no Firebase Authentication or Cloud Firestore dependencies; the Family screen explicitly says that members and sync are not connected. There is no Firebase options/config file or Firestore security-rules file in the archive. Therefore family invitations and cross-device sync cannot be safely completed from this archive alone: doing so requires the Firebase project configuration and a reviewed security-rules design. No fake/local-only implementation is presented as real sync.

## Validation limitation
The current execution environment does not have the Flutter or Dart SDK installed, so `flutter analyze`, `flutter test`, and APK compilation could not be run here. The source and test changes are included, but they must pass the project's Flutter CI before being treated as a verified release.


## Firebase groundwork added in this revision
- Added FlutterFire dependencies compatible with the project's Flutter 3.35.x baseline.
- Added optional Firebase initialization so the app remains usable in local-only mode until Android Firebase configuration is installed.
- Added phone-number SMS authentication service.
- Added Firestore family creation, member listing, 24-hour single-use invitation creation/redemption, and family-scoped real-time task data service.
- Added Firestore security rules requiring signed-in family membership for task access and atomic membership/invite redemption.
- Added Firebase project setup instructions for `familytap-75685`.

The UI is not yet connected to these services, and local SQLite tasks have not yet been migrated to Firestore. Firebase configuration and rules deployment are still required before live testing.
