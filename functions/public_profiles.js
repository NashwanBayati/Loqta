'use strict';

const COLLECTION = 'public_profiles';

function safeText(value, fallback, max) {
  return typeof value === 'string' && value.trim().length
    ? value.trim().slice(0, max) : fallback;
}

function safeAvatar(value) {
  if (typeof value !== 'string' || value.length > 2048) return null;
  if (/^assets\/ProfilBild\/foto[1-8]\.png$/.test(value)) return value;
  try {
    const url = new URL(value);
    return url.protocol === 'https:' && !url.username && !url.password ? url.href : null;
  } catch (_) {
    return null;
  }
}

function count(value) {
  return Number.isSafeInteger(value) && value >= 0 ? value : 0;
}

// Never spread a private profile into this document, even for an admin.
function projectProfile(data) {
  if (!data || data.authProvider === 'guest' || data.authProvider === 'local') return null;
  return {
    name: safeText(data.name, 'LOQTA', 120),
    profileImageUrl: safeAvatar(data.profileImageUrl),
    followerCount: count(data.followerCount),
    sellerRatingAvg: typeof data.sellerRatingAvg === 'number' &&
      Number.isFinite(data.sellerRatingAvg) && data.sellerRatingAvg >= 0 && data.sellerRatingAvg <= 5
      ? data.sellerRatingAvg : 0,
    sellerRatingCount: count(data.sellerRatingCount),
  };
}

function equalProjection(left, right) {
  if (left == null || right == null) return left == null && right == null;
  const keys = Object.keys(left);
  return keys.length === Object.keys(right).length &&
    keys.every((key) => Object.prototype.hasOwnProperty.call(right, key) && left[key] === right[key]);
}

// Resolve the current private doc inside the transaction, not the event's
// potentially stale snapshot. A retried/out-of-order trigger can't resurrect a
// deleted profile or overwrite a newer display name.
async function reconcilePublicProfile(db, uid) {
  const user = db.collection('users').doc(uid);
  const target = db.collection(COLLECTION).doc(uid);
  return db.runTransaction(async (tx) => {
    const source = await tx.get(user);
    const existing = await tx.get(target);
    const projected = projectProfile(source.exists ? source.data() : null);
    const current = existing.exists ? existing.data() : null;
    if (equalProjection(projected, current)) return false;
    if (projected == null) tx.delete(target);
    else tx.set(target, projected); // replace; don't preserve accidental fields
    return true;
  });
}

function createPublicProfileTrigger(functions, admin) {
  return functions.firestore.document('users/{uid}').onWrite(async (change, context) => {
    // A wallet-only update doesn't require another read/write.
    const before = projectProfile(change.before.exists ? change.before.data() : null);
    const after = projectProfile(change.after.exists ? change.after.data() : null);
    if (equalProjection(before, after) && change.before.exists === change.after.exists) return null;
    await reconcilePublicProfile(admin.firestore(), context.params.uid);
    return null;
  });
}

module.exports = { COLLECTION, projectProfile, equalProjection, reconcilePublicProfile, createPublicProfileTrigger };
