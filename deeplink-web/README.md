# LOQTA public listing Deep Links — isolated Cloudflare Pages integration

**Not deployed.** This directory is a merge-ready, source-controlled integration kit for the existing Cloudflare Pages marketing site at `https://loqta-site.pages.dev`. Do not replace that site's static content with the small `public/` directory in this kit. Its original files and Cloudflare project source were not available in the linked GitHub repository list. The separate `NashwanBayati/loqta_app` repository is empty. The publicly accessible homepage currently has the wrong Play ID in its static download link, and both `/p/example` and `/.well-known/assetlinks.json` return homepage HTML (HTTP 200). Correct the existing static homepage's Play link to `https://play.google.com/store/apps/details?id=com.loqta.nba_markt` in the same site integration, without changing unrelated content.

## Routes and privacy
- `/p/{productId}` and `/s/{serviceId}`: server-rendered, Arabic RTL mobile-friendly detail, canonical URL, Open Graph title/description/image, app fallback `nbamarkt://product/{id}` or `nbamarkt://service/{id}`, and correct Play link. No JavaScript, no authentication, no redirects or client-side database dependencies. Browser behavior in Facebook may require the user's explicit app-open tap or opening in their default browser.
- `/p/{id}/image`, `/s/{id}/image`: same-origin public listing raster proxy. Verifies listing still exists, is eligible and active, verifies storage URL belongs to the configured Firebase project's public listing path and exact listing ID, then retrieves it without the original download token or any credential. Does not expose Firebase paths, seller UID, download token, storage metadata or private profile fields. Returns only JPEG/PNG/WebP under 10 MiB. A legacy image URL outside the supported per-listing public path is omitted, not dereferenced. Review/migrate such images separately if needed. No invented photographs.
- `/.well-known/assetlinks.json`: emits the Android Digital Asset Links JSON for `com.loqta.nba_markt` only with a configured SHA-256 certificate fingerprint. Fails closed (503) when not configured. Do not substitute the upload key, debug key, or a guessed fingerprint for Play's app-signing certificate.
- Firestore uses only unauthenticated HTTPS REST document GET with an explicit field mask and no credentials, Firebase Admin SDK or user profile/contact/GPS lookup. Only existing records with the same `interactionVersion == 2` public listing marker and matching document ID can display. Products use V2 `name`, `price`, `currency`, `city`, `description`, `imageUrl/images`, `expiresAt`, `isInStock`. Services use `title`, `salary`, `city`, `description`, `images/discoverThumbUrl`; services in current model normally have no expiry. Product expiry and out-of-stock mirror DiscoveryListing availability; optionally expiresAt on services is respected. Deleted/permission-denied/unmigrated records 404; expired or unavailable product 410; upstream failures/missing project config 503. All have a useful Arabic message and return-home link. No production data was queried or mutated in implementing these routes.
- HTML and image responses use no-store (to prevent serving a revoked listing from this service's cache). External social networks can retain their previously fetched preview; their cache is not controlled by LOQTA. User-provided public text is length-bounded, HTML-escaped, and obvious embedded phone/email values are redacted; public content may still need moderation.

## Integrating without replacing the existing site

1. Obtain the actual Cloudflare Pages project's existing source/build configuration for `lakta-site`. Keep the site's current production and static assets unchanged. Add this kit's `src/handler.js` and the three `functions/` wrappers at its **project root**, merging with any existing Functions or middleware rather than overwriting them. Merge (do not blindly replace) the three include paths from `public/_routes.json` into the existing site's build-output routing file. If there are existing route conflicts, wire the same `handle(request, env)` into its current Worker and let other paths fall through to its existing assets. No changes to /, legal pages, existing app web-host or other pages are required. The kit's static directory intentionally contains no homepage.
2. First use an isolated Cloudflare **preview** deployment (not production) and a test Firebase project containing explicitly public V2 synthetic listings. Configure the preview binding `LOQTA_FIREBASE_PROJECT` with that test project ID and deploy only the approved V2 rules to that test project by its normal process. No service-account secret or API key is required. If the private/missing website project blocks preview deploy, a separate local Functions dev environment is usable.
3. For real OG preview tests, set `LOQTA_PREVIEW_ORIGIN` to an exact preview address like `https://qa-deeplinks.loqta-site.pages.dev` only in the preview environment. This is intentionally restricted to a subdomain of the named Pages project. Production canonical links remain `https://loqta-site.pages.dev` and cannot be changed by incoming Host headers. Do not set this on production.
4. The public Play app-signing SHA-256 was verified on 26 Dec 2026 in **Google Play Console > App integrity > App signing > Digital Asset Links JSON** for package `com.loqta.nba_markt`: `54:DC:AD:7D:16:00:9B:49:17:77:8B:42:6B:08:1C:C9:03:51:64:47:9D:CE:67:12:88:BE:39:77:D1:E8:B1:30`. A copy of the exact public association file is in `verified-assetlinks.json`; this artifact is **not deployed**. Configure `LOQTA_PLAY_SHA256` with this exact fingerprint in the correct environment. The runtime binding remains fail-closed when absent. A separately signed test build does not verify against the Play signing certificate; use the proper signing certificate of the test artifact in an isolated test association if necessary. Read the actual signing certificate; do not generate or guess it. Play Console access is not a request to release the app.
5. Test the preview links with installed/noninstalled Android, WhatsApp and Facebook sharing, deleted/expired fixtures, working image response and OG debugger. App Links verification of the **production canonical domain** requires the correct JSON to be live on that domain and a matching APK; the preview subdomain alone cannot verify the production host. Do not claim successful verified links from local SSR tests alone. If these conditions are not available, test the native scheme and route parser locally and postpone full canonical installed-app verification.
6. Only deploy to the existing public site's canonical domain once production V2 safe rules/migration and allowed image paths are verified and the user approves the deployment. Set `LOQTA_FIREBASE_PROJECT` explicitly only then. Existing production Firestore is not assumed to be on the V2 rules; do not bypass it with privileged credentials. Do not publish any Google Play release without the user's further explicit approval.

## Local tests

```sh
cd deeplink-web
npm test
```

All test fixtures are synthetic and fetched through injected functions, with no external database or image writes. The test fingerprint is intentionally synthetic and is not suitable for deployment.

Optional local Pages tooling (run only after integrating with actual site source):
```sh
npx wrangler pages dev <existing-build-output-directory>
```
For a full Android device after correct canonical association is installed:
```sh
adb shell pm verify-app-links --re-verify com.loqta.nba_markt
adb shell pm get-app-links com.loqta.nba_markt
adb shell am start -a android.intent.action.VIEW -d 'https://loqta-site.pages.dev/p/<real-approved-test-id>'
```
Verify canonical endpoint returns HTTP 200 and `application/json` without redirects, and verify image returns an actual raster. Require an installed matching APK and documented test cases (product, service, unavailable, cold/warm, login preserved, Facebook, WhatsApp); no intent to publish APK to Play yet.

## Future iOS
Universal Links require a matching signed iOS app, Apple Team ID, actual bundle ID, associated-domain entitlement and a verified public Apple App Site Association file. No AASA file is served by this kit because those identifiers are not verified. Do not place a fake placeholder association on a live domain.

References: [Cloudflare Pages Functions routing](https://developers.cloudflare.com/pages/functions/routing/); [Android website association and Play signing fingerprint](https://developer.android.com/training/app-links/configure-assetlinks).

## New canonical host and direct-upload preview

Owner approved the new Cloudflare Pages project `loqta-site.pages.dev`.
`preview/build-preview.mjs` builds an advanced-mode Pages Worker, static
homepage, and synthetic product/service illustrations for a direct-upload
ZIP. Run it from the repository with an absolute output directory and zip
the contents, not the enclosing directory. It uses the actual public Play
certificate and serves the same listing handler. With no Firebase project
binding, only the deliberately labelled test examples are returned:
`/p/demo-product`, `/s/demo-service`, `/p/demo-deleted`, and
`/p/demo-expired`. No real Firebase reads or writes occur. This is a safe
review deployment, not a released marketplace. Configure a staging
Firebase project and matching app build before testing live device
association. Remove the preview-only homepage and fixtures before
connecting production Firebase. Do not publish a Play or TestFlight build
until the owner approves after verification.
