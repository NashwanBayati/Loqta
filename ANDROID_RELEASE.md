# LOQTA Android release candidate

- Existing Play package: `com.loqta.nba_markt` (do not create a new listing).
- Candidate: `1.2.0+12`; before uploading, confirm version code 12 exceeds **every** version code already uploaded to the existing Play Console app. If not, increase the Flutter build number.
- Android now reads Flutter's version name/code from `pubspec.yaml`.
- The Android PR workflow only compiles and stores an **unsigned** AAB. It does not publish to any Play track or access signing secrets.
- Use only the currently registered Google Play **upload** key. If its reset is pending, wait for the effective time. Verify the signed AAB certificate fingerprint against Play Console → App integrity → Upload key certificate.

For an authorized signing machine only: create the ignored `android/key.properties` locally (never commit, send or print the credentials):

```properties
storeFile=/absolute/path/to/actual-upload-keystore.jks
storePassword=<local secret>
keyAlias=<upload-key-alias>
keyPassword=<local secret>
```

Then run:

```sh
flutter pub get
flutter build appbundle --release
jarsigner -verify build/app/outputs/bundle/release/app-release.aab
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

Without a local signing file, the release candidate is unsigned and **must not** be uploaded. Do not use a debug key or an old reset upload key. Test the final candidate and review the release with the owner before store publication. This repo does not upload to Google Play automatically. The original start artwork is unchanged.
