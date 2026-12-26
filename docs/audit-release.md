# LOQTA audit repair — staged release checklist

This branch is based on the verified original web app revision
`ad0e2a1149be8ff4a5a4dd911bfb26246a92e7d1`. No production writes, data
migration, Firebase deployment, Cloudflare deployment or store upload were
performed while preparing these changes.

## Included

- Server-authoritative listing likes, saves, views, seller follows/ratings,
  notifications; browsing never backfills someone else's listing.
- Server-authoritative coin transactions, daily/weekly rewards and listing
  rewards, boosts, paid renewals; previous balances are kept. Purchase and
  currently unverifiable share rewards are unavailable; support remains.
- Private account documents and an allowlisted server-generated public profile.
  Password reset uses Firebase Auth; phone sign-in is unavailable until real
  SMS verification is configured and tested. Existing email/Google users stay.
- Owner-scoped images and participant-only new chat attachments; historical
  bearer URLs require a separately approved inventory and migration.
- Reporting, moderation, bilateral blocking for ordinary chat, private archive,
  protected shared history, safe admin editor; duplicate account entries removed.
- Currency-aware price filtering (IQD/USD), compact editorial cards, expired
  product visibility and owner paid renewal, localized UI and error messages.
- Listing URL parser, server-checked detail routing, correct currency, safe
  previews and Cloudflare Pages integration kit; canonical sharing is OFF by
  default until the listing website is verified.
- Broader widget, rule, backend, and unsigned Android checks. Original app URL,
  logo, splash, five main tabs, package identity and existing data remain.

## Production sequence — require the owner's approval for tested batches

1. Confirm the latest branch and CI/artifacts; test on a demo Firebase project.
   Run the actual signed-in happy path with two test accounts for product/service
   posting, photo upload, reactions, notifications, chat, support, blocking and
   moderation, token balances, renewal and password recovery. No real account
   deletion or actual coin purchase should be part of the smoke test.
2. Review Firebase billing and exact existing deployment. Deploy the two
   `coin_transactions` index directions and wait for readiness. Publish only
   the explicitly reviewed Functions, **never** a broad functions deploy:
   `mutatePostEngagement`, `mutateSellerEngagement`, `coinOperation`,
   `rewardNewProduct`, `rewardNewService`, `projectPublicProfile`,
   `sendChatNotification`, `cleanupDeletedListingChats`,
   `processPendingAccountDeletions`, `adminDeleteUserCompletely`.
   Inspect current pending deletion requests before any deletion-function
   redeployment; do not invoke them to test. Existing 02:00 Baghdad schedule
   stays the same. The old listing chat cleanup becomes non-destructive.
3. Follow [privacy-cutover](privacy-cutover.md): run the public profile backfill
   dry-run using the owner's authorized Firebase session; review counts before
   any separately approved apply. Never print private fields or secret tokens.
   Confirm public profiles contain only the intended display fields.
4. Coordinate the production rules and matching clients as one cutover.
   The older clients directly write wallet/reaction fields and read other users'
   private documents. They will lose those paths once the new restrictions are
   applied. An old build cannot remain fully compatible without retaining the
   problems this repair addresses. Review the maintenance window / update path
   with the owner before restricting production. Smoke-test after deployment;
   rollback code only if compatible with hardened rules. Do not reopen private
   data or wallet manipulation as a rollback workaround.
5. The [listing website integration](../deeplink-web/README.md) is a separate
   authorized hosting deployment and verification. Keep the original application
   at `https://nashwanbayati.github.io/Loqta/`. Only after the canonical link
   domain returns real listing HTML, correct Open Graph, verified assetlinks and
   safe unavailable responses, build with
   `--dart-define=LOQTA_PUBLIC_LISTING_LINKS=true`. With it off, sharing honestly
   copies only listing details rather than pretending a generic store URL opens
   that listing. Verify Facebook and WhatsApp previews and installed Android
   cold/warm opens. iOS Universal Links require the correct team/app association
   and signed device tests; manual iOS publication remains separate.
6. Build/sign the latest Android commit using the activated upload key, verify
   package `com.loqta.nba_markt`, highest versionCode across all tracks, target
   API and 16 KB alignment. Never upload an unsigned artifact or stale build.
   Production Play rollout requires the owner to approve the tested signed
   bundle. No purchase billing setup or store publication is part of this PR.

## Known boundaries

- Weekly reward accrues server-observed elapsed real time; it cannot prove the
  user was personally attending the screen rather than an automated client.
- Authenticated non-owner views are deduplicated per day; guest browsing is not
  counted and never writes to the production listing. Historical engagement
  arrays remain for migration compatibility.
- Existing legacy bearer download tokens cannot be revoked merely by rules.
  No historical chat media migration or account deletion was performed.
- Real Google/SMS login, device push delivery, native links, Play signing and
  social scrapers require authorized device/service tests in addition to CI.
