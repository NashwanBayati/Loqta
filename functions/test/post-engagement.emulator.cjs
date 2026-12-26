'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const admin = require('firebase-admin');
const {mutatePostEngagementImpl: post, mutateSellerEngagementImpl: seller} = require('../post-engagement');

if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Tests require a local Firestore emulator');
const projectId = 'demo-loqta-engagement';
admin.initializeApp({projectId});
const db = admin.firestore();
const now = Date.UTC(2026, 11, 26, 12);
const auth = (uid, provider = 'password') => ({auth:{uid,token:{firebase:{sign_in_provider:provider}}}});
const req = (kind,id,action,value) => ({kind,id,action,...(value !== undefined ? {value} : {})});
const read = async path => (await db.doc(path).get()).data();
const run = (kind,id,action,value,actor='buyer',clock=()=>now) =>
  post(req(kind,id,action,value),auth(actor),db,clock);

test.before(async () => {
  await Promise.all([
    db.doc('users/seller').set({name:'Seller',isAdmin:false,coins:20}),
    db.doc('users/buyer').set({name:'Buyer',isAdmin:false,coins:0}),
    db.doc('users/buyer2').set({name:'Buyer 2',isAdmin:false,coins:0}),
    db.doc('products/p').set({sellerId:'seller',name:'Synthetic product',isInStock:true,
      likedBy:['legacy'],likeCount:7,viewCount:12,createdAt:admin.firestore.Timestamp.fromMillis(now),
      expiresAt:admin.firestore.Timestamp.fromMillis(now + 864000000)}),
    db.doc('services/s').set({ownerId:'seller',title:'Synthetic service',likedBy:[],
      savedBy:[],likeCount:0,viewCount:0,postedAt:admin.firestore.Timestamp.fromMillis(now)}),
    db.doc('products/expired').set({sellerId:'seller',name:'Expired',isInStock:true,
      likedBy:['buyer'],savedBy:['buyer'],likeCount:1,viewCount:4,
      expiresAt:admin.firestore.Timestamp.fromMillis(now-1000)}),
    db.doc('products/out').set({sellerId:'seller',name:'Out of stock',isInStock:false}),
  ]);
});
test.after(async () => admin.app().delete());

test('explicit like/save for another seller, retry idempotency, legacy offset retained, one trusted notification', async () => {
  const first = await run('product','p','like',true);
  assert.deepEqual(first,{changed:true,liked:true,saved:false,likeCount:8,viewCount:12});
  let doc = await read('products/p');
  assert.deepEqual(doc.likedBy,['legacy','buyer']);
  // Freeze legacy savedBy fallback before introducing the new like.
  assert.deepEqual(doc.savedBy,['legacy']);
  assert.equal((await run('product','p','like',true)).changed,false);
  assert.equal((await run('product','p','save',true)).saved,true);
  assert.equal((await run('product','p','save',true)).changed,false);
  assert.equal((await run('product','p','like',false)).likeCount,7);
  assert.equal((await run('product','p','like',true)).likeCount,8);
  assert.equal((await run('product','p','save',false)).saved,false);
  doc = await read('products/p');
  assert.deepEqual(doc.savedBy,['legacy']);
  assert.equal(doc.likeCount,8);
  const notices = await db.collection('users/seller/notifications').get();
  const postLikes = notices.docs.map(d=>d.data()).filter(n=>n.type==='post_like'&&n.postId==='p');
  assert.equal(postLikes.length,1);
  assert.equal(postLikes[0].actorId,'buyer');
  assert.equal(postLikes[0].actorName,'Buyer');
  assert.equal(postLikes[0].postTitle,'Synthetic product');
  assert.equal(postLikes[0].isRead,false);
  assert.equal((await read('users/buyer')).coins,0);
});

test('both service actors may like concurrently; no lost membership or count', async () => {
  await Promise.all([
    run('service','s','like',true,'buyer'),
    run('service','s','like',true,'buyer2'),
  ]);
  let doc = await read('services/s');
  assert.equal(doc.likeCount,2);
  assert.deepEqual([...doc.likedBy].sort(),['buyer','buyer2']);
  await run('service','s','save',true,'buyer');
  await run('service','s','save',true,'buyer2');
  await run('service','s','save',false,'buyer');
  doc = await read('services/s');
  assert.deepEqual(doc.savedBy,['buyer2']);
  assert.equal(doc.likeCount,2);
  assert.ok(Number.isFinite(doc.discoverScore));
});

test('views are server-counted once per viewer per UTC day, owner excluded', async () => {
  assert.equal((await run('product','p','view')).viewCount,13);
  assert.equal((await run('product','p','view')).changed,false);
  assert.equal((await run('product','p','view',undefined,'seller')).changed,false);
  assert.equal((await run('product','p','view',undefined,'buyer2')).viewCount,14);
  assert.equal((await run('product','p','view',undefined,'buyer',()=>now+86400000)).viewCount,15);
  assert.equal((await read('users/buyer/engagement_views/product_p')).day,Math.floor(now/86400000)+1);
  assert.equal((await run('service','s','view')).viewCount,1);
  assert.equal((await run('service','s','view')).changed,false);
});

test('guest, invalid payload, unknown listing, unavailable listing; removing stale membership still works', async () => {
  await assert.rejects(post(req('product','p','like',true),{},db),{code:'unauthenticated'});
  await assert.rejects(post(req('product','p','view'),auth('buyer','anonymous'),db),{code:'unauthenticated'});
  await assert.rejects(post({...req('product','p','like',true),uid:'seller'},auth('buyer'),db),{code:'invalid-argument'});
  await assert.rejects(run('other','p','view'),{code:'invalid-argument'});
  await assert.rejects(run('product','../p','view'),{code:'invalid-argument'});
  await assert.rejects(run('product','p','like','yes'),{code:'invalid-argument'});
  await assert.rejects(run('product','missing','view'),{code:'not-found'});
  await assert.rejects(run('product','expired','view'),{code:'permission-denied'});
  await assert.rejects(run('product','out','save',true),{code:'permission-denied'});
  assert.equal((await run('product','expired','save',false)).saved,false);
  assert.equal((await run('product','expired','like',false)).liked,false);
  assert.equal((await read('products/expired')).likeCount,0);
});

test('seller follow/rate transaction preserves existing aggregates, guards repeat and actor identity', async () => {
  const touch = (action,value,uid='buyer')=>seller({sellerId:'seller',action,value},auth(uid),db);
  assert.equal((await touch('follow',true)).followerCount,1);
  assert.equal((await touch('follow',true)).changed,false);
  assert.equal((await touch('follow',false)).followerCount,0);
  assert.equal((await touch('follow',true)).followerCount,1);
  assert.ok(await read('users/seller/followers/buyer'));
  assert.ok(await read('users/buyer/following/seller'));
  assert.equal((await touch('rate',4)).ratingCount,1);
  assert.equal((await touch('rate',4)).changed,false);
  assert.equal((await touch('rate',2)).ratingAvg,2);
  assert.equal((await touch('rate',4,'buyer2')).ratingAvg,3);
  assert.equal((await read('users/seller')).sellerRatingCount,2);
  await assert.rejects(touch('rate',6),{code:'invalid-argument'});
  await assert.rejects(touch('follow',true,'seller'),{code:'invalid-argument'});
  await assert.rejects(seller({sellerId:'seller',action:'rate',value:5},auth('buyer','anonymous'),db),{code:'unauthenticated'});
  const notices = (await db.collection('users/seller/notifications').get()).docs.map(d=>d.data());
  assert.equal(notices.filter(n=>n.type==='seller_follow'&&n.actorId==='buyer').length,1);
  assert.equal(notices.filter(n=>n.type==='seller_rating'&&n.actorId==='buyer').length,1);
});
