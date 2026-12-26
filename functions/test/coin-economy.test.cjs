'use strict';

const {before, after, test} = require('node:test');
const assert = require('node:assert/strict');
const admin = require('firebase-admin');
if (!process.env.FIRESTORE_EMULATOR_HOST?.startsWith('127.0.0.1:')) {
  throw new Error('Run only against a local Firestore emulator, never production.');
}
admin.initializeApp({projectId: 'demo-loqta-coin-economy'});
const db = admin.firestore();
const {
  coinOperation, executeCoinOperation, awardNewListing, isRealListingAccount, dayKey, presenceStep,
} = require('../coin-economy');
const today = Date.parse('2026-12-26T14:00:00Z');
const DAY = 86400000;
const stamp = (ms) => admin.firestore.Timestamp.fromMillis(ms);
const u = (id) => db.collection('users').doc(id);
const p = (id) => db.collection('products').doc(id);
const s = (id) => db.collection('services').doc(id);
const t = (id) => db.collection('coin_transactions').doc(id);
const op = (uid, action, fields = {}, now = today) =>
  executeCoinOperation(db, uid, {action, ...fields}, now, () => 1);
const user = async (id, fields = {}) => u(id).set({coins: 100, isAdmin: false, authProvider: 'email', ...fields});
const product = async (id, uid, opts = {}) => p(id).set({sellerId: uid, name: 'Synthetic item', description: 'A real fake fixture', city: 'Baghdad', price: 5, isInStock: true, expiresAt: stamp(today + DAY), ...opts});

before(async () => {
  // Synthetic IDs are unique to this suite; no cleanup outside local emulator.
  await Promise.all([
    user('daily'), user('legacy'), user('bonus', {coins: 500, weeklyStayPlan: {completedDayKeys: ['2026-12-19','2026-12-20','2026-12-21','2026-12-22','2026-12-23','2026-12-24']}}),
    user('station', {name:'Synthetic', profileImageUrl:'fixture.png'}), user('guestprofile',{authProvider:'guest',coins:0}), user('localprofile',{authProvider:'local',coins:0}),
    user('owner', {coins: 500}), user('buyer'), user('poster'), user('referrer', {referralCode:'ABC123'}), user('referred'),
    product('post1','owner'), product('post2','owner'), product('post3','owner'), product('post4','owner'),
    product('expired','owner',{expiresAt:'2026-05-31T13:05:30.532023Z'}),
    product('reward1','poster'), product('guest_reward','guestprofile'), product('local_reward','localprofile'), s('service_reward').set({ownerId:'poster',title:'Synthetic service',description:'Fixture',city:'Baghdad'}),
    t('legacy_daily').set({transactionId:'legacy_daily', userId:'legacy', type:'reward', amount:3, reason:'مكافأة تسجيل الدخول اليومي', createdAt:stamp(today)}),
  ]);
});
after(async () => { await db.terminate(); await admin.app().delete(); });

test('auth gate rejects unauthenticated and anonymous callable requests', async () => {
  assert.equal(typeof coinOperation.run,'function');
  await assert.rejects(coinOperation.run({action:'dailyLogin'},{}), /unauthenticated/i);
  await assert.rejects(coinOperation.run({action:'dailyLogin'},{auth:{uid:'daily',token:{firebase:{sign_in_provider:'anonymous'}}}}), /unauthenticated/i);
});
test('daily login is one trusted credit per Baghdad day; legacy same-day grant respected', async () => {
  assert.equal(dayKey(Date.parse('2026-12-26T21:01:00Z')), '2026-12-27');
  const results = await Promise.all([op('daily','dailyLogin'),op('daily','dailyLogin')]);
  assert.equal(results.filter(r=>r.success).length,1);
  assert.equal((await u('daily').get()).data().coins,103);
  assert.equal((await op('daily','dailyLogin',{},today+DAY)).success,true);
  assert.equal((await u('daily').get()).data().coins,106);
  const old = await op('legacy','dailyLogin');
  assert.equal(old.success,false);
  assert.equal(old.alreadyClaimedToday,true);
  assert.equal((await u('legacy').get()).data().coins,100);
});
test('unknown amount, recipient and purchase requests are rejected', async () => {
  await assert.rejects(op('daily','dailyLogin',{amount:200000}), /UNSUPPORTED/);
  await assert.rejects(op('daily','dailyLogin',{userId:'buyer'}), /UNSUPPORTED/);
  await assert.rejects(op('daily','purchase',{amount:9}), /UNSUPPORTED/);
});
test('spin amount selected by server and cannot repeat', async () => {
  const x = await op('daily','spin',{},today+DAY);
  assert.equal(x.coinsWon,50);
  assert.equal(x.success,true);
  const y = await op('daily','spin',{},today+DAY);
  assert.equal(y.alreadySpunToday,true);
  assert.equal((await u('daily').get()).data().coins,156);
});
test('weekly elapsed time is server-clock bounded; completion bonus once', async () => {
  const old = presenceStep(null,today,true);
  assert.equal(old.seconds,0);
  assert.equal(presenceStep(old,today+60000,true).seconds,0);
  assert.equal((await op('bonus','weeklyClaim')).insufficientStay,true);
  let state;
  for (let i=0;i<=30;i++) state=await op('bonus','heartbeat',{},today+i*10000);
  assert.equal(state.seconds,300);
  const claims=await Promise.all([op('bonus','weeklyClaim',{},today+301000),op('bonus','weeklyClaim',{},today+301000)]);
  assert.equal(claims.filter(r=>r.success).length,1);
  assert.equal(claims.find(r=>r.success).awardedCoins,1100);
  assert.equal((await u('bonus').get()).data().coins,1600);
  assert.equal((await op('bonus','weeklyClaim',{},today+DAY)).alreadyCompleted,true);
});
test('station verifies real evidence and fixed reward; treasure not granted prematurely', async () => {
  assert.equal((await op('station','station',{stationId:'three_products'})).taskIncomplete,true);
  const x=await op('station','station',{stationId:'name'});
  assert.equal(x.awardedCoins,20);
  assert.equal((await op('station','station',{stationId:'name'})).alreadyClaimed,true);
  assert.equal((await u('station').get()).data().coins,120);
  assert.equal((await op('station','station',{stationId:'treasure'})).taskIncomplete,true);
  await assert.rejects(op('station','station',{stationId:'arbitrary'}),/INVALID_STATION/);
});
test('boost ownership, active listing, fixed cost, duplicate and daily cap enforced', async () => {
  assert.equal((await op('buyer','boost',{kind:'product',postId:'post1'})).notOwner,true);
  assert.equal((await op('owner','boost',{kind:'product',postId:'expired'})).expired,true);
  assert.equal((await op('owner','boost',{kind:'product',postId:'post1'})).success,true);
  assert.equal((await op('owner','boost',{kind:'product',postId:'post1'})).alreadyBoosted,true);
  assert.equal((await p('post1').get()).data().boostUntil.toMillis(), today+DAY);
  assert.equal((await op('owner','boost',{kind:'product',postId:'post2'})).success,true);
  assert.equal((await op('owner','boost',{kind:'product',postId:'post3'})).success,true);
  assert.equal((await op('owner','boost',{kind:'product',postId:'post4'})).dailyLimitReached,true);
  assert.equal((await u('owner').get()).data().coins,410);
});
test('legacy expired listing renews at fixed price once per same duration/day', async () => {
  assert.equal((await op('buyer','renew',{postId:'expired',days:7})).notOwner,true);
  await assert.rejects(op('owner','renew',{postId:'expired',days:7,cost:0}), /UNSUPPORTED/);
  await assert.rejects(op('owner','renew',{postId:'expired',days:99}), /INVALID_RENEWAL/);
  const x=await op('owner','renew',{postId:'expired',days:7});
  assert.equal(x.success,true);
  assert.equal(x.expiresAt,today+7*DAY);
  const y=await op('owner','renew',{postId:'expired',days:7});
  assert.equal(y.alreadyRenewed,true);
  assert.equal((await u('owner').get()).data().coins,380);
});
test('listing reward event validates ownership/existence and idempotency', async () => {
  assert.equal((await awardNewListing(db,'product','reward1','buyer',today)).success,false);
  const result=await Promise.all([awardNewListing(db,'product','reward1','poster',today),awardNewListing(db,'product','reward1','poster',today)]);
  assert.equal(result.filter(r=>r.success).length,1);
  assert.equal((await awardNewListing(db,'service','service_reward','poster',today)).success,true);
  assert.equal((await u('poster').get()).data().coins,120);
});
test('referral rewards both parties atomically and cannot repeat', async () => {
  assert.equal((await op('referred','referral',{code:'ZZZZZZ'})).invalidCode,true);
  const x=await op('referred','referral',{code:'ABC123'});
  assert.equal(x.referralApplied,true);
  assert.equal((await op('referred','referral',{code:'ABC123'})).referralApplied,false);
  assert.equal((await u('referred').get()).data().coins,120);
  assert.equal((await u('referrer').get()).data().coins,150);
});

test('anonymous, guest, local-only and disabled accounts earn no listing trigger credits', async () => {
  assert.equal(isRealListingAccount({providerData:[]}),false);
  assert.equal(isRealListingAccount({providerData:[{providerId:'anonymous'}]}),false);
  assert.equal(isRealListingAccount({disabled:true,providerData:[{providerId:'password'}]}),false);
  assert.equal(isRealListingAccount({providerData:[{providerId:'password'}]}),true);
  assert.equal((await awardNewListing(db,'product','guest_reward','guestprofile',today)).success,false);
  assert.equal((await awardNewListing(db,'product','local_reward','localprofile',today)).success,false);
  assert.equal((await u('guestprofile').get()).data().coins,0);
  assert.equal((await u('localprofile').get()).data().coins,0);
});
