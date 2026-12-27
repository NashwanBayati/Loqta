'use strict';
// This is a one-off, approved restoration of exactly the currently expired
// 68 public test listings. Dry-run is default. It never writes coin balances,
// ownership, images, dates of creation, notifications or other collections.
const crypto = require('node:crypto');
const PROJECT = 'nashwanapp-8c598';
const EXPECTED_COUNT = 68;
const EXPECTED_ID_DIGEST = '32e2f6bac77fc56e164d0f3acfe30a7ee5216073f16d7067fe2e256182cad863';
const DAY_MS = 86400000;
function expiryMillis(value) {
  if (value && typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value !== 'string') return NaN;
  // Older imported documents include ISO timestamps and local calendar dates.
  return Date.parse(value);
}
function plan(snapshot, now) {
  const expired = snapshot.docs.filter(doc => {
    const ms = expiryMillis(doc.get('expiresAt'));
    return Number.isFinite(ms) && ms <= now;
  });
  const ids = expired.map(doc => doc.id).sort();
  const digest = crypto.createHash('sha256').update(JSON.stringify(ids)).digest('hex');
  return {expired, ids, digest, scanned: snapshot.size, count: expired.length};
}
function assertApproved(planResult) {
  if (planResult.count !== EXPECTED_COUNT || planResult.digest !== EXPECTED_ID_DIGEST) {
    throw new Error('Approved set differs from current expired listings; stop for owner review.');
  }
}
async function main() {
  const args = process.argv.slice(2);
  const arg = name => args[args.indexOf(name) + 1];
  if (!args.includes('--project') || arg('--project') !== PROJECT) throw new Error('Explicit correct project is required.');
  const apply = args.includes('--apply');
  if (apply && (!args.includes('--confirm-project') || arg('--confirm-project') !== PROJECT)) {
    throw new Error('Apply requires --confirm-project with the same project.');
  }
  if (process.env.FIRESTORE_EMULATOR_HOST) throw new Error('This one-off production script must not be pointed at an emulator.');
  const admin = require('firebase-admin');
  admin.initializeApp({projectId: PROJECT});
  const db = admin.firestore();
  const start = Date.now();
  const end = admin.firestore.Timestamp.fromMillis(start + 180 * DAY_MS);
  const query = db.collection('products').select('expiresAt');
  try {
    const before = plan(await query.get(), start);
    console.log(JSON.stringify({mode:apply?'apply':'dry-run',scanned:before.scanned,expired:before.count,digest:before.digest,
      approvedSet:before.count===EXPECTED_COUNT&&before.digest===EXPECTED_ID_DIGEST,newExpiry:end.toDate().toISOString()}));
    assertApproved(before);
    if (!apply) return;
    // The transaction's query read protects the exact authorized set from
    // concurrent expiry/renewal edits. One atomic write, 68 documents.
    const committed = await db.runTransaction(async tx => {
      const current = plan(await tx.get(query), start);
      assertApproved(current);
      for (const doc of current.expired) tx.update(doc.ref,{expiresAt:end});
      return current.ids;
    });
    const after = await query.get();
    const renewedIds = new Set(committed);
    const verified = after.docs.filter(doc => renewedIds.has(doc.id) && expiryMillis(doc.get('expiresAt')) === end.toMillis()).length;
    console.log(JSON.stringify({committed:committed.length,verified,expiresAt:end.toDate().toISOString(),otherFieldsModified:false}));
    if (verified !== EXPECTED_COUNT) throw new Error('Post-commit verification differs; inspect safely without rerunning the write.');
  } finally { await admin.app().delete(); }
}
if (require.main === module) main().catch(error => {
  console.error('Restoration stopped:',error.message);
  process.exitCode = 1;
});
module.exports = {expiryMillis,plan,assertApproved};
