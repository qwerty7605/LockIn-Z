# Setting up Google Drive backup

Google Drive backup only works once the app is registered with Google. This is a one-time setup for the owner, done in the Google Cloud Console. It's free: there's no billing account to add, and the Drive API costs nothing.

Without it, the app still builds and runs. The Google Drive screen (☰ → Settings → Backup) then says the app can't connect to Google yet, and the app doesn't ask about Drive when it first opens.

## 1. Create a project
1. Go to <https://console.cloud.google.com> and sign in with the Google account that will own the app.
2. Create a new project, for example "LockIn Z".
3. Under **APIs & Services → Library**, find **Google Drive API** and click **Enable**.

## 2. Set up the consent screen
This is the screen users see when they connect their account.
1. Open **Google Auth Platform** (in older versions of the console, **APIs & Services → OAuth consent screen**).
2. Fill in the app name (LockIn Z), a support email and a developer email.
3. Pick **External** as the audience.
4. Under **Data Access**, add these two scopes:
   - `https://www.googleapis.com/auth/drive.file`: only the files the app creates in Drive.
   - `https://www.googleapis.com/auth/drive.appdata`: the app's own hidden folder in Drive.

   Both are non-sensitive, so Google's paid security assessment doesn't apply.
5. A new app starts in **Testing**: only the Google accounts under **Audience → Test users** can connect, up to 100, and Google asks them to approve again after about a week. Section 6 opens it to everyone.

## 3. Register the Android app
You need the SHA-1 fingerprint of the key the app is signed with. For builds made with `flutter run`, that's the debug key:

```
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```

Copy the line that starts with `SHA1:`.

1. Under **Clients** (or **APIs & Services → Credentials**), click **Create client**.
2. Pick **Android**.
3. Enter the package name `io.github.qwerty7605.lockin_z` and the SHA-1 fingerprint.
4. Save. Nothing needs copying from this one: Google recognizes the app by its package name and fingerprint.

Make one Android client for each signing key: the debug key now, and the release key later. If the app is published on Google Play with Play App Signing, use the SHA-1 of the app signing key shown in the Play Console.

## 4. Create the web client ID
On Android, google_sign_in also needs the ID of a web client.
1. Click **Create client** again and pick **Web application**.
2. Give it a name, such as "LockIn Z server", and save. No URLs are needed.
3. Copy its **Client ID**. It looks like `123456789-abc123.apps.googleusercontent.com`. You don't need the client secret; leave it unused.

## 5. Build the app with the client ID
Pass the web client ID when running or building:

```
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=123456789-abc123.apps.googleusercontent.com
flutter build apk --dart-define=GOOGLE_SERVER_CLIENT_ID=123456789-abc123.apps.googleusercontent.com
```

Or keep it in a JSON file outside the repo, `{"GOOGLE_SERVER_CLIENT_ID": "..."}`, and pass `--dart-define-from-file=<path>` instead.

A client ID isn't a secret, but it's kept out of the code so the public repo doesn't point at your Google Cloud project.

## 6. Publishing to everyone
**Publish app** moves the consent screen from Testing to production, so any Google account can connect, without approving again every week. It has nothing to do with Google Play. Google asks for a home page and a privacy policy first; the app's website on GitHub Pages has both.
1. Open **Branding**. Under **App domain**, set the home page to <https://qwerty7605.github.io/LockIn-Z/> and the privacy policy link to <https://qwerty7605.github.io/LockIn-Z/privacy.html>.
2. Under **Authorized domains**, add `qwerty7605.github.io`.
3. Leave the logo empty: a logo makes Google check the app before it's shown. Click **Save**.
4. Open **Audience** and click **Publish app**.

With only the two non-sensitive scopes, Google shows no "unverified app" warning and sets no user limit. The app's name shows on the consent screen once Google has checked the brand, for free, from the home page and privacy policy.

## iOS, later
iOS needs its own **iOS** client in the same project, with the app's bundle ID. Its client ID and reversed client ID go in `ios/Runner/Info.plist` (`GIDClientID` and a URL scheme), as described in the `google_sign_in_ios` package's README.
