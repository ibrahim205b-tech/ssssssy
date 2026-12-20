# Operations guide · دليل التشغيل

## Installation (test APK)

1. Download `alhajji-expenses-TEST-debug-signed.apk` from the repository's **Releases** page (look for the `v1.0.0-test` pre-release), then copy it to the Android device. You can also download it from the GitHub Actions artifact of a successful run.
2. Allow installation from the source you used in Android settings.
3. Open **صرفيات الحجي**. On first launch, enter the administrator name and create a 4–6 digit PIN, confirming it.
4. Add employees in **الإعدادات ← المستخدمون والصلاحيات**.
5. Set the restaurant name and WhatsApp number in **الإعدادات ← بيانات المطعم**.

> A test APK signed with the debug key may be blocked or flagged by some devices and MDM systems. Use a production-signed build for real deployment (see below).

## WhatsApp configuration

**Manual mode (implemented).** The app opens WhatsApp with the Arabic message, addressed to the number in settings, using `https://wa.me/<number>?text=...`.

- Enter the number with the country code or in local form. `07701234567` becomes `9647701234567` automatically.
- If WhatsApp is not installed, or no number is set, the Android share sheet opens instead. Choose WhatsApp Business from there if the restaurant uses it.
- Registration is never blocked by a WhatsApp failure. Use the **واتساب** button on the receipt sheet, in history details, or in reports to retry.

**Automatic mode (not implemented, by design).** The official WhatsApp Business Cloud API requires a server. The app must call that server, and the server holds the access token. Do not place WhatsApp tokens, app secrets, or phone-number credentials in the APK or in the repository. Suggested design:

1. Your backend receives an authenticated request from the app (for example, a signed `POST /expenses` with the expense payload).
2. The backend validates the payload and calls the Cloud API with a server-side token.
3. The backend stores delivery status and returns it to the app for display.

Until such a backend exists and is configured, automatic WhatsApp delivery does not work and this build does not claim it does.

## Printers

**Implemented.** Receipts and reports go to the Android Printing Framework. Choose the printer in the print dialog. The receipt width (58 mm or 80 mm) is set in **الإعدادات ← الطباعة**.

Setup for a Bluetooth thermal printer:

1. Turn the printer on and pair it in **Android Settings ← Connected devices ← Pair new device**.
2. Install the manufacturer's print service if Android does not list the printer (many thermal printers need one). Some printers are listed under "Print" in Android settings after pairing.
3. Open a receipt in the app, tap **طباعة الإيصال**, and select the printer.
4. Print a test receipt and check that Arabic text renders. If it does not, check the printer's print service, not the app.

**Not implemented.** Direct Bluetooth discovery and raw ESC/POS printing. Arabic on most cheap thermal printers requires rendering text to a bitmap and sending raster commands. That work needs a physical printer to validate, so it is not included.

If no printer is available, the print dialog simply has no destination. Save the receipt as PDF from the dialog, or share the report as PDF, and print later.

## Backup and restore

**Create a backup:** **الإعدادات ← النسخ الاحتياطي والاستعادة ← إنشاء نسخة ومشاركتها**. The file is created as `alhajji_backup_YYYYMMDD_HHMMSS.db` in the app's documents folder, validated, and then shared. Save it to a safe location (Drive, email to yourself, a USB drive from a PC). Existing backups are never overwritten.

**Restore:** **استعادة من ملف نسخة**. Choose a backup file. The app validates it, asks for confirmation, saves the current database as `before_restore_<timestamp>.db` in the same folder, replaces the live database, and asks you to close and reopen the app.

Recommended routine: create a backup at the end of each business day, and keep at least the last 14 backups off the device.

## Release signing

The Gradle file reads `android/key.properties` when it exists. Without it, the release APK uses the debug key and is a **test build**.

Create a keystore once, on a secure computer, and keep it out of the repository:

```bash
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias alhajji
```

Local signing: put `upload-keystore.jks` in `android/app/` and create `android/key.properties`:

```
storePassword=...
keyPassword=...
keyAlias=alhajji
storeFile=upload-keystore.jks
```

Both `key.properties` and `*.jks` are listed in `.gitignore`.

CI signing: add these GitHub repository secrets, then the workflow produces `alhajji-expenses-release.apk` instead of the test name:

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_PASSWORD` | key password |
| `ANDROID_KEY_ALIAS` | key alias (for example `alhajji`) |

Back up the keystore and its passwords somewhere safe. Losing them means you cannot publish updates under the same app identity.

## GitHub Actions

Workflow: `.github/workflows/android-build.yml`.

- Runs on pushes to `main`, on pull requests, and on manual dispatch.
- Steps: Flutter setup, `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, optional signing, `flutter build apk --release`, upload of `alhajji-expenses-apk` (kept 30 days).
- To publish a GitHub Release: **Actions ← Android build ← Run workflow**, enable *Publish GitHub Release*, and enter a tag such as `v1.0.0`. Release notes include the signing mode and commit SHA.

## Application data locations

- Database: the app's databases directory (`alhajji_expenses.db`).
- Backups and safety copies: the app's documents directory under `alhajji_backups/`.
- Device preferences (receipt width, last backup time): Android SharedPreferences.
- Business settings, PIN hashes, and audit log: inside the database.
