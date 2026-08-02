# LOQTA

A new Flutter project. The app has been rebranded to **LOQTA**.

## Running on Pixel 9a

To start the application on a Pixel 9a emulator automatically, create or start the
AVD named `Pixel_9a` (or similar) and then choose the "Flutter (Pixel 9a)"
configuration from the Run/Debug panel in VS Code. The `.vscode/launch.json`
supplies a deviceId that you can adjust to match your emulator.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Firebase Setup (Firestore + Google/Facebook Auth)

Follow these steps to configure Firebase for this app. Social sign-in and
Firestore require configuration in the Firebase console and a few files added
to the Android project.

1. Create a Firebase project in the Firebase Console (https://console.firebase.google.com).
2. In your Firebase project, enable **Authentication** providers you want:
	 - Email/Password
	 - Phone (add test numbers to avoid SMS quota during development)
	 - Google (no extra setup for Android, but ensure OAuth client exists)
	 - Facebook (you must create a Facebook App and add its App ID/secret)
3. Create a Firestore database (select a location and start in test mode while developing).
4. Add an Android app in the Firebase Console and register its package name
	 (default is `com.example.nba_markt`). Add the app's SHA-1 certificate fingerprint
	 (for debug on Windows run `.
	 android\gradlew signingReport` or use `keytool -list -v -keystore %USERPROFILE%\\.android\\debug.keystore -alias androiddebugkey -storepass android -keypass android`).
5. Download the generated `google-services.json` and place it into `android/app/`.
6. (Optional) For Facebook login:
	 - Create a Facebook App at https://developers.facebook.com and get the App ID.
	 - Add the App ID to `android/app/src/main/res/values/strings.xml` as:
		 `<string name="facebook_app_id">fbYOUR_FACEBOOK_APP_ID</string>`
	 - Replace `{FACEBOOK_APP_ID}` placeholders in `AndroidManifest.xml` if needed.
7. Rebuild the app:

```bash
flutter clean
flutter pub get
flutter run -d emulator-5554
```

Notes:
- The project already applies the Google Services Gradle plugin in
	`android/app/build.gradle.kts`; make sure the top-level Gradle files have
	network access to download the plugin dependencies.
- If Firestore reports "database does not exist", create the Firestore DB in
	the console (step 3).
- After adding `google-services.json`, a rebuild is required so Gradle can
	process the configuration.

## iOS Release ohne Mac (Codemagic + GitHub)

Du kannst die iOS-App ohne eigenen Mac veroeffentlichen. Der Build laeuft auf
Codemagic (Mac-Cloud), dein Code liegt in GitHub.

### 1) GitHub vorbereiten

1. Erstelle ein GitHub-Repository.
2. Push dieses Projekt nach GitHub (am besten Branch `main`).
3. Stelle sicher, dass die Datei `codemagic.yaml` im Root liegt.

### 2) Apple Voraussetzungen

1. Apple Developer Program aktiv haben (99 USD/Jahr).
2. In App Store Connect eine App mit deiner finalen Bundle ID anlegen.
3. In App Store Connect API Key erstellen:
	 - Issuer ID
	 - Key ID
	 - `.p8` Key Datei herunterladen

### 3) Codemagic verbinden

1. In Codemagic mit GitHub einloggen.
2. Repository importieren.
3. Unter Integrations App Store Connect anbinden (mit Issuer ID, Key ID, p8).
4. Environment Group `app_store_credentials` anlegen und noetige Werte hinterlegen.

### 4) Signierung in Codemagic

1. In Codemagic automatische Signierung fuer iOS aktivieren.
2. Bundle ID in `codemagic.yaml` auf deine echte iOS Bundle ID setzen.
3. Die Bundle ID muss identisch mit der App in App Store Connect sein.

### 5) Release starten

1. Commit nach `main` pushen.
2. Codemagic startet den Workflow `ios_testflight_release`.
3. Nach erfolgreichem Build wird das IPA zu TestFlight hochgeladen.

### Wichtige Hinweise

- Aktuell steht in iOS noch `com.example.nbaMarkt` als Bundle ID.
- Vor echtem Release solltest du eine eigene finale Bundle ID nutzen,
  z. B. `com.loqta.nbamarkt` (ohne Sonderzeichen/Unterstrich).
- Fuer Android/Firebase hat dein Projekt bereits die richtige Konfiguration,
  iOS braucht fuer App Store nur die korrekte Apple-Signierung und Bundle ID.
