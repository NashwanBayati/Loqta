'use strict';

// Default is dry-run: read only, report aggregate counts, no profile values.
// Applying is deliberately guarded and belongs to a separately approved
// deployment. Use Application Default Credentials in the owner's session.
const admin = require('firebase-admin');
const { COLLECTION, projectProfile, equalProjection, reconcilePublicProfile } = require('../public_profiles');

const args = process.argv.slice(2);
function arg(name) { const i = args.indexOf(name); return i < 0 ? null : args[i + 1]; }
const projectId = arg('--project');
const apply = args.includes('--apply');
if (!projectId || (apply && arg('--confirm-project') !== projectId)) {
  throw new Error('Specify --project PROJECT. Writes require --apply --confirm-project PROJECT.');
}
admin.initializeApp({ projectId });
const db = admin.firestore();

async function walk(collectionName, visit) {
  let last = null;
  for (;;) {
    let query = db.collection(collectionName).orderBy(admin.firestore.FieldPath.documentId()).limit(200);
    if (last != null) query = query.startAfter(last);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) await visit(doc);
    last = page.docs[page.docs.length - 1];
  }
}

(async () => {
  const counts = { mode: apply ? 'apply' : 'dry-run', visited: 0, missing: 0, stale: 0, unchanged: 0, orphaned: 0 };
  await walk('users', async (doc) => {
    counts.visited++;
    const publicDoc = await db.collection(COLLECTION).doc(doc.id).get();
    const expected = projectProfile(doc.data());
    const actual = publicDoc.exists ? publicDoc.data() : null;
    if (equalProjection(expected, actual)) counts.unchanged++;
    else if (!publicDoc.exists) counts.missing++;
    else counts.stale++;
    if (apply && !equalProjection(expected, actual)) await reconcilePublicProfile(db, doc.id);
  });
  await walk(COLLECTION, async (doc) => {
    const user = await db.collection('users').doc(doc.id).get();
    if (!user.exists) {
      counts.orphaned++;
      if (apply) await reconcilePublicProfile(db, doc.id);
    }
  });
  console.log(JSON.stringify(counts, null, 2));
})().catch((error) => { console.error('Backfill failed:', error.code || error.name); process.exitCode = 1; });
