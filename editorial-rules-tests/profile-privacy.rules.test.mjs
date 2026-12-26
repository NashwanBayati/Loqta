import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,setDoc,getDocs,collection,query,where,limit,updateDoc,deleteDoc} from 'firebase/firestore';
import assert from 'node:assert/strict';
let env;
const projectId='demo-loqta-editorial';
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'users/seller'),{isAdmin:false,name:'Example',email:'private@example.invalid',
        phoneNumber:'+9647000000000',homeAddress1Lat:33.3,homeAddress1Lng:44.4}),
      setDoc(doc(d,'users/viewer'),{isAdmin:false}),
      setDoc(doc(d,'public_profiles/seller'),{name:'Example',profileImageUrl:null,
        followerCount:4,sellerRatingAvg:4.5,sellerRatingCount:2}),
      setDoc(doc(d,'users/seller/followers/viewer'),{userId:'viewer'}),
      setDoc(doc(d,'users/seller/seller_ratings/viewer'),{userId:'viewer',rating:5}),
      setDoc(doc(d,'users/viewer/following/seller'),{userId:'seller'}),
    ]);
  });
});
after(async()=>env?.cleanup());
test('only account owner or admin can read complete private profile; public projection is separate',async()=>{
 const buyer=db('viewer'), seller=db('seller'), admin=db('admin');
 const anon=env.unauthenticatedContext().firestore();
 await assertFails(getDoc(doc(buyer,'users/seller')));
 await assertFails(getDoc(doc(anon,'users/seller')));
 await assertSucceeds(getDoc(doc(seller,'users/seller')));
 await assertSucceeds(getDoc(doc(admin,'users/seller')));
 await assertFails(getDocs(query(collection(buyer,'users'),where('phoneNumber','==','+9647000000000'),limit(1))));
 await assertFails(getDocs(query(collection(anon,'users'),where('phoneNumber','==','+9647000000000'),limit(1))));
 const profile=await assertSucceeds(getDoc(doc(anon,'public_profiles/seller')));
 assert.deepEqual(Object.keys(profile.data()).sort(),['followerCount','name','profileImageUrl','sellerRatingAvg','sellerRatingCount']);
 await assertFails(getDocs(collection(buyer,'public_profiles')));
 await assertFails(setDoc(doc(seller,'public_profiles/seller'),{name:'Changed',email:'private@example.invalid'}));
 await assertFails(updateDoc(doc(admin,'public_profiles/seller'),{name:'Changed'}));
});
test('public social counters cannot be forged, but owner can read own social membership and rating',async()=>{
 const viewer=db('viewer'), seller=db('seller'), outsider=db('outsider');
 await assertSucceeds(getDoc(doc(viewer,'users/seller/followers/viewer')));
 await assertSucceeds(getDoc(doc(viewer,'users/seller/seller_ratings/viewer')));
 await assertSucceeds(getDoc(doc(viewer,'users/viewer/following/seller')));
 await assertFails(getDoc(doc(outsider,'users/seller/seller_ratings/viewer')));
 await assertFails(setDoc(doc(viewer,'users/seller/followers/viewer'),{userId:'viewer'}));
 await assertFails(deleteDoc(doc(viewer,'users/seller/followers/viewer')));
 await assertFails(updateDoc(doc(seller,'users/seller'),{followerCount:999}));
 await assertFails(updateDoc(doc(viewer,'users/viewer'),{sellerRatingAvg:5}));
 await assertSucceeds(updateDoc(doc(seller,'users/seller'),{name:'Updated'}));
});
