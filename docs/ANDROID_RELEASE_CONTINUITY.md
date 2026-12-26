# Loqta V2 — continuity and Android release checklist (staging only)

This is the existing Loqta Flutter application, not a second application.
Android application ID and namespace remain `com.loqta.nba_markt` and the existing Firebase project and Play listing are not replaced. This branch is a staging-only follow-up to the integrated V2 candidate. Do not merge to main or deploy web, production Firebase, or Google Play until the documented rollout gates are met and the owner approves the release.

## Preserve the core marketplace

- Discover products for sale/rent and services, with search, categories, price and governorate filtering, existing listing detail and seller profiles, Arabic/English and light/dark theme.
- Allow public browsing; sign in before publishing, saving, messaging, or managing an account. Preserve existing accounts and listings through a reviewed schema migration, not account recreation.
- Publish, review, edit and manage one's own products/services, including photos and correct currency; preserve the distinction between product and service.
- Preserve seller/buyer conversation, saved lists, user profile and owner/admin moderation. Verify each from actual Android and web with synthetic accounts against isolated staging. Existing notification and deep-link flows also require device verification.
- Existing wallet balance remains read-only. Earnings, purchasing/spending coins, boosts and fake checkout are intentionally not enabled by V2; do not turn unsafe client-side mutations back on. The prior earn navigation and ad/treasure/reward flows are not claimed to have full parity; agree on their safe return separately. Existing stored accounts/listings/balances must not be deleted to simplify migration.
- Confirm existing email/Google sign-in and password-reset flows. Do not promise phone/password or Facebook sign-in until supported and tested securely.

## Android update without changing the app identity

1. Confirm the existing Play listing, latest active version code and Play App Signing/upload-certificate configuration with the owner. Do not generate a replacement signing key or change application ID. The current source version is 1.1.0+11; pick a version code greater than the highest Play release only after checking Play Console.
2. Legacy build configuration included hardcoded signing passwords. Treat them as exposed: rotate reused credentials; check whether the actual private signing/upload key was ever exposed. A shallow checkout/current tree is not a full history audit. If upload key compromise is suspected, use the authorized Play Console upload-key reset process while preserving the Play app-signing identity. Do not rewrite public history or invalidate the original key automatically.
3. Use a private `android/key.properties` file (ignored by Git) with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`, or private build environment variables `LOQTA_ANDROID_KEYSTORE`, `LOQTA_ANDROID_STORE_PASSWORD`, `LOQTA_ANDROID_KEY_ALIAS`, `LOQTA_ANDROID_KEY_PASSWORD`. Paths are relative to the Android root or absolute. No signing material belongs in source, PRs, public artifacts or chat. Release builds must have the approved actual key; debug compilation must not require it. Flutter build-name/build-number determine the Gradle release version.
4. This PR adds non-deploying Android debug compilation under CI. A passing build verifies compilation and package ID only, not Android physical-device behavior, signed upgrade compatibility, or production readiness.
5. After Firebase staging migration, release tests, Play Data Safety/privacy review and authorized signing preparation, test the signed candidate via an authorized internal track. Do not publish production as part of this PR.

Read also [MARKETPLACE_V2_ROLLOUT.md](MARKETPLACE_V2_ROLLOUT.md) and [SECURITY_ROLLOUT.md](SECURITY_ROLLOUT.md). No production data changes are authorized by this document.
