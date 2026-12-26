'use strict';

const functions = require('firebase-functions');
const admin = require('firebase-admin');
const crypto = require('node:crypto');

const idPattern = /^[A-Za-z0-9_-]{1,128}$/;
const DAY_MS = 24 * 60 * 60 * 1000;
const invalid = (message) => new functions.https.HttpsError('invalid-argument', message);
const denied = (message) => new functions.https.HttpsError('permission-denied', message);
const missing = (message) => new functions.https.HttpsError('not-found', message);
const validId = (value) => typeof value === 'string' && idPattern.test(value);
const count = (value, fallback = 0) => Number.isSafeInteger(value) && value >= 0 ? value : fallback;
const clamp = (value, min, max) => Math.min(max, Math.max(min, Number.isFinite(value) ? value : min));
const text = (value, max = 120) => typeof value === 'string' ? value.trim().slice(0, max) : '';
const strings = (value) => Array.isArray(value) ? value.filter(v => typeof v === 'string') : [];
const timestampMillis = (value) => {
  if (value && typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value === 'string') return Date.parse(value);
  return NaN;
};

function requester(context) {
  const uid = context?.auth?.uid;
  if (!validId(uid) || !context.auth.token?.firebase?.sign_in_provider ||
      context.auth.token.firebase.sign_in_provider === 'anonymous') {
    throw new functions.https.HttpsError('unauthenticated', 'Sign in to interact with this listing.');
  }
  return uid;
}

function exactKeys(data, allowed) {
  if (!data || typeof data !== 'object' || Array.isArray(data) ||
      Object.keys(data).some(key => !allowed.includes(key))) {
    throw invalid('Unsupported engagement fields.');
  }
}

function notificationKey(type, ...parts) {
  return `${type}_${crypto.createHash('sha256').update(JSON.stringify(parts)).digest('hex')}`;
}

function actorName(user, context) {
  // Name comes from the signed-in actor's existing account, never the request.
  return text(user.name) || text(context.auth.token.name) || 'مستخدم';
}

function eligible(data, kind, now) {
  if (!text(data[kind === 'product' ? 'name' : 'title'], 200)) return false;
  if (kind === 'product' && data.isInStock === false) return false;
  if (data.expiresAt !== undefined && data.expiresAt !== null) {
    const expiry = timestampMillis(data.expiresAt);
    if (!Number.isFinite(expiry) || expiry <= now) return false;
  }
  return true;
}

function setMembership(list, uid, desired) {
  const wasMember = list.includes(uid);
  if (wasMember === desired) return {list, changed: false};
  return {list: desired ? [...list, uid] : list.filter(id => id !== uid), changed: true};
}

function ranking(data, kind, viewCount, likeCount, savedCount, now) {
  const engagementScore = clamp(
    Math.log10(viewCount + 1) * 25 + Math.log10(likeCount + 1) * 35 +
      Math.log10(savedCount + 1) * 25, 0, 100);
  const created = timestampMillis(kind === 'product' ? data.createdAt : data.postedAt);
  const ageDays = Number.isFinite(created) ? Math.trunc((now - created) / DAY_MS) : 0;
  const freshnessScore = clamp((1 - ageDays / 30) * 100, 0, 100);
  const imageCount = Array.isArray(data.images) && data.images.length > 0
    ? data.images.length : kind === 'product' && text(data.imageUrl, 2048) ? 1 : 0;
  const attributes = kind === 'product' && data.attributes &&
      typeof data.attributes === 'object' && !Array.isArray(data.attributes)
    ? Object.values(data.attributes).filter(v => v !== null && v !== undefined &&
      (typeof v !== 'string' || !!v.trim()) && (!Array.isArray(v) || !!v.length)).length : 0;
  const qualityScore = clamp(Math.min(imageCount, 4) / 4 * 40 +
      Math.min(text(data.description, 200).length, 200) / 200 * 30 +
      (text(data.city) ? 10 : 0) +
      (text(kind === 'product' ? data.brand : data.name) ? 10 : 0) +
      Math.min(attributes, 5) / 5 * 10, 0, 100);
  const reviewCount = count(data.reviewCount);
  const ratingScore = clamp(((reviewCount * clamp(data.rating, 0, 5) + 5 * 3.8) /
          (reviewCount + 5)) / 5 * 100, 0, 100);
  // Relevance is not a user-editable ranking override.
  const discoverScore = clamp(50 * .35 + freshnessScore * .25 + qualityScore * .15 +
      engagementScore * .15 + ratingScore * .10, 0, 100);
  return {engagementScore, discoverScore};
}

/**
 * Trusted interaction entry point, with injectable db/clock for emulator tests.
 * Existing public arrays and legacy like-count offsets are preserved; setting an
 * already-set state is a no-op. No admin SDK call is made from the client.
 */
async function mutatePostEngagementImpl(data, context, db = admin.firestore(), clock = Date.now) {
  const uid = requester(context);
  exactKeys(data, ['kind', 'id', 'action', 'value']);
  if (!['product', 'service'].includes(data.kind) || !validId(data.id) ||
      !['like', 'save', 'view'].includes(data.action) ||
      (data.action === 'view' ? data.value !== undefined : typeof data.value !== 'boolean')) {
    throw invalid('Invalid listing engagement request.');
  }
  const {kind, id, action, value} = data;
  const now = clock();
  const postRef = db.collection(kind === 'product' ? 'products' : 'services').doc(id);
  const actorRef = db.collection('users').doc(uid);

  return db.runTransaction(async tx => {
    const [postSnap, actorSnap] = await Promise.all([tx.get(postRef), tx.get(actorRef)]);
    if (!actorSnap.exists || actorSnap.data().accountDeletionPending === true) {
      throw denied('A current account is required.');
    }
    if (!postSnap.exists) throw missing('Listing not found.');
    const post = postSnap.data();
    const owner = post[kind === 'product' ? 'sellerId' : 'ownerId'];
    if (!validId(owner)) throw denied('Listing owner is unavailable.');
    const oldLikes = strings(post.likedBy);
    // Materialize the legacy fallback before altering likes, so saving and
    // liking become independent without erasing any existing membership.
    const oldSaves = Array.isArray(post.savedBy) ? strings(post.savedBy) : oldLikes.slice();
    let likedBy = oldLikes;
    let savedBy = oldSaves;
    let likeCount = Math.max(count(post.likeCount, oldLikes.length), oldLikes.length);
    let viewCount = count(post.viewCount);
    const patch = {};
    let changed = false;
    let notify = false;

    if (!eligible(post, kind, now) && !(action !== 'view' && value === false)) {
      throw denied('This listing is no longer available.');
    }
    if (action === 'like') {
      const result = setMembership(oldLikes, uid, value);
      likedBy = result.list;
      changed = result.changed;
      if (changed) {
        likeCount = Math.max(likedBy.length, likeCount + (value ? 1 : -1));
        patch.likedBy = likedBy;
        patch.likeCount = likeCount;
        if (!Array.isArray(post.savedBy)) patch.savedBy = savedBy;
        notify = value && owner !== uid;
      }
    } else if (action === 'save') {
      const result = setMembership(oldSaves, uid, value);
      savedBy = result.list;
      changed = result.changed;
      if (changed) patch.savedBy = savedBy;
    } else {
      // Only genuine signed-in non-owner users contribute views. At most one
      // count per post and UTC calendar day. Ledger belongs to the viewer and
      // is inaccessible to clients; account deletion can clear its subtree.
      if (owner !== uid) {
        const viewRef = actorRef.collection('engagement_views').doc(`${kind}_${id}`);
        const marker = await tx.get(viewRef);
        const day = Math.floor(now / DAY_MS);
        if (!marker.exists || marker.data().day !== day) {
          changed = true;
          viewCount += 1;
          patch.viewCount = viewCount;
          tx.set(viewRef, {day, updatedAt: admin.firestore.FieldValue.serverTimestamp()});
        }
      }
    }

    // One stable notification per actor/listing keeps unlike/re-like from
    // flooding the seller inbox. Preserve old unread notifications.
    if (notify) {
      const notificationRef = db.collection('users').doc(owner).collection('notifications')
        .doc(notificationKey('post_like', kind, id, uid));
      const [oldNotification, ownerSnap] = await Promise.all([
        tx.get(notificationRef), tx.get(db.collection('users').doc(owner)),
      ]);
      if (!oldNotification.exists && ownerSnap.exists) {
        const name = actorName(actorSnap.data(), context);
        tx.create(notificationRef, {
          type: 'post_like', message: `${name} أعجب بمنشورك`, actorId: uid,
          actorName: name, postId: id, postType: kind,
          postTitle: text(post[kind === 'product' ? 'name' : 'title'], 200),
          isRead: false, createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        patch.hasNewLikesForSeller = true;
      }
    }

    if (changed) {
      Object.assign(patch, ranking(post, kind, viewCount, likeCount, savedBy.length, now));
      tx.update(postRef, patch);
    }
    return {changed, liked: likedBy.includes(uid), saved: savedBy.includes(uid),
      likeCount, viewCount};
  });
}

/** Server-owned seller follow/rating aggregates, with a single relation per actor. */
async function mutateSellerEngagementImpl(data, context, db = admin.firestore()) {
  const uid = requester(context);
  exactKeys(data, ['sellerId', 'action', 'value']);
  if (!validId(data.sellerId) || uid === data.sellerId ||
      !['follow', 'rate'].includes(data.action) ||
      (data.action === 'follow' ? typeof data.value !== 'boolean'
        : !Number.isInteger(data.value) || data.value < 1 || data.value > 5)) {
    throw invalid('Invalid seller engagement request.');
  }
  const {sellerId, action, value} = data;
  const actorRef = db.collection('users').doc(uid);
  const sellerRef = db.collection('users').doc(sellerId);
  const relationRef = sellerRef.collection(action === 'follow' ? 'followers' : 'seller_ratings').doc(uid);
  const notificationRef = sellerRef.collection('notifications').doc(notificationKey(
    action === 'follow' ? 'seller_follow' : 'seller_rating', sellerId, uid));

  return db.runTransaction(async tx => {
    const [actor, seller, relation, notification] = await Promise.all([
      tx.get(actorRef), tx.get(sellerRef), tx.get(relationRef), tx.get(notificationRef),
    ]);
    if (!actor.exists || actor.data().accountDeletionPending === true) throw denied('A current account is required.');
    if (!seller.exists || seller.data().accountDeletionPending === true) throw missing('Seller unavailable.');
    const name = actorName(actor.data(), context);
    const old = seller.data();
    if (action === 'follow') {
      const previous = relation.exists;
      const followerCount = count(old.followerCount);
      if (previous === value) return {following: previous, followerCount, changed: false};
      const next = Math.max(0, followerCount + (value ? 1 : -1));
      const followingRef = actorRef.collection('following').doc(sellerId);
      if (value) {
        tx.set(relationRef, {userId: uid, createdAt: admin.firestore.FieldValue.serverTimestamp()});
        tx.set(followingRef, {sellerId, createdAt: admin.firestore.FieldValue.serverTimestamp()});
        if (!notification.exists) tx.create(notificationRef, {
          type: 'seller_follow', message: `${name} بدأ بمتابعتك`, actorId: uid, actorName: name,
          targetType: 'seller_profile', targetId: sellerId, isRead: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      } else {
        tx.delete(relationRef);
        tx.delete(followingRef);
      }
      tx.update(sellerRef, {followerCount: next});
      tx.update(actorRef, {followingCount: Math.max(0, count(actor.data().followingCount) + (value ? 1 : -1))});
      return {following: value, followerCount: next, changed: true};
    }

    const oldCount = count(old.sellerRatingCount);
    const oldAvg = clamp(old.sellerRatingAvg, 0, 5);
    const previous = relation.exists ? relation.data().rating : null;
    if (previous === value) return {rating: value, changed: false, ratingCount: oldCount, ratingAvg: oldAvg};
    const replaces = Number.isInteger(previous) && previous >= 1 && previous <= 5 && oldCount > 0;
    const ratingCount = oldCount + (replaces ? 0 : 1);
    const ratingAvg = clamp((oldAvg * oldCount - (replaces ? previous : 0) + value) / ratingCount, 0, 5);
    tx.set(relationRef, {userId: uid, rating: value, updatedAt: admin.firestore.FieldValue.serverTimestamp()});
    tx.update(sellerRef, {sellerRatingCount: ratingCount, sellerRatingAvg: ratingAvg});
    if (!notification.exists) tx.create(notificationRef, {
      type: 'seller_rating', message: `${name} قيّمك ${value} من 5`, actorId: uid, actorName: name,
      rating: value, targetType: 'seller_profile', targetId: sellerId, isRead: false,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return {rating: value, changed: true, ratingCount, ratingAvg};
  });
}

module.exports = {
  mutatePostEngagement: functions.https.onCall((data, context) => mutatePostEngagementImpl(data, context)),
  mutateSellerEngagement: functions.https.onCall((data, context) => mutateSellerEngagementImpl(data, context)),
  mutatePostEngagementImpl, mutateSellerEngagementImpl, ranking,
};
