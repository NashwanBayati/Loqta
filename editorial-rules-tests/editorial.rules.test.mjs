import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,setDoc,updateDoc,deleteDoc,getDocs,collection,query,where,Timestamp} from 'firebase/firestore';
let env;
const projectId='demo-loqta-editorial';
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
const ref=(db,id)=>doc(db,'editorial_picks',id);
const t=(hours)=>Timestamp.fromMillis(Date.now()+hours*3600000);
const valid=(type='product',id='p')=>({listingType:type,listingId:id,startsAt:t(0),expiresAt:t(24)});
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.withSecurityRulesDisabled(async (c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'users/owner'),{isAdmin:false}),
      setDoc(doc(d,'products/p'),{id:'p',sellerId:'owner',name:'Synthetic',isInStock:true,expiresAt:t(96)}),
      setDoc(doc(d,'services/s'),{id:'s',ownerId:'owner',title:'Synthetic service'}),
      setDoc(doc(d,'products/out'),{sellerId:'owner',name:'Unavailable',isInStock:false}),
      setDoc(doc(d,'products/expired'),{sellerId:'owner',name:'Expired',expiresAt:t(-1),isInStock:true}),
    ]);
  });
});
after(async()=>env?.cleanup());
test('authenticated admin can select product/service, public reads metadata only',async()=>{
  const admin=db('admin'), guest=env.unauthenticatedContext().firestore();
  const p=valid(), s={...valid('service','s'),startsAt:t(2),expiresAt:t(6)};
  await assertSucceeds(setDoc(ref(admin,'product_p'),p));
  await assertSucceeds(setDoc(ref(admin,'service_s'),s));
  const result=await assertSucceeds(getDoc(ref(guest,'product_p')));
  assert.deepEqual(Object.keys(result.data()).sort(),['expiresAt','listingId','listingType','startsAt']);
  await assertSucceeds(getDocs(query(collection(guest,'editorial_picks'),where('expiresAt','>',t(-1)))));
});
test('normal owner, guest, or forged profile cannot editorial-pick',async()=>{
  const owner=db('owner'), guest=env.unauthenticatedContext().firestore();
  const anon=env.authenticatedContext('anon',{firebase:{sign_in_provider:'anonymous'}}).firestore();
  const anonAdmin=env.authenticatedContext('admin',{firebase:{sign_in_provider:'anonymous'}}).firestore();
  for(const client of [owner,guest,anon,anonAdmin]){
    await assertFails(setDoc(ref(client,'product_p'),valid()));
    await assertFails(updateDoc(ref(client,'service_s'),{expiresAt:t(30)}));
    await assertFails(deleteDoc(ref(client,'product_p')));
  }
  await assertFails(updateDoc(doc(owner,'users/owner'),{isAdmin:true}));
  // Paid promotion is now server-authoritative too, and never grants editorial metadata.
  await assertFails(updateDoc(doc(owner,'products/p'),{boostUntil:t(12),isBoosted:true}));
  await assertFails(setDoc(ref(owner,'product_p'),valid()));
});
test('admin writes strictly validate four fields, type, path and time range',async()=>{
  const admin=db('admin');
  for(const [docId,data] of [
    ['product_p',{...valid(),customerPhone:'PRIVATE'}],
    ['product_p',{listingType:'product',listingId:'p',expiresAt:t(2)}],
    ['other_p',valid()],
    ['product_p',{...valid(),listingType:'other'}],
    ['product_p',{...valid(),startsAt:'now'}],
    ['product_p',{...valid(),expiresAt:t(-4)}],
    ['product_p',{...valid(),expiresAt:t(720+5)}],
    ['product_p',{...valid(),startsAt:t(721),expiresAt:t(725)}],
    ['product_p',{...valid(),startsAt:t(-9)}],
    ['product_p',{...valid(),listingId:'../p'}],
  ]) await assertFails(setDoc(ref(admin,docId),data));
});
test('nonexistent, out-of-stock, and expired listings cannot be picked',async()=>{
  const admin=db('admin');
  for(const id of ['absent','out','expired']) await assertFails(setDoc(ref(admin,'product_'+id),valid('product',id)));
  await assertFails(setDoc(ref(admin,'service_absent'),valid('service','absent')));
});
test('admin may extend and remove; deleted source prevents extension but cleanup works',async()=>{
  const admin=db('admin'), owner=db('owner');
  await assertSucceeds(updateDoc(ref(admin,'product_p'),{expiresAt:t(48)}));
  await assertSucceeds(deleteDoc(doc(owner,'products/p')));
  await assertFails(updateDoc(ref(admin,'product_p'),{expiresAt:t(72)}));
  await assertSucceeds(deleteDoc(ref(admin,'product_p')));
  await assertSucceeds(deleteDoc(ref(admin,'service_s')));
  assert.equal((await getDoc(ref(admin,'product_p'))).exists(),false);
});
test('private contacts and locations are owner-only; invalid values rejected',async()=>{
  const owner=db('owner'), other=db('admin'), guest=env.unauthenticatedContext().firestore();
  const anon=env.authenticatedContext('owner',{firebase:{sign_in_provider:'anonymous'}}).firestore();
  const contact=(d)=>doc(d,'users/owner/private_settings/whatsapp');
  const locations=(d)=>doc(d,'users/owner/private_settings/locations');
  const {serverTimestamp}=await import('firebase/firestore');
  const contactData={phoneE164:'+9647000000000',region:'IQ',updatedAt:serverTimestamp()};
  await assertSucceeds(setDoc(contact(owner),contactData));
  await assertSucceeds(getDoc(contact(owner)));
  for(const d of [other,guest,anon]){
    await assertFails(getDoc(contact(d)));
    await assertFails(setDoc(contact(d),contactData));
    await assertFails(deleteDoc(contact(d)));
  }
  await assertFails(setDoc(contact(owner),{...contactData,phoneE164:'07000000000'}));
  await assertFails(setDoc(contact(owner),{...contactData,loginPhone:'PRIVATE'}));
  const point={governorate:'Baghdad',latitude:33.3152,longitude:44.3661};
  const loc={home:point,work:null,updatedAt:serverTimestamp()};
  await assertSucceeds(setDoc(locations(owner),loc));
  for(const d of [other,guest,anon]){
    await assertFails(getDoc(locations(d)));
    await assertFails(setDoc(locations(d),loc));
    await assertFails(deleteDoc(locations(d)));
  }
  await assertFails(setDoc(locations(owner),{...loc,home:{...point,latitude:999}}));
  await assertFails(setDoc(locations(owner),{...loc,home:{...point,street:'PRIVATE'}}));
  await assertSucceeds(updateDoc(locations(owner),{home:null,updatedAt:serverTimestamp()}));
  await assertSucceeds(deleteDoc(contact(owner)));
  await assertSucceeds(deleteDoc(locations(owner)));
});
