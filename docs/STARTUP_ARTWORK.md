# Shared Loqta startup artwork

The approved poster is **"كل شي قريب عليك"** in `assets/StartLOQTA.jpeg`.
It is intentionally the only full-screen promotional artwork source for startup.

- Flutter: `StartupArtwork` uses that image with contain fitting; on phones and wide screens it will not cut the headline. It is rendered only while initialization and auth state are loading; there is no advertising SDK and no artificial delay.
- Web: `web/index.html` preloads the actual Flutter-built asset `assets/assets/StartLOQTA.jpeg` using the relative base path. The earlier stale PNG copies are removed. A first-frame callback removes the static boot element; the Flutter startup screen then uses the same source. CI compares the built web asset byte-for-byte with the approved JPEG.
- Android and iOS: native launch is neutral dark (Android 12+ also uses its system app icon). Flutter displays the same full poster as soon as its UI is active. The native OS screen is not a full-screen interstitial ad or a forced delay. This avoids duplicate, distorted, or outdated native splash artwork. Do not generate independently copied native/web photos.
- iOS target remains `com.loqta.nbamarkt`; Google Firebase plist bundle matches and the Google URL scheme exists. This change adds the existing photo/camera/location feature permission descriptions and supplies iOS local-notification initialization. These are preparation, not physical-device validation or Apple review approval.
- The CI simulator build is unsigned and non-publishing. Actual iPhone testing, APNs and Firebase provider setup, App Store Connect details, privacy disclosures, sign-in review, and signed TestFlight build are still required. Existing Codemagic config can trigger TestFlight on a main push if credentials are configured: keep this branch staged until the owner authorizes release.

To change the poster later, replace exactly the JPEG and verify the build asset and phone/web startup screenshots. Do not rerun a generator to create web splash PNGs. Reference: [Apple launch guidance](https://developer.apple.com/design/human-interface-guidelines/launching); [Android system splash](https://developer.android.com/develop/ui/views/launch/splash-screen/).
