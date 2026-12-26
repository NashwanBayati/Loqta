# LOQTA privacy cutover (staged, not deployed)

## Firestore profile boundary

Existing `users/{uid}` remains the canonical private account document. The
owner and currently authorized administrators can read it; other users cannot
read/query it. This keeps old account fields intact rather than deleting the
owner's email, phone number, legacy home points, wallet or role information.
Existing `users/{uid}/private_settings/{locations,whatsapp}` stay owner-only
with the existing validation; this migration does not write or clear them.

The public `public_profiles/{uid}` document is a trusted **replacement**
projection: display name, approved avatar reference, follower count, seller
rating average and seller rating count. No email, phone, locations, roles,
tokens, ledger, or referral metadata. Guests/local-only records are not
projected. Public get (not collection listing) is available; client writes
are always denied. Support request authorization checks the configured
administrator in Firestore rules, not by reading the administrator's profile.

Deploy only after explicit review:
1. Integrate `exports.projectPublicProfile =
   require('./public_profiles').createPublicProfileTrigger(functions, admin)`
   after Firebase Admin initialization. Ensure account deletion also removes
   `public_profiles/{uid}` (the trigger is a second cleanup guarantee).
   Do not run any existing deletion functions.
2. Run `node functions/scripts/backfill-public-profiles.js --project
   nashwanapp-8c598` in the user's authorized Firebase session for a dry run.
   It prints counts only and writes nothing. Inspect counts, approve separately,
   then run the same script with `--apply --confirm-project nashwanapp-8c598`.
   Confirm rerun dry-run has no missing/stale/orphaned projections. Projection
   transactions re-read current data and cannot resurrect deleted users.
3. Before restricting production reads, release the new application to clients
   able to use the projection; use a coordinated cutoff for older app builds,
   whose seller-profile UI used the private user document. Old clients cannot
   keep cross-account reads indefinitely without retaining the privacy leak.
   Do not deploy restrictive rules while an unsupported client is assumed to
   work; inform the owner of the migration window and force-update considerations.
4. Apply the matching Firestore rules only after a test account acceptance run:
   owner reads/edits own profile, other account reads projection but not private
   fields, support request arrives, admin edit projects safely, two-account
   follow/rating and chat work. Do not copy private values into public profiles.
   Wallet/rating/role writes are never sent by authentication/profile saves.

## Authentication

The real login page now accepts email + password, and Google remains unchanged.
The password recovery button opens a separate form using Firebase Auth's real
reset-link email API; valid but unknown email is deliberately indistinguishable
from any other valid address. Phone/password lookup has been removed. The UI
explains that phone sign-in is unavailable pending a verified SMS setup. A real
phone OTP rollout requires provider/region configuration, app verification
(reCAPTCHA/native verification), billing/limits, testing on signed Android/iOS
and in-browser, and verified credential linking to existing accounts. Do not
reuse a public phone-to-email query or testing bypass.

## Storage

Listing image objects in owner-scoped paths remain publicly retrievable by
their existing links. Writes are owner/admin only, accepted image types and
10 MiB limit; list access owner/admin only. Old flat product image URLs remain
readable; no arbitrary updates (the old unused form cannot write its flat path).
Legacy admin ad paths remain readable and admin writable.

New chat attachments use immutable
`chat_images/{chatId}/{senderUid}/{128-bit-random-hex}` Storage paths, not bearer
download URLs. The authenticated uploader must be a chat participant; only
participants can fetch via the Firebase Storage SDK. Message creation rules
also reject blocked users and incompatible new attachment URLs. SDK access to
old flat chat objects is denied because path names do not prove ownership.
Historical messages continue to display known Firebase-hosted URLs. **Those
old download tokens remain bearer credentials until rotated/revoked.** Do not
claim Storage rules alone revoke an existing token. A separate, approved
migration must inventory messages/objects using Admin access, associate each
unambiguous object with its real chat and sender, copy privately, update links
atomically, then revoke/delete historical tokens only after verifying reads
through the new client. Ambiguous or missing objects require owner review.
Never print or share historical private links during the migration. Add trusted
attachment cleanup when deleting a chat/account; do not allow either participant
to delete an already delivered attachment. Failed uploads may be orphaned, so
cleanup should be server-side rather than remove a potentially delivered file.

Storage and Firestore emulator tests passed for public listing reads, scoped writes,
non-participant/guest/admin denial, participant reads, and old chat membership.
Before production, test actual signed-in chat upload/fetch on web/Android/iOS. Check CORS and Firebase's
Firestore authorization permission for cross-service Storage rules. Older
clients sending a tokenized URL must upgrade before enabling the strict rule.
