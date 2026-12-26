# Google sign-in and invitation links

- Replaced the phone/SMS authentication service with Firebase Google sign-in.
- Added a Family tab flow for Google login, family creation, listing, sign-out, and invite creation.
- Invite URLs use `familytap://join/CODE`; Android manifest registers the deep-link scheme.
- Incoming links are handled both on cold start and while the app is running.
- Invitation redemption is performed after Google authentication.
- Removed the obsolete phone authentication service.
- Existing local SQLite tasks are intentionally unchanged; Firestore task sync is not yet connected to the home/calendar task UI.
- Requires enabling Google provider in Firebase Console, configuring Android signing SHA fingerprints, creating Firestore, and deploying the rules.
