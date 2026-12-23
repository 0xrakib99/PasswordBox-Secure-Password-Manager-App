# PasswordBox — project rules

- Personal password manager. Security first: NEVER store plain-text
  passwords, usernames or titles anywhere (Hive, logs, backups, tests
  with real data). Entries are AES-256-GCM ciphertext in Hive; the vault
  key exists in memory only while unlocked and wrapped in secure storage.
- Master password: PBKDF2-HMAC-SHA256, 120k iterations, random salt.
  Do not weaken KDF iterations or switch to a plain hash.
- No demo/fake data, no dead buttons, validated forms, working CRUD.
- Bangla + English UI for every user-facing string (translations.dart).
- Copy actions must auto-clear the clipboard.
- Auto-lock and background lock must keep working; system UI flows
  (file picker, share, biometric) use `suppressAutoLock`.
- Run `flutter analyze` (no issues) and full `flutter test` before
  every APK. Crypto/backup changes need roundtrip + wrong-password tests.
- App ID `com.rakib.passwordbox`. Debug-signed until Rakib decides on
  Play Store signing.
