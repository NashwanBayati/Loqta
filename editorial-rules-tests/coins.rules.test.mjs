import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,setDoc,updateDoc,Timestamp} from 'firebase/firestore';
let env;
const projectId='demo-loqta-editorial';
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/owner'),{isAdmin:false,coins:20,name:'Fixture',referralCode:'ABC123'}),
      setDoc(doc(d,'users/admin'),{isAdmin:true,coins:20}),
      setDoc(doc(d,'products/p'),{sellerId:'owner',name:'Fixture',isBoosted:false,boostUntil:null,expiresAt:Timestamp.fromMillis(Date.now()+86400000)}),
      setDoc(doc(d,'services/s'),{ownerId:'owner',title:'Fixture',isBoosted:false,boostUntil:null}),
      setDoc(doc(d,'coin_transactions/t'),{userId:'owner',amount:20,type:'reward'}),
    ]);
  });
});
after(async()=>env?.cleanup());
test('wallet create may initialize zero but not a reward or nonzero balance',async()=>{
  await assertSucceeds(setDoc(doc(db('fresh'),'users/fresh'),{isAdmin:false,coins:0,referralCode:null,referredBy:null}));
  for(const payload of [{coins:100},{referralCode:'FAKE'},{weeklyStayPlan:{}},{dailySpinDayKey:'2026-12-26'},{treasureMap:{claimedStations:['treasure']}}]){
    await assertFails(setDoc(doc(db('other'),'users/other'),{isAdmin:false,...payload}));
  }
});
test('owner/admin cannot mutate any server-controlled wallet state, but normal profile edit works',async()=>{
  const owner=db('owner'),admin=db('admin');
  for(const d of [owner,admin]){
    for(const payload of [{coins:50},{referralCode:'FAKE'},{referredBy:'someone'},{weeklyStayPlan:{}},{weeklyPresence:{}},{dailyBoostCount:0},{treasureMap:{claimedStations:[]}},{dailyLoginDayKey:'none'}]){
      await assertFails(updateDoc(doc(d,'users/owner'),payload));
    }
  }
  await assertFails(setDoc(doc(owner,'users/owner'),{name:'Legacy client',coins:21},{merge:true}));
  await assertFails(setDoc(doc(owner,'users/owner'),{name:'Legacy client',coins:0,referralCode:null},{merge:true}));
  await assertSucceeds(setDoc(doc(owner,'users/owner'),{name:'Legacy equal balance',coins:20},{merge:true}));
  await assertSucceeds(updateDoc(doc(owner,'users/owner'),{name:'Updated'}));
});
test('ledger read owner only, client creates denied',async()=>{
  await assertSucceeds(getDoc(doc(db('owner'),'coin_transactions/t')));
  await assertFails(getDoc(doc(db('admin'),'coin_transactions/t')));
  await assertFails(setDoc(doc(db('owner'),'coin_transactions/fake'),{userId:'owner',amount:10}));
  await assertFails(updateDoc(doc(db('owner'),'coin_transactions/t'),{amount:100}));
});
test('paid promotion and renewal fields may not be changed directly',async()=>{
  const owner=db('owner');
  const admin=db('admin');
  for(const d of [owner,admin]){
    for(const [collection,id] of [['products','p'],['services','s']]){
      await assertFails(updateDoc(doc(d,collection,id),{isBoosted:true,boostUntil:Timestamp.fromMillis(Date.now()+86400000)}));
    }
    await assertFails(updateDoc(doc(d,'products/p'),{expiresAt:Timestamp.fromMillis(Date.now()+864000000)}));
  }
  await assertSucceeds(updateDoc(doc(owner,'products/p'),{name:'Updated'}));
  await assertSucceeds(updateDoc(doc(owner,'services/s'),{title:'Updated'}));
  await assertFails(setDoc(doc(owner,'products/too_long'),{sellerId:'owner',name:'New',expiresAt:Timestamp.fromMillis(Date.now()+999*86400000)}));
  await assertFails(setDoc(doc(owner,'products/boosted'),{sellerId:'owner',name:'New',isBoosted:true,expiresAt:Timestamp.fromMillis(Date.now()+86400000)}));
  await assertSucceeds(setDoc(doc(owner,'products/normal'),{sellerId:'owner',name:'New',isBoosted:false,boostUntil:null,expiresAt:Timestamp.fromMillis(Date.now()+180*86400000)}));
});
