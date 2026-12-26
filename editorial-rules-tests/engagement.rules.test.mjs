import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,setDoc,updateDoc,deleteDoc,Timestamp} from 'firebase/firestore';
let env;
const projectId='demo-loqta-editorial';
const db=(id,provider='password')=>env.authenticatedContext(id,{firebase:{sign_in_provider:provider}}).firestore();
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async c=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/seller'),{isAdmin:false}),
      setDoc(doc(d,'users/buyer'),{isAdmin:false}),
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'products/audit_p'),{sellerId:'seller',name:'Synthetic listing',isInStock:true,viewCount:8,likedBy:['legacy'],savedBy:[],likeCount:7,expiresAt:Timestamp.fromMillis(Date.now()-86400000)}),
      setDoc(doc(d,'services/audit_s'),{ownerId:'seller',title:'Synthetic service',viewCount:5,likedBy:[],savedBy:[],likeCount:0}),
      setDoc(doc(d,'public_products/audit_p'),{ownerId:'seller',title:'Synthetic public copy'}),
      setDoc(doc(d,'users/seller/notifications/trusted'),{type:'post_like',actorId:'buyer',isRead:false}),
      setDoc(doc(d,'users/buyer/engagement_views/product_audit_p'),{day:100}),
    ]);
  });
});
after(async()=>env?.cleanup());

test('seller may update ordinary listing fields, not server-owned engagement fields or owner ID',async()=>{
 const owner=db('seller');
 await assertSucceeds(updateDoc(doc(owner,'products/audit_p'),{name:'Updated'}));
 await assertSucceeds(updateDoc(doc(owner,'services/audit_s'),{title:'Updated'}));
 for (const [col,id,ownerField] of [['products','audit_p','sellerId'],['services','audit_s','ownerId']]){
  for (const payload of [{likedBy:['seller'],likeCount:100},{savedBy:['other']},{viewCount:500},
      {engagementScore:100},{discoverScore:100},{[ownerField]:'buyer'}]){
   await assertFails(updateDoc(doc(owner,col,id),payload));
  }
  await assertFails(updateDoc(doc(db('buyer'),col,id),{name:'Forged edit'}));
 }
});
test('new listing owner identity and initial engagement validated, anonymous publication denied',async()=>{
 const owner=db('seller');
 await assertSucceeds(setDoc(doc(owner,'products/valid'),{sellerId:'seller',name:'Product',likedBy:[],savedBy:[],viewCount:0,likeCount:0,expiresAt:Timestamp.fromMillis(Date.now()+86400000)}));
 await assertSucceeds(setDoc(doc(owner,'services/valid'),{ownerId:'seller',title:'Service',likedBy:[],savedBy:[],viewCount:0,likeCount:0}));
 await assertFails(setDoc(doc(owner,'products/spoof_owner'),{sellerId:'buyer',name:'Bad'}));
 await assertFails(setDoc(doc(owner,'products/spoof_engagement'),{sellerId:'seller',name:'Bad',likeCount:12,likedBy:['buyer']}));
 await assertFails(setDoc(doc(owner,'products/spoof_rank'),{sellerId:'seller',name:'Bad',discoverScore:100,expiresAt:Timestamp.fromMillis(Date.now()+86400000)}));
 await assertFails(setDoc(doc(owner,'services/spoof_rank'),{ownerId:'seller',title:'Bad',discoverScore:100}));
 await assertFails(setDoc(doc(owner,'services/spoof_engagement'),{ownerId:'seller',title:'Bad',viewCount:45}));
 await assertFails(setDoc(doc(db('guest','anonymous'),'products/guest'),{sellerId:'guest',name:'Bad'}));
});
test('public compatibility copy cannot be spoofed, expired product cannot be deleted by another user',async()=>{
 const owner=db('seller'), buyer=db('buyer');
 await assertSucceeds(updateDoc(doc(owner,'public_products/audit_p'),{title:'Updated'}));
 await assertFails(updateDoc(doc(buyer,'public_products/audit_p'),{title:'Forged'}));
 await assertFails(deleteDoc(doc(buyer,'public_products/audit_p')));
 await assertFails(setDoc(doc(buyer,'public_products/valid'),{ownerId:'buyer'}));
 await assertFails(setDoc(doc(buyer,'public_products/absent'),{ownerId:'buyer'}));
 await assertFails(deleteDoc(doc(buyer,'products/audit_p')));
 await assertSucceeds(deleteDoc(doc(owner,'public_products/audit_p')));
});
test('trusted notifications are server-only, recipient can mark read; view dedupe docs not client readable/writable',async()=>{
 const owner=db('seller'), buyer=db('buyer');
 await assertSucceeds(getDoc(doc(owner,'users/seller/notifications/trusted')));
 await assertSucceeds(updateDoc(doc(owner,'users/seller/notifications/trusted'),{isRead:true}));
 await assertFails(updateDoc(doc(owner,'users/seller/notifications/trusted'),{actorId:'forged'}));
 await assertFails(setDoc(doc(owner,'users/seller/notifications/fake'),{type:'post_like'}));
 await assertFails(setDoc(doc(buyer,'users/seller/notifications/fake'),{type:'post_like'}));
 await assertFails(getDoc(doc(buyer,'users/buyer/engagement_views/product_audit_p')));
 await assertFails(setDoc(doc(buyer,'users/buyer/engagement_views/product_audit_p'),{day:123}));
});
