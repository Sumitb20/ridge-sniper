# Cloud Build & Google Play Store Release Guide

This project is pre-configured for **GitHub Actions cloud builds** and **Google Play Store `.aab` publishing**.

## 1. Change your Package ID (one time, before first upload)
Open `export_presets.cfg` and change `package/unique_name` from `com.ridgesniper.game` to your own unique reverse-domain ID (for example `com.yourname.ridgesniper`). Google Play requires this to be unique forever.

## 2. Generate your Google Play Upload Keystore (one time)
Run this on your computer and keep the `.keystore` file **safe and backed up** (never commit it to git — `.gitignore` already ignores `*.keystore`):

```bash
keytool -genkeypair -v \
  -keystore ridge-sniper-upload.keystore \
  -alias ridgesniper \
  -keyalg RSA -keysize 2048 -validity 10000
```

Encode the keystore as base64 for GitHub Secrets:
```bash
base64 -w 0 ridge-sniper-upload.keystore > keystore.b64.txt
```

## 3. Add GitHub Repository Secrets
Push this repo to your GitHub account, then go to **Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret name | Value |
| --- | --- |
| `ANDROID_KEYSTORE_B64` | Contents of `keystore.b64.txt` (single line) |
| `ANDROID_KEYSTORE_USER` | Your key alias (e.g. `ridgesniper`) |
| `ANDROID_KEYSTORE_PASSWORD` | Your keystore password |

Delete `keystore.b64.txt` after saving the secret.

## 4. Build in the Cloud
- **Debug APK (for testing on your phone):** Every push to `main` automatically runs **Build Debug APK** and uploads `RidgeSniper-debug-apk` under the **Actions** tab.
- **Signed Play Store AAB:** Push a version tag like `git tag v1.0.0 && git push origin v1.0.0` (or manually run the workflow via **Actions → Run workflow**). Download `RidgeSniper-playstore-aab` (`RidgeSniper-release.aab`).

## 5. Upload to Google Play Console
1. Sign up at [play.google.com/console](https://play.google.com/console) ($25 one-time fee).
2. Click **Create app** → Name: `Ridge Sniper`, Language: English, Type: Game, Free.
3. Host `store/PRIVACY_POLICY.md` on a public URL (GitHub Pages or raw/docs page) and paste the URL under **App content → Privacy policy**.
4. Complete **App content**: Ads (No), Data safety (No data collected), Content rating questionnaire, Target audience.
5. Paste copy from `store/PLAY_STORE_LISTING.md` and upload your 512×512 icon, 1024×500 feature graphic, and 2+ phone screenshots.
6. Go to **Testing → Internal testing → Create new release**, upload `RidgeSniper-release.aab`, and roll out to your test device before promoting to Production.
7. For each future update, increment `version/code` (e.g. `1` → `2`) and `version/name` in `export_presets.cfg`, tag a new version (`v1.0.1`), and upload the new `.aab`.

