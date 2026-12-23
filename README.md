# PasswordBox 🔐

Personal password manager built with Flutter + GetX. Store account
usernames, emails and passwords safely on your own device — no account,
no server, works fully offline.

## Features

- **Dashboard** — total passwords, favorites and category counts
- **Password Vault** — all passwords grouped by category
  (Social, Email, Banking, Shopping, Work, Entertainment, Other)
- **Add / Edit / Delete** — validated forms, essential fields first
- **Search** — find accounts by name, username, email, website or note
- **Password Generator** — strong random passwords with length and
  character options, strength meter, exclude-ambiguous toggle
- **Copy password** — one tap, clipboard auto-clears after a configurable time (default 30 seconds)
- **Favorites** — keep important passwords separate
- **Biometric lock** — fingerprint / face unlock (Android/iOS)
- **Auto lock** — after inactivity (1/5/15/30 min or never) and when the
  app goes to the background
- **Encrypted backup & restore** — export/import a backup file protected
  by its own backup password; merge is last-write-wins and idempotent
- **Premium v2** — gradient dashboard/splash, security score with
  weak/reused/old (180+ day) password warnings, vault sort/filter,
  recently used, password age, favorites quick access
- **Generator modes** — password, PIN, passphrase and pronounceable,
  with encrypted generator history (newest 20)
- **Secure notes & bank cards** — full CRUD, AES-256-GCM encrypted like
  passwords, included in encrypted backups (format v2; v1 backups restore)
- Theme color picker and clipboard clear-time setting
- Bangla + English UI, Material 3, light/dark/system theme
- Offline-first: encrypted cloud backup is planned later, not included yet

## Security design

- **Master password** is never stored. A key-encryption key (KEK) is
  derived from it with **PBKDF2-HMAC-SHA256 (120,000 iterations)** and a
  random salt.
- A random 256-bit **vault key** encrypts every entry with
  **AES-256-GCM** (unique nonce per entry). Hive stores ciphertext only —
  no plain-text title, username or password is ever written to disk.
- The vault key is stored only **wrapped** (encrypted by the KEK) in
  platform secure storage (`flutter_secure_storage`: Android Keystore /
  iOS Keychain). A wrong master password fails GCM authentication.
- **Biometric unlock**: after you enable it and verify once, the vault key
  is kept in platform secure storage and read only after a successful
  fingerprint/face check (`local_auth`, biometric-only).
- **Backup** files are encrypted with a separate backup password using
  the same PBKDF2 + AES-256-GCM scheme, so they can be restored on a
  fresh install.
- Android screenshots/recent-apps preview are blocked (`FLAG_SECURE`).
- Locking clears the vault key and decrypted entries from memory.

> ⚠️ If you forget the master password, your data **cannot** be
> recovered. There is no reset and no server copy. Keep an encrypted
> backup and remember both passwords.

## Tech

Flutter, GetX, Hive, `cryptography` (AES-GCM/PBKDF2),
`flutter_secure_storage`, `local_auth`, `file_picker`, `share_plus`,
Material 3.

## Run

```bash
flutter pub get
flutter run
flutter test
```

App ID: `com.rakib.passwordbox` · Version 1.0.0+2
