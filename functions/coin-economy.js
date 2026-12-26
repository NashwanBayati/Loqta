'use strict';

const crypto = require('node:crypto');
const functions = require('firebase-functions');
const admin = require('firebase-admin');

const AMOUNTS = Object.freeze({
  product: 10, service: 10, daily: 3, referralInviter: 50, referralInvitee: 20,
  weekly: 100, weeklyBonus: 1000, boost: 30,
});
const STATIONS = Object.freeze({
  name: 20, governorate: 20, photo: 30, first_product: 50, first_service: 50,
  first_favorite: 30, three_products: 80, five_favorites: 80,
  weekly_three: 100, treasure: 500,
});
const RENEWALS = Object.freeze({'7': 30, '30': 100});
const SPIN = Object.freeze([10, 50, 25, 10, 100, 25, 10, 500]);
const DAY_MS = 86400000;
const TARGET_SECONDS = 300;
const MAX_HEARTBEAT_GAP_SECONDS = 25;
// A modest abuse guard on rewards, never on publishing itself.
const MAX_LISTING_REWARDS_PER_DAY = 10;
const MAX_REFERRAL_REWARDS_PER_DAY = 10;

const err = (code, message = code) => new functions.https.HttpsError(code, message);
function requireAuth(context) {
  const auth = context && context.auth;
  if (!auth || !auth.uid || auth.token?.firebase?.sign_in_provider === 'anonymous') {
    throw err('unauthenticated');
  }
  return auth.uid;
}
const dayKey = (ms) => new Date(ms + 3 * 3600000).toISOString().slice(0, 10);
const millis = (value) => {
  if (value && typeof value.toMillis === 'function') return value.toMillis();
  if (typeof value === 'string') {
    const ms = Date.parse(value);
    return Number.isFinite(ms) ? ms : null;
  }
  return null;
};
function safeId(raw) {
  if (typeof raw !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(raw)) {
    throw err('invalid-argument', 'INVALID_ID');
  }
  return raw;
}
function safeBalance(data) {
  const amount = data.coins ?? 0;
  if (!Number.isSafeInteger(amount) || amount < 0) throw err('failed-precondition', 'BALANCE_REVIEW_REQUIRED');
  return amount;
}
const safeKeys = (value) => Array.isArray(value)
  ? [...new Set(value.filter((x) => typeof x === 'string'))] : [];
const idFor = (...parts) => crypto.createHash('sha256').update(JSON.stringify(parts)).digest('hex');
const codeFor = (uid) => crypto.createHash('sha256').update('loqta:' + uid).digest('hex').slice(0, 12).toUpperCase();
const hasText = (value) => typeof value === 'string' && value.trim().length > 0;
const present = (value) => value && typeof value === 'object' && !Array.isArray(value);
const validLocation = (p) => present(p) && Number.isFinite(p.latitude) &&
  Number.isFinite(p.longitude) && Math.abs(p.latitude) <= 90 && Math.abs(p.longitude) <= 180 &&
  hasText(p.governorate);
function presenceStep(old, now, active) {
  const key = dayKey(now);
  const oldSeconds = old?.dayKey === key ? Math.max(0, Math.min(TARGET_SECONDS,
    Number.isSafeInteger(old.seconds) ? old.seconds : 0)) : 0;
  if (typeof old?.dayKey === 'string' && old.dayKey > key) return old;
  const previous = old?.dayKey === key ? millis(old.lastAt) : null;
  const elapsed = previous === null ? 0 : Math.floor((now - previous) / 1000);
  // Only short, server-observed intervals count; long gaps never count as stay.
  if (previous !== null && previous > now) return old;
  const credit = old?.active === true && elapsed >= 0 &&
    elapsed <= MAX_HEARTBEAT_GAP_SECONDS ? elapsed : 0;
  return {dayKey: key, seconds: Math.min(TARGET_SECONDS, oldSeconds + credit),
    active, lastAt: admin.firestore.Timestamp.fromMillis(now)};
}

function ledgerRef(db, uid, ...event) {
  return db.collection('coin_transactions').doc(idFor(uid, ...event));
}
function ledger(tx, db, uid, ref, amount, reason, now, postId = null, extra = {}) {
  const type = amount < 0 ? 'spend' : 'reward';
  tx.create(ref, {transactionId: ref.id, userId: uid, type, amount, reason,
    postId, createdAt: admin.firestore.Timestamp.fromMillis(now), ...extra});
  if (amount > 0) {
    tx.create(db.collection('users').doc(uid).collection('notifications').doc(ref.id), {
      type: 'coin_received', message: '+' + amount + ' كوين - ' + reason,
      amount, reason, isRead: false, createdAt: admin.firestore.Timestamp.fromMillis(now),
    });
  }
}
function userData(snap) {
  if (!snap.exists) throw err('failed-precondition', 'PROFILE_REQUIRED');
  const data = snap.data() || {};
  if (data.accountDeletionPending === true) throw err('failed-precondition', 'ACCOUNT_DELETING');
  return data;
}
function activeListing(kind, data, now) {
  if (!data || !hasText(kind === 'product' ? data.name : data.title)) return false;
  if (kind === 'product' && data.isInStock === false) return false;
  const expiry = data.expiresAt == null ? null : millis(data.expiresAt);
  return data.expiresAt == null || (expiry !== null && expiry > now);
}
function listingRewardEligible(kind, data) {
  const title = kind === 'product' ? data.name : data.title;
  return hasText(title) && hasText(data.description) &&
    (kind === 'product' ? Number.isFinite(data.price) && data.price >= 0 : hasText(data.city));
}
async function stationDone(tx, db, uid, data, station) {
  const p = db.collection('products').where('sellerId', '==', uid);
  const s = db.collection('services').where('ownerId', '==', uid);
  const fp = db.collection('products').where('savedBy', 'array-contains', uid);
  const fs = db.collection('services').where('savedBy', 'array-contains', uid);
  const count = async (q, n) => (await tx.get(q.limit(n))).size;
  if (station === 'name') return hasText(data.name) && data.name.trim() !== 'User';
  if (station === 'governorate') {
    const snapshot = await tx.get(db.collection('users').doc(uid).collection('private_settings').doc('locations'));
    const points = snapshot.data() || {};
    return validLocation(points.home) || validLocation(points.work) || hasText(data.homeGovernorate1);
  }
  if (station === 'photo') return hasText(data.profileImageUrl);
  if (station === 'first_product') return await count(p, 1) >= 1;
  if (station === 'first_service') return await count(s, 1) >= 1;
  if (station === 'three_products') return await count(p, 3) >= 3;
  if (station === 'first_favorite' || station === 'five_favorites') {
    const n = station === 'first_favorite' ? 1 : 5;
    return (await count(fp, n)) + (await count(fs, n)) >= n;
  }
  if (station === 'weekly_three') return safeKeys(data.weeklyStayPlan?.completedDayKeys).length >= 3;
  if (station === 'treasure') {
    for (const id of Object.keys(STATIONS).filter((x) => x !== 'treasure')) {
      if (!await stationDone(tx, db, uid, data, id)) return false;
    }
    return true;
  }
  return false;
}

// Pure backend entry point exported separately from the deployed callable so the
// integration suite can exercise it against a synthetic Firestore emulator.
async function executeCoinOperation(db, uid, input, now = Date.now(), randomInt = crypto.randomInt) {
  const action = input?.action;
  if (typeof action !== 'string') throw err('invalid-argument');
  const allowedFields = {
    dailyLogin: [], spin: [], heartbeat: [], pauseStay: [], weeklyClaim: [],
    station: ['stationId'], boost: ['kind', 'postId'], renew: ['postId', 'days'],
    referral: ['code'],
  };
  if (!Object.hasOwn(allowedFields, action) ||
      Object.keys(input).some((k) => k !== 'action' && !allowedFields[action].includes(k))) {
    throw err('invalid-argument', 'UNSUPPORTED_COIN_OPERATION');
  }
  const key = dayKey(now);
  const ref = db.collection('users').doc(uid);
  const timestamp = admin.firestore.Timestamp.fromMillis(now);
  return db.runTransaction(async (tx) => {
    const data = userData(await tx.get(ref));
    let balance = safeBalance(data);
    if (action === 'heartbeat' || action === 'pauseStay') {
      const state = presenceStep(data.weeklyPresence, now, action === 'heartbeat');
      tx.update(ref, {weeklyPresence: state});
      return {success: true, balance, dayKey: state.dayKey, seconds: state.seconds};
    }
    if (action === 'dailyLogin' || action === 'spin') {
      const stateField = action === 'dailyLogin' ? 'dailyLoginDayKey' : 'dailySpinDayKey';
      const reason = action === 'dailyLogin' ? 'مكافأة تسجيل الدخول اليومي' : 'عجلة الحظ اليومية';
      const event = ledgerRef(db, uid, action, key);
      const old = await tx.get(event);
      if (data[stateField] === key || old.exists) return {success: false, alreadyClaimedToday: true, alreadySpunToday: action === 'spin', balance, coinsWon: old.data()?.amount ?? 0};
      // A legacy client could have already claimed today before the cutover.
      // Preserve that ledger, without crediting again. The same index serves wallet history.
      const dayStart = Date.parse(key + 'T00:00:00+03:00');
      const legacy = await tx.get(db.collection('coin_transactions')
        .where('userId', '==', uid)
        .where('createdAt', '>=', admin.firestore.Timestamp.fromMillis(dayStart))
        .where('createdAt', '<', admin.firestore.Timestamp.fromMillis(dayStart + DAY_MS)));
      if (legacy.docs.some((doc) => doc.data().reason === reason && doc.data().amount > 0)) {
        tx.update(ref, {[stateField]: key});
        return {success: false, alreadyClaimedToday: true, alreadySpunToday: action === 'spin', balance};
      }
      const amount = action === 'dailyLogin' ? AMOUNTS.daily : SPIN[randomInt(SPIN.length)];
      balance += amount;
      tx.update(ref, {coins: balance, [stateField]: key});
      ledger(tx, db, uid, event, amount, reason, now);
      return {success: true, balance, coinsWon: amount};
    }
    if (action === 'weeklyClaim') {
      const plan = data.weeklyStayPlan || {};
      const days = safeKeys(plan.completedDayKeys);
      if (days.includes(key)) return {success: false, alreadyClaimedToday: true, balance};
      if (days.length >= 7) return {success: false, alreadyCompleted: true, balance};
      const state = data.weeklyPresence || {};
      if (state.dayKey !== key || state.seconds < TARGET_SECONDS)
        return {success: false, insufficientStay: true, balance};
      const event = ledgerRef(db, uid, action, key);
      if ((await tx.get(event)).exists) return {success: false, alreadyClaimedToday: true, balance};
      days.push(key);
      const bonusGranted = days.length === 7 && plan.completionBonusAwarded !== true;
      const amount = AMOUNTS.weekly + (bonusGranted ? AMOUNTS.weeklyBonus : 0);
      balance += amount;
      tx.update(ref, {coins: balance, weeklyStayPlan: {
        ...plan, completedDayKeys: days, lastClaimDayKey: key,
        completionBonusAwarded: bonusGranted || plan.completionBonusAwarded === true,
        updatedAt: timestamp,
      }});
      ledger(tx, db, uid, event, amount,
        bonusGranted ? 'إكمال خطة 7 أيام + مكافأة 1000 كوين' : 'مكافأة البقاء 5 دقائق - اليوم ' + days.length, now);
      return {success: true, balance, awardedCoins: amount, bonusGranted};
    }
    if (action === 'station') {
      const station = input.stationId;
      if (!Object.hasOwn(STATIONS, station)) throw err('invalid-argument', 'INVALID_STATION');
      const claimed = safeKeys(data.treasureMap?.claimedStations);
      const event = ledgerRef(db, uid, action, station);
      if (claimed.includes(station) || (await tx.get(event)).exists) return {success: true, balance, alreadyClaimed: true};
      if (!await stationDone(tx, db, uid, data, station)) return {success: false, balance, taskIncomplete: true};
      const amount = STATIONS[station];
      balance += amount; claimed.push(station);
      tx.update(ref, {coins: balance, treasureMap: {...(data.treasureMap || {}), claimedStations: claimed}});
      ledger(tx, db, uid, event, amount, 'خريطة الكنز: ' + station, now);
      return {success: true, balance, awardedCoins: amount};
    }
    if (action === 'boost' || action === 'renew') {
      const kind = action === 'renew' ? 'product' : input.kind;
      if (kind !== 'product' && kind !== 'service') throw err('invalid-argument');
      const id = safeId(input.postId);
      const post = db.collection(kind === 'product' ? 'products' : 'services').doc(id);
      const snapshot = await tx.get(post);
      if (!snapshot.exists) return {success: false, notOwner: true, balance};
      const listing = snapshot.data();
      if (listing[kind === 'product' ? 'sellerId' : 'ownerId'] !== uid) return {success: false, notOwner: true, balance};
      if (action === 'boost') {
        if (!activeListing(kind, listing, now)) return {success: false, expired: true, balance};
        const end = millis(listing.boostUntil);
        if (end !== null && end > now) return {success: false, alreadyBoosted: true, balance, boostUntil: end};
        const count = data.dailyBoostDayKey === key && Number.isSafeInteger(data.dailyBoostCount) ? data.dailyBoostCount : 0;
        if (count >= 3) return {success: false, dailyLimitReached: true, balance};
        if (balance < AMOUNTS.boost) return {success: false, insufficientCoins: true, balance};
        const event = ledgerRef(db, uid, action, kind, id, key);
        if ((await tx.get(event)).exists) return {success: false, alreadyBoosted: true, balance};
        const until = now + DAY_MS;
        balance -= AMOUNTS.boost;
        tx.update(ref, {coins: balance, dailyBoostDayKey: key, dailyBoostCount: count + 1});
        tx.update(post, {isBoosted: true, boostUntil: admin.firestore.Timestamp.fromMillis(until)});
        ledger(tx, db, uid, event, -AMOUNTS.boost, (kind === 'product' ? 'تمييز المنتج' : 'تمييز الخدمة') + ' لمدة 24 ساعة', now, id);
        return {success: true, balance, boostUntil: until};
      }
      const days = input.days;
      if (!Number.isInteger(days) || !Object.hasOwn(RENEWALS, String(days))) throw err('invalid-argument', 'INVALID_RENEWAL');
      const cost = RENEWALS[String(days)];
      const expiry = millis(listing.expiresAt);
      if (expiry === null) return {success: false, balance, invalidExpiry: true};
      // Same duration on same listing/day is idempotent, including a retry after a timeout.
      const event = ledgerRef(db, uid, action, id, days, key);
      const previous = await tx.get(event);
      if (previous.exists) return {success: true, balance, alreadyRenewed: true, expiresAt: millis(listing.expiresAt)};
      if (balance < cost) return {success: false, insufficientCoins: true, balance};
      const until = Math.max(now, expiry) + days * DAY_MS;
      balance -= cost;
      tx.update(ref, {coins: balance});
      tx.update(post, {expiresAt: admin.firestore.Timestamp.fromMillis(until)});
      ledger(tx, db, uid, event, -cost, 'تمديد المنتج ' + days + ' يوم', now, id);
      return {success: true, balance, expiresAt: until};
    }
    if (action === 'referral') {
      const ownCode = hasText(data.referralCode) ? data.referralCode : codeFor(uid);
      const code = typeof input.code === 'string' ? input.code.trim().toUpperCase() : '';
      if (!code || data.referredBy) {
        if (!hasText(data.referralCode)) tx.update(ref, {referralCode: ownCode});
        return {success: true, balance, referralApplied: false};
      }
      if (!/^[A-Z0-9]{6,12}$/.test(code) || code === ownCode) return {success: false, balance, invalidCode: true};
      const found = await tx.get(db.collection('users').where('referralCode', '==', code).limit(2));
      if (found.size !== 1 || found.docs[0].id === uid) return {success: false, balance, invalidCode: true};
      const inviter = found.docs[0];
      const inviterData = userData(inviter);
      if (inviterData.authProvider === 'guest' || inviterData.authProvider === 'local') return {success: false, balance, invalidCode: true};
      const invitedCount = inviterData.referralRewardDayKey === key && Number.isSafeInteger(inviterData.referralRewardDayCount) ? inviterData.referralRewardDayCount : 0;
      if (invitedCount >= MAX_REFERRAL_REWARDS_PER_DAY) return {success: false, balance, dailyLimitReached: true};
      const newEvent = ledgerRef(db, uid, action, 'invitee');
      const inviterEvent = ledgerRef(db, inviter.id, action, uid);
      if ((await tx.get(newEvent)).exists || (await tx.get(inviterEvent)).exists) return {success: false, balance};
      const inviterBalance = safeBalance(inviterData);
      balance += AMOUNTS.referralInvitee;
      tx.update(ref, {referralCode: ownCode, referredBy: inviter.id, coins: balance});
      tx.update(inviter.ref, {coins: inviterBalance + AMOUNTS.referralInviter, referralRewardDayKey: key, referralRewardDayCount: invitedCount + 1});
      ledger(tx, db, uid, newEvent, AMOUNTS.referralInvitee, 'تسجيل عبر رمز إحالة', now);
      ledger(tx, db, inviter.id, inviterEvent, AMOUNTS.referralInviter, 'دعوة صديق', now);
      return {success: true, balance, referralApplied: true};
    }
    throw err('invalid-argument');
  });
}

async function awardNewListing(db, kind, id, expectedOwner, now = Date.now()) {
  const post = db.collection(kind === 'product' ? 'products' : 'services').doc(id);
  const uid = safeId(expectedOwner);
  const ref = db.collection('users').doc(uid);
  const event = ledgerRef(db, uid, 'newListing', kind, id);
  const key = dayKey(now);
  return db.runTransaction(async (tx) => {
    const [postSnap, userSnap, already] = await Promise.all([tx.get(post), tx.get(ref), tx.get(event)]);
    if (!postSnap.exists || !userSnap.exists || already.exists) return {success: false};
    const listing = postSnap.data();
    const data = userData(userSnap);
    if (listing[kind === 'product' ? 'sellerId' : 'ownerId'] !== uid ||
        !listingRewardEligible(kind, listing) || data.authProvider === 'guest' || data.authProvider === 'local') return {success: false};
    if (typeof data.listingRewardDayKey === 'string' && data.listingRewardDayKey > key) return {success: false};
    const count = data.listingRewardDayKey === key && Number.isSafeInteger(data.listingRewardDayCount) ? data.listingRewardDayCount : 0;
    if (count >= MAX_LISTING_REWARDS_PER_DAY) return {success: false, dailyLimitReached: true};
    const amount = AMOUNTS[kind];
    const balance = safeBalance(data) + amount;
    tx.update(ref, {coins: balance, listingRewardDayKey: key, listingRewardDayCount: count + 1});
    ledger(tx, db, uid, event, amount, kind === 'product' ? 'نشر منتج' : 'نشر خدمة', now, id);
    return {success: true, balance};
  });
}

const coinOperation = functions.https.onCall(async (input, context) => {
  const uid = requireAuth(context);
  if (input?.action === 'referral' && hasText(input.code)) {
    // Referrals are a registration benefit, not a way to credit old accounts.
    const user = await admin.auth().getUser(uid);
    const created = Date.parse(user.metadata.creationTime);
    if (!Number.isFinite(created) || Date.now() - created > 7 * DAY_MS) return {success: false, invalidCode: true};
  }
  return executeCoinOperation(admin.firestore(), uid, input);
});

function isRealListingAccount(user) {
  return !!user && user.disabled !== true && Array.isArray(user.providerData) &&
    user.providerData.some((provider) => typeof provider?.providerId === 'string' && provider.providerId !== 'anonymous');
}
function onCreateListing(kind, path) {
  return functions.firestore.document(path).onCreate(async (snap, context) => {
    const uid = snap.data()?.[kind === 'product' ? 'sellerId' : 'ownerId'];
    if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid)) return null;
    let user;
    try { user = await admin.auth().getUser(uid); }
    catch (e) { if (e.code === 'auth/user-not-found') return null; throw e; }
    if (!isRealListingAccount(user)) return null;
    const creationTime = millis(snap.createTime) ?? Date.parse(context.timestamp);
    if (!Number.isFinite(creationTime)) return null;
    await awardNewListing(admin.firestore(), kind, context.params.listingId, uid, creationTime);
    return null;
  });
}
module.exports = {
  coinOperation,
  rewardNewProduct: onCreateListing('product', 'products/{listingId}'),
  rewardNewService: onCreateListing('service', 'services/{listingId}'),
  // Testable internal exports. Do not spread this module into deployed exports.
  executeCoinOperation, awardNewListing, isRealListingAccount, dayKey, presenceStep, AMOUNTS, STATIONS,
};
