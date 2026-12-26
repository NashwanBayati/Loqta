import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,getDocs,setDoc,updateDoc,deleteDoc,collection,query,where,serverTimestamp} from 'firebase/firestore';
let env;
const projectId=process.env.GCLOUD_PROJECT || 'demo-loqta-moderation';
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
const guests=()=>env.authenticatedContext('buyer',{firebase:{sign_in_provider:'anonymous'}}).firestore();
const block=(d,owner,target)=>doc(d,'users',owner,'blocked_users',target);
const archive=(d,owner,chatId)=>doc(d,'users',owner,'archived_chats',chatId);
const chat=(d,id)=>doc(d,'chats',id);
const msg=(d,id,message)=>doc(d,'chats',id,'messages',message);
const report=(d,id)=>doc(d,'moderation_reports',id);
const pair=(a,b)=>({participant_id_1:a,participant_id_2:b,participant_ids:[a,b],unread_count:{[a]:1,[b]:0}});
const reportData=(kind,id,reporter='buyer')=>({
  reporterUid:reporter,targetType:kind,targetId:id,reason:'scam',details:'Synthetic report',
  status:'pending',createdAt:serverTimestamp()
});
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/buyer'),{isAdmin:false}),
      setDoc(doc(d,'users/seller'),{isAdmin:false}),
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'users/outsider'),{isAdmin:false}),
      setDoc(doc(d,'products/audit_p'),{sellerId:'seller',name:'Synthetic'}),
      setDoc(doc(d,'products/buyer_p'),{sellerId:'buyer',name:'Self'}),
      setDoc(doc(d,'services/audit_s'),{ownerId:'seller',title:'Synthetic'}),
      setDoc(chat(d,'ordinary'),pair('buyer','seller')),
      setDoc(chat(d,'legacy'),{participant_id_1:'buyer',participant_id_2:'seller',unread_count:{buyer:1,seller:0}}),
      setDoc(chat(d,'support_seeded'),{...pair('buyer','admin'),chat_type:'support'}),
      setDoc(msg(d,'ordinary','old'),{sender_id:'seller',text:'Old history',is_image:true,image_paths:['https://legacy.invalid/token']}),
    ]);
  });
});
after(async()=>{if(env){await env.clearFirestore();await env.cleanup();}});
test('reports require signed-in owner, existing other target and exact validated fields',async()=>{
  const buyer=db('buyer');
  await assertSucceeds(setDoc(report(buyer,'buyer_product_audit_p'),reportData('product','audit_p')));
  await assertSucceeds(setDoc(report(buyer,'buyer_service_audit_s'),reportData('service','audit_s')));
  await assertSucceeds(setDoc(report(buyer,'buyer_user_seller'),reportData('user','seller')));
  await assertFails(setDoc(report(buyer,'buyer_product_audit_p'),reportData('product','audit_p')));
  await assertFails(setDoc(report(buyer,'buyer_product_buyer_p'),reportData('product','buyer_p')));
  await assertFails(setDoc(report(buyer,'buyer_user_buyer'),reportData('user','buyer')));
  await assertFails(setDoc(report(buyer,'buyer_user_unknown'),reportData('user','unknown')));
  await assertFails(setDoc(report(buyer,'buyer_product_missing'),reportData('product','missing')));
  await assertFails(setDoc(report(buyer,'fake'),reportData('user','seller')));
  await assertFails(setDoc(report(buyer,'seller_user_buyer'),reportData('user','buyer','seller')));
  await assertFails(setDoc(report(guests(),'buyer_user_admin'),reportData('user','admin')));
  await assertFails(setDoc(report(buyer,'buyer_user_admin'),{...reportData('user','admin'),details:'a'.repeat(1001)}));
  await assertFails(setDoc(report(buyer,'buyer_user_admin'),{...reportData('user','admin'),status:'reviewed'}));
});
test('report queue and outcome restricted to admin, never erases report or changes target',async()=>{
  const buyer=db('buyer'),admin=db('admin'), outsider=db('outsider');
  await assertFails(getDoc(report(buyer,'buyer_product_audit_p')));
  await assertFails(getDocs(collection(outsider,'moderation_reports')));
  assert.equal((await assertSucceeds(getDocs(query(collection(admin,'moderation_reports'),where('status','==','pending'))))).size,3);
  const review={status:'reviewed',outcome:'resolved',reviewedBy:'admin',reviewedAt:serverTimestamp()};
  await assertFails(updateDoc(report(buyer,'buyer_product_audit_p'),review));
  await assertFails(updateDoc(report(admin,'buyer_product_audit_p'),{...review,targetId:'buyer_p'}));
  await assertFails(updateDoc(report(admin,'buyer_product_audit_p'),{...review,reviewedBy:'buyer'}));
  await assertSucceeds(updateDoc(report(admin,'buyer_product_audit_p'),review));
  await assertFails(updateDoc(report(admin,'buyer_product_audit_p'),{status:'pending'}));
  await assertFails(deleteDoc(report(admin,'buyer_product_audit_p')));
});
test('owner-only block relation denies both directions of new chat and send but preserves past history',async()=>{
 const buyer=db('buyer'), seller=db('seller'), outsider=db('outsider');
 const data={createdAt:serverTimestamp()};
 await assertFails(setDoc(block(outsider,'buyer','seller'),data));
 await assertFails(setDoc(block(guests(),'buyer','seller'),data));
 await assertFails(setDoc(block(buyer,'buyer','buyer'),data));
 await assertSucceeds(setDoc(block(buyer,'buyer','seller'),data));
 await assertFails(getDoc(block(seller,'buyer','seller')));
 await assertFails(getDocs(collection(outsider,'users/buyer/blocked_users')));
 assert.equal((await assertSucceeds(getDocs(collection(buyer,'users/buyer/blocked_users')))).size,1);
 await assertFails(setDoc(chat(buyer,'new1'),pair('buyer','seller')));
 await assertFails(setDoc(chat(seller,'new2'),pair('seller','buyer')));
 await assertFails(setDoc(chat(seller,'fake'),{...pair('buyer','seller'),participant_ids:['seller','outsider']}));
 await assertFails(setDoc(msg(buyer,'ordinary','reply1'),{sender_id:'buyer',text:'Blocked'}));
 await assertFails(setDoc(msg(seller,'ordinary','reply2'),{sender_id:'seller',text:'Blocked'}));
 await assertFails(setDoc(msg(seller,'legacy','reply3'),{sender_id:'seller',text:'Blocked legacy'}));
 await assertFails(updateDoc(chat(seller,'ordinary'),{last_message:'Blocked summary'}));
 await assertSucceeds(updateDoc(chat(buyer,'ordinary'),{'unread_count.buyer':0}));
 await assertSucceeds(getDoc(msg(buyer,'ordinary','old')));
 await assertSucceeds(getDoc(msg(seller,'ordinary','old')));
 await assertSucceeds(deleteDoc(block(buyer,'buyer','seller')));
 await assertSucceeds(setDoc(msg(seller,'ordinary','replyAfter'),{sender_id:'seller',text:'Unblocked'}));
 await assertSucceeds(setDoc(chat(seller,'new3'),pair('seller','buyer')));
});
test('support history unblocked despite ordinary block; archive is personal and parent cannot be deleted',async()=>{
 const buyer=db('buyer'),admin=db('admin'),seller=db('seller'), outsider=db('outsider');
 await assertSucceeds(setDoc(block(buyer,'buyer','admin'),{createdAt:serverTimestamp()}));
 await assertSucceeds(setDoc(msg(admin,'support_seeded','reply'),{sender_id:'admin',text:'Support remains'}));
 await assertSucceeds(updateDoc(chat(admin,'support_seeded'),{last_message:'Support update'}));
 await assertFails(deleteDoc(chat(buyer,'ordinary')));
 await assertFails(deleteDoc(chat(seller,'ordinary')));
 await assertFails(deleteDoc(chat(admin,'support_seeded')));
 await assertFails(setDoc(archive(outsider,'outsider','ordinary'),{archivedAt:serverTimestamp()}));
 await assertFails(setDoc(archive(seller,'buyer','ordinary'),{archivedAt:serverTimestamp()}));
 await assertSucceeds(setDoc(archive(buyer,'buyer','ordinary'),{archivedAt:serverTimestamp()}));
 await assertFails(getDoc(archive(seller,'buyer','ordinary')));
 await assertSucceeds(getDoc(chat(buyer,'ordinary')));
 await assertSucceeds(getDoc(chat(seller,'ordinary')));
 await assertSucceeds(deleteDoc(archive(buyer,'buyer','ordinary')));
});
test('new chat images must remain in sender-specific conversation path, no new token URL',async()=>{
 const buyer=db('buyer');
 const data={sender_id:'buyer',is_image:true,image_paths:['chat_images/ordinary/buyer/0123456789abcdef0123456789abcdef']};
 await assertSucceeds(setDoc(msg(buyer,'ordinary','img_valid'),data));
 await assertFails(setDoc(msg(buyer,'ordinary','img_other_sender'),{...data,image_paths:['chat_images/ordinary/seller/0123456789abcdef0123456789abcdef']}));
 await assertFails(setDoc(msg(buyer,'ordinary','img_other_chat'),{...data,image_paths:['chat_images/new3/buyer/0123456789abcdef0123456789abcdef']}));
 await assertFails(setDoc(msg(buyer,'ordinary','img_token'),{...data,image_paths:['https://legacy.invalid/token']}));
 await assertFails(setDoc(msg(buyer,'ordinary','img_hidden'),{...data,is_image:false}));
 await assertFails(setDoc(msg(buyer,'ordinary','img_traversal'),{...data,image_paths:['chat_images/ordinary/buyer/../test.jpg']}));
 await assertSucceeds(getDoc(msg(buyer,'ordinary','old')));
});
test('listing retention and linkage are immutable for both ordinary participants and support',async()=>{
 const buyer=db('buyer'), seller=db('seller'), admin=db('admin');
 const retention={linked_listing_deleted:true,chat_delete_after:serverTimestamp(),chat_delete_scheduled_at:serverTimestamp()};
 await assertFails(setDoc(chat(buyer,'forgedRetention'),{...pair('buyer','seller'),...retention}));
 await assertSucceeds(setDoc(chat(buyer,'linkedListing'),{...pair('buyer','seller'),product_id:'audit_p',product_title:'Synthetic'}));
 await assertFails(updateDoc(chat(buyer,'linkedListing'),retention));
 await assertFails(updateDoc(chat(seller,'linkedListing'),{linked_listing_deleted:true}));
 await assertFails(updateDoc(chat(seller,'linkedListing'),{product_id:'buyer_p'}));
 await assertFails(updateDoc(chat(buyer,'linkedListing'),{product_title:'Different'}));
 await assertFails(updateDoc(chat(buyer,'ordinary'),{product_id:'audit_p'}));
 await assertFails(updateDoc(chat(admin,'support_seeded'),retention));
 await assertSucceeds(updateDoc(chat(buyer,'linkedListing'),{last_message:'History remains'}));
 await assertSucceeds(setDoc(msg(seller,'linkedListing','reply'),{sender_id:'seller',text:'After listing deletion'}));
 await env.withSecurityRulesDisabled(async(c)=>{await deleteDoc(doc(c.firestore(),'products/audit_p'));});
 await assertSucceeds(getDoc(chat(buyer,'linkedListing')));
 await assertSucceeds(getDoc(msg(buyer,'linkedListing','reply')));
});
