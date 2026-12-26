import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,getDoc,setDoc,updateDoc,deleteDoc,getDocs,collection,query,where,limit} from 'firebase/firestore';
import {ref,uploadBytes,getBytes,deleteObject} from 'firebase/storage';
let env;
const projectId='demo-loqta-security';
const ctx=(id,provider='password')=>env.authenticatedContext(id,{firebase:{sign_in_provider:provider}});
const db=id=>ctx(id).firestore();
before(async()=>{env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')},storage:{rules:readFileSync(new URL('../storage.rules',import.meta.url),'utf8')}});
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore(); await Promise.all([
   setDoc(doc(d,'users/a'),{userId:'a',name:'A',coins:12,isAdmin:false,homeAddress1Lat:33.3,email:'private@example.invalid'}),
   setDoc(doc(d,'users/b'),{userId:'b',name:'B',coins:4,isAdmin:false}),
   setDoc(doc(d,'users/admin'),{userId:'admin',isAdmin:true}),
   setDoc(doc(d,'public_profiles/a'),{name:'A'}),
   setDoc(doc(d,'products/p'),{id:'p',sellerId:'a',name:'Synthetic',locationLat:null,locationLng:null,interactionVersion:2,saveCount:0,likeCount:0,viewCount:0}),
   setDoc(doc(d,'chats/c'),{participant_id_1:'a',participant_id_2:'b',participant_ids:['a','b'],last_message:'synthetic',unread_count:{a:0,b:0}}),
   setDoc(doc(d,'chats/other'),{participant_id_1:'x',participant_id_2:'y',participant_ids:['x','y'],last_message:'synthetic2'}),
   setDoc(doc(d,'users/a/notifications/n'),{isRead:false,actorId:'b'}),
  ]);
 });
});
after(async()=>env?.cleanup());
test('private profiles owner/admin only and safe public projection',async()=>{
 await assertSucceeds(getDoc(doc(db('a'),'users/a')));await assertFails(getDoc(doc(db('b'),'users/a')));await assertFails(getDocs(collection(db('b'),'users')));await assertSucceeds(getDoc(doc(db('admin'),'users/a')));await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(),'public_profiles/a')));await assertFails(setDoc(doc(db('a'),'public_profiles/a'),{email:'private'}));
});
test('wallet and role immutable for own user, normal profile editable',async()=>{
 await assertSucceeds(updateDoc(doc(db('a'),'users/a'),{name:'New A'}));await assertFails(updateDoc(doc(db('a'),'users/a'),{coins:999}));await assertFails(updateDoc(doc(db('a'),'users/a'),{isAdmin:true}));await assertFails(setDoc(doc(db('a'),'coin_transactions/fake'),{userId:'a',amount:99}));await assertFails(setDoc(doc(db('new'),'users/new'),{userId:'new',coins:999}));await assertSucceeds(setDoc(doc(db('new'),'users/new'),{userId:'new',name:'New'}));
});
test('listing owner cannot forge ownership, GPS, engagement; anonymous cannot publish',async()=>{
 await assertSucceeds(updateDoc(doc(db('a'),'products/p'),{name:'Changed'}));await assertFails(updateDoc(doc(db('b'),'products/p'),{name:'Intrusion'}));await assertFails(updateDoc(doc(db('a'),'products/p'),{sellerId:'b'}));await assertFails(updateDoc(doc(db('a'),'products/p'),{locationLat:33.4}));await assertFails(updateDoc(doc(db('a'),'products/p'),{attributes:{locationLat:33.4}}));await assertFails(updateDoc(doc(db('a'),'products/p'),{likedBy:['b']}));await assertFails(setDoc(doc(ctx('g','anonymous').firestore(),'products/q'),{id:'q',sellerId:'g'}));await assertFails(setDoc(doc(db('b'),'public_products/q'),{ownerId:'a'}));
});
test('new service ads expose no private phone or age',async()=>{
 const service={id:'s',ownerId:'a',title:'Synthetic service',contact:'',age:0,locationLat:null,locationLng:null,interactionVersion:2};
 await assertSucceeds(setDoc(doc(db('a'),'services/s'),service));
 await assertFails(updateDoc(doc(db('a'),'services/s'),{contact:'not-public'}));
 await assertFails(updateDoc(doc(db('a'),'services/s'),{age:25}));
 await assertFails(setDoc(doc(db('b'),'services/s2'),{...service,id:'s2',ownerId:'b',contact:'not-public'}));
});
test('chat list scoped to membership and participants immutable',async()=>{
 await assertSucceeds(getDoc(doc(db('a'),'chats/c')));await assertFails(getDoc(doc(db('x'),'chats/c')));await assertFails(getDocs(collection(db('a'),'chats')));await assertSucceeds(getDocs(query(collection(db('a'),'chats'),where('participant_ids','array-contains','a'))));await assertFails(updateDoc(doc(db('a'),'chats/c'),{participant_ids:['a','x'],participant_id_2:'x'}));await assertFails(deleteDoc(doc(db('a'),'chats/c')));await assertSucceeds(updateDoc(doc(db('a'),'chats/c'),{hidden_by:['a']}));await assertFails(updateDoc(doc(db('a'),'chats/c'),{hidden_by:['b']}));
});
test('messages and notifications reject spoofed sender/receiver and edits',async()=>{
 const msg={chat_id:'c',sender_id:'a',receiverId:'b',text:'hello'}; await assertSucceeds(setDoc(doc(db('a'),'chats/c/messages/m'),msg));await assertFails(setDoc(doc(db('a'),'chats/c/messages/bad'),{...msg,receiverId:'x'}));await assertFails(setDoc(doc(db('b'),'chats/c/messages/bad2'),msg));await assertFails(getDoc(doc(db('x'),'chats/c/messages/m')));await assertFails(deleteDoc(doc(db('a'),'chats/c/messages/m')));await assertSucceeds(updateDoc(doc(db('a'),'users/a/notifications/n'),{isRead:true}));await assertFails(updateDoc(doc(db('a'),'users/a/notifications/n'),{actorId:'x'}));await assertFails(setDoc(doc(db('b'),'users/a/notifications/fake'),{isRead:false}));
});
test('private chat attachments and owner-scoped listing Storage',async()=>{
 const a=ctx('a').storage(),b=ctx('b').storage(),x=ctx('x').storage();const bytes=new Uint8Array([1,2,3]);const metadata={contentType:'image/jpeg'};
 await assertSucceeds(uploadBytes(ref(a,'products/a/p/p.jpg'),bytes,metadata));await assertFails(uploadBytes(ref(b,'products/a/p/p.jpg'),bytes,metadata));await assertFails(deleteObject(ref(b,'products/a/p/p.jpg')));await assertFails(uploadBytes(ref(a,'products/a/p/bad.html'),bytes,{contentType:'text/html'}));await assertSucceeds(uploadBytes(ref(a,'chat_images/c/a/m.jpg'),bytes,metadata));await assertSucceeds(getBytes(ref(b,'chat_images/c/a/m.jpg')));await assertFails(getBytes(ref(x,'chat_images/c/a/m.jpg')));await assertFails(uploadBytes(ref(x,'chat_images/c/x/x.jpg'),bytes,metadata));await assertFails(uploadBytes(ref(a,'chat_images/legacy.jpg'),bytes,metadata));
});

test('v2 public listings and private state enforce bounded scoped reads',async()=>{
 await env.withSecurityRulesDisabled(async c=>{const d=c.firestore();await setDoc(doc(d,'products/legacy'),{sellerId:'a',likedBy:['b']});await setDoc(doc(d,'users/b/listing_interactions/products_p'),{saved:true,liked:false,collection:'products',listingId:'p'});});
 const guest=env.unauthenticatedContext().firestore();
 await assertSucceeds(getDoc(doc(guest,'products/p')));
 await assertFails(getDoc(doc(guest,'products/legacy')));
 await assertFails(getDocs(collection(guest,'products')));
 await assertSucceeds(getDocs(query(collection(guest,'products'),where('interactionVersion','==',2),limit(30))));
 await assertFails(getDocs(query(collection(guest,'products'),where('interactionVersion','==',2),limit(51))));
 await assertSucceeds(getDoc(doc(db('b'),'users/b/listing_interactions/products_p')));
 await assertFails(getDoc(doc(db('a'),'users/b/listing_interactions/products_p')));
 await assertFails(updateDoc(doc(db('b'),'users/b/listing_interactions/products_p'),{saved:false}));
 await assertFails(updateDoc(doc(db('admin'),'products/p'),{likeCount:900}));
 await assertFails(updateDoc(doc(db('admin'),'users/a'),{coins:999}));
});
test('mutual communication blocks prevent messages and attachment upload in both directions',async()=>{
 await env.withSecurityRulesDisabled(async c=>{const d=c.firestore();await setDoc(doc(d,'users/b/blocked/a'),{targetUid:'a'});await setDoc(doc(d,'communication_blocks/a/peers/b'),{targetUid:'b'});await setDoc(doc(d,'communication_blocks/b/peers/a'),{targetUid:'a'});await setDoc(doc(d,'moderation_reports/r'),{reporterUid:'a',status:'open'});});
 for(const [a,b] of [['a','b'],['b','a']]){await assertFails(setDoc(doc(db(a),'chats/c/messages/blocked_'+a),{chat_id:'c',sender_id:a,receiverId:b,text:'blocked'}));await assertFails(uploadBytes(ref(ctx(a).storage(),'chat_images/c/'+a+'/blocked.jpg'),new Uint8Array([0]),{contentType:'image/jpeg'}));}
 await assertFails(getDoc(doc(db('a'),'moderation_reports/r')));await assertSucceeds(getDoc(doc(db('admin'),'moderation_reports/r')));await assertFails(updateDoc(doc(db('admin'),'moderation_reports/r'),{status:'resolved'}));
});
