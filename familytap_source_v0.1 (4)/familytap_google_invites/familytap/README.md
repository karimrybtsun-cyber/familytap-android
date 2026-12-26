# FamilyTap 0.4.2

FamilyTap is a Flutter family task app with local-first SQLite storage.

## What's new in 0.3

- A real month/day calendar view based on Flutter CalendarDatePicker. Select a date and see the tasks scheduled for that day.
- Task creation now supports choosing a date and time.
- Recurrence rules: daily, weekly, and monthly.
- Completing a recurring task creates its next occurrence while preserving the completed occurrence in history.
- Monthly recurrence clamps safely to the last valid day (for example, January 31 -> February 28/29).
- SQLite schema migration adds the recurrence field without deleting existing tasks.
- Recurrence creation and completion persistence use a database transaction.
- Added tests for recurrence date calculations and serialization.

## Current capabilities

- Fast optimistic task completion.
- Local SQLite persistence.
- Calendar navigation and scheduled tasks.
- Daily, weekly, and monthly recurring tasks.

## Still to implement

- Firebase Authentication, Firestore real-time synchronization, and actual family invitations.
- Local and push notifications.
- Android home-screen widget (Glance) and iOS widget (WidgetKit/App Intents).
- iOS build and device testing.

The family member screen is still a visual prototype. This release does not synchronize across devices.

## Requirements

- Flutter 3.35.7 or newer in the 3.35 stable line
- Dart 3.9 or newer

## Run and verify

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Android release APK:

```bash
flutter build apk --release
```

iOS release build requires macOS and Xcode:

```bash
flutter build ios --release
```

## What's new in 0.4.2

- A single microphone button starts Russian speech recognition immediately; there is no second 'start speaking' click.
- Voice results remain reviewable before they are passed to the task editor.
- Natural-language dates support 'завтра в 10', 'послезавтра в 15:00', 'через два часа', 'через 2 часа', and weekly weekday phrases such as 'каждую субботу'.
- A bare time such as 'в 10' does not silently assign today's date.
- Recurrence tests cover undoing a later occurrence without changing an earlier completed occurrence.
- Tasks can be renamed and deleted from the list; deletion asks for confirmation, and failed database writes restore the previous item state.

## What's new in 0.4 (voice capture)

- Added speech-to-text capture using `speech_to_text`.
- Voice capture is started only after an explicit microphone tap; the app does not listen in the background.
- Russian locale (`ru_RU`) is requested and recognized text is passed into the normal task editor, so the existing date/time parser can process phrases such as "купить молоко завтра в 10:30".
- The user can review the recognized phrase before saving it.

### Required platform permissions for voice

After `flutter create --platforms=android,ios .`, add this permission inside the top-level `<manifest>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.RECORD_AUDIO" />
```

In `ios/Runner/Info.plist`, add:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>FamilyTap uses the microphone when you tap the voice task button.</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>FamilyTap converts your spoken task into text after you start voice input.</string>
```

## Firebase setup prerequisite

Firebase cannot be activated with generic placeholder credentials. It must be connected to a real Firebase project owned by the app owner. The next integration step will add Phone Authentication, Firestore family groups, invite codes, live task sync, and Firestore security rules. Required project-specific files are `google-services.json` (Android) and `GoogleService-Info.plist` (iOS), plus enabling Phone Authentication and Cloud Firestore in the Firebase console. Do not share service-account private keys or passwords.


## Firebase integration (initial foundation)

The project now includes Firebase Core, Phone Authentication, Firestore family-space operations, one-time invite redemption, and a real-time task repository. Local SQLite remains the current UI data source until the family/auth screens are connected; this avoids silently moving or overwriting existing local tasks.

### Configure the existing Firebase project

1. Open the Firebase project `familytap-75685` in the Firebase Console.
2. In Project settings, register an Android app with package name `com.example.familytap`.
3. Download its `google-services.json` and place it at `android/app/google-services.json` (do not rename it). This file contains app configuration, not a service-account private key.
4. In Authentication → Sign-in method, enable **Phone**. For development, configure Firebase test phone numbers so repeated testing does not send paid SMS messages.
5. Create a Cloud Firestore database.
6. Deploy the included rules with Firebase CLI: `firebase deploy --only firestore:rules`. The project must be selected as `familytap-75685`.
7. Generate/update the Android Gradle Google Services plugin configuration using the current FlutterFire setup instructions, then run `flutter pub get`.

Do not upload service-account JSON files, private keys, passwords, or keystore files. Do not enable public Firestore access.

### Current integration boundary

PhoneAuthService supports SMS verification; FamilyRepository supports family creation, member listing, 24-hour one-use invitations, and atomic invitation redemption; FirestoreTaskSync provides family-scoped task streams and writes. The app UI and TaskStore are not yet switched to cloud mode. Before that switch, local SQLite tasks need a deliberate one-time import into the selected family, with stable task IDs and no loss of completion history.


## Project-specific Firebase Android configuration

The supplied `google-services.json` for `familytap-75685` is included at `android/app/google-services.json`. After generating the Android Gradle project with `flutter create --platforms=android .`, run `python3 ci/configure_firebase_gradle.py` before `flutter pub get`. See `FIREBASE_NEXT_STEPS.md` for required Firebase Console steps and the current integration boundary.
