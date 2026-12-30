# LOQTA public listing deep links — current original app, isolated Pages integration

**Not deployed.** This kit is based on the original application's
`products` and `services` collections, not the divergent V2 proof of concept.
Do not replace the live application at
`https://nashwanbayati.github.io/Loqta/`. It remains the app homepage.
The dedicated canonical URL host is the owner's previously approved
`https://loqta-site.pages.dev` (currently a demo/marketing deployment,
not a verified real listing service). No Firebase writes, rule deployment,
Cloudflare publication, Google Play upload or iOS upload are part of this patch.

## Safe release sequence

1. Integrate the three Pages Functions wrappers and `src/handler.js` **into
   the actual existing Cloudflare Pages source**. Its original content must
   not be overwritten. Merge `public/_routes.json` with that project's
   existing build-output routing. The supplied directory deliberately
   has no homepage. If an advanced-mode Worker owns routing, delegate
   exactly these paths to `handle(request, env)`.
2. First run a preview deployment with **synthetic active/deleted/expired
   fixtures on a separate test Firebase project**. Bind
   `LOQTA_FIREBASE_PROJECT` to that project; for preview-specific social
   metadata bind `LOQTA_PREVIEW_ORIGIN` to its exact subdomain.
   Never add real account credentials, Firebase Admin or a service-account
   secret to the worker. Use anonymous public field-masked reads only.
3. On production, after confirming the owner's approved deployed public
   listing rules and image permissions, bind `LOQTA_FIREBASE_PROJECT` to
   the original app's verified project `nashwanapp-8c598`. No `interactionVersion`
   marker or data migration is needed. Production changes require owner
   approval; this patch only prepares the kit.
4. Configure `LOQTA_PLAY_SHA256` using the Google Play **app-signing**
   certificate, not the upload certificate. The exact previously verified
   Digital Asset Links artifact from Play Console (26 Dec 2026,
   App integrity > App signing) is in `verified-assetlinks.json`,
   package `com.loqta.nba_markt`, SHA256
   `54:DC:AD:7D:16:00:9B:49:17:77:8B:42:6B:08:1C:C9:03:51:64:47:9D:CE:67:12:88:BE:39:77:D1:E8:B1:30`.
   Confirm this public certificate again in the existing Play app before
   production deployment. Endpoint fails closed until an actual valid
   fingerprint is supplied. No signing key/password is needed by Pages.
5. Verify the canonical URLs and app association from the **production host**
   using owner-approved test listing IDs. Verify an active product and
   service (correct price, city, actual photo), deleted and expired listing
   status, HTTPS response content type, assetlinks JSON without redirect,
   and Open Graph images with Facebook/WhatsApp.
6. Only after the canonical public endpoints work, build with
   `--dart-define=LOQTA_PUBLIC_LISTING_LINKS=true`. The app flag defaults
   **OFF**. While OFF, Product, Service, My Products and My Services use an
   honest details-only clipboard option; they never publish demo URLs,
   broken custom schemes or a generic Google Play URL, and never award tokens
   for copying. While ON, these entry points use the same canonical URLs,
   copy link or full details, Facebook composer and WhatsApp composer.
   Enabling this flag in the web publish workflow or Android/iOS release
   commands is a separate approved step; it is not enabled by this PR.
7. Native device tests: use an APK signed by the matching Play app-signing
   certificate for verified Android App Links (e.g. actual approved Play
   internal test track). A separately signed debug/upload test build can
   test the custom scheme and direct route logic but cannot prove verified
   production association. Do not release to Google Play until owner has
   reviewed test results/links. Do not use upload-key fingerprint for
   this association.

## Link and privacy behavior

* `/p/{productId}` and `/s/{serviceId}`: Arabic RTL server-rendered listing
  with title, actual price/currency (including fractional amounts), Iraq
  governorate, bounded public description and Open Graph metadata,
  explicit Open in app button (`nbamarkt://product/{id}` or service) and
  official Play store fallback for **com.loqta.nba_markt**. Original
  app home link is always `https://nashwanbayati.github.io/Loqta/`.
* Firestore REST GET requests use explicit public field masks, no auth
  secrets. Fetched records must match their canonical path, nonempty
  title and active stock/expiry. Legacy string or null date supported.
  Deleted/inaccessible/malformed: 404; expired/out of stock: 410;
  network/config errors: 503. No public page queries profile, exact
  coordinates, contact, seller UID, private settings or chat storage.
  Obvious emails/phone numbers are redacted from free-form title/description.
  Only recognized Iraq governorates are exported (unknown legacy
  address text omitted); sellers should not place private details in
  their intentionally public descriptions.
* `/p/{id}/image` and service equivalent: public raster proxy uses only
  the configured project's Firebase Storage, exact listing-specific
  `products/{owner}/{id}/...` or `services/{owner}/{id}/...` object paths.
  Token removed, HTML never exposes its URL, owner, token or upstream
  metadata. Bounded to 10 MiB and JPEG/PNG/WebP content type and signature.
  Legacy off-path or unsupported images are omitted rather than fetched
  blindly; when absent the page truthfully shows "image unavailable".
  Production test should confirm actual selected listing image URLs
  match this supported path; old references may need explicit reviewed
  migration, never invented photos or bypassed Storage rules.
* All responses use no-store to avoid re-serving revoked records; external
  social sites may cache their previous previews independently.
* `/sitemap.xml`: dynamic sitemap (homepage + active public products/services,
  same fail-closed expiry/stock rules, public fields only, bounded paging).
  `/robots.txt`: allows indexing, excludes listing image proxies, points to
  the sitemap. Listing pages carry JSON-LD Product/Service with offer price
  and Twitter Card meta; `web/index.html` carries Arabic title/description,
  canonical, Open Graph and WebSite/MobileApplication JSON-LD.
* Native route accepts strict host/id, Facebook tracking query parameters,
  legacy custom scheme and both listing types; it resolves the original
  details page using a server-only fetch and gives a clear unavailable/
  temporary error with retry or Back to home. Root login/home is not replaced.
  Cold/warm event duplicates are suppressed; a later explicit same-link tap
  reloads the route. Same app's existing detail UI and auth controls remain.
* iOS custom-scheme receiver is prepared. Universal Links require the exact
  Apple Team ID, signed bundle, associated-domains entitlement and an AASA
  file; not fake or released here.

## Local verification and commands

```sh
npm --prefix deeplink-web test
flutter test test/listing_links_test.dart test/product_detail_page_test.dart
flutter test --dart-define=LOQTA_PUBLIC_LISTING_LINKS=true test/listing_links_test.dart test/product_detail_page_test.dart
```

All automated website tests are injected synthetic responses; Flutter tests
exercise local route, server-result fixtures, actual product details share
entry, Facebook/WhatsApp payload and default OFF behavior. No device,
hosting integration, app association verification or actual social posting
is claimed from these tests alone.

For a matching installed Android test device after owner-approved hosting:

```sh
adb shell pm verify-app-links --re-verify com.loqta.nba_markt
adb shell pm get-app-links com.loqta.nba_markt
adb shell am start -a android.intent.action.VIEW -d 'https://loqta-site.pages.dev/p/<approved-test-id>'
adb shell am start -a android.intent.action.VIEW -d 'https://loqta-site.pages.dev/s/<approved-test-id>'
```

Test cold start, warm foreground, deleted and expired listings, copy link,
Facebook and WhatsApp real preview, installed app vs uninstalled browser,
and login/nonlogin navigation. Android Play signing status and actual
Cloudflare hosting authorization remain external prerequisites.
