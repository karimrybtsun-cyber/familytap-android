# HTTPS invites + shared task sync

- Invitation URLs now use `https://familytap-75685.web.app/join/CODE`; legacy `familytap://` links remain supported.
- Added Firebase Hosting landing page, join-path rewrite, and Android HTTPS intent filters.
- Added Digital Asset Links template. It needs the real release signing SHA-256 before verified Android App Links can open the app directly.
- Added active-family selection and persisted selection. The task store migrates existing local tasks on first family connection, subscribes to Firestore snapshots, and mirrors create/edit/complete/repeat/delete operations.
- Switching between families does not migrate one family's records into another.
- Local SQLite remains the local-first store. Firestore is the shared family layer.

Flutter/Dart SDK is unavailable in this execution environment; analysis, tests and APK build have not been run.
