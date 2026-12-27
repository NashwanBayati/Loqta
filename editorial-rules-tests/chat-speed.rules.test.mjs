import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {collection,doc,query,orderBy,limit,where,getDocsFromServer,getDocFromServer,writeBatch,setDoc,increment,Timestamp} from 'firebase/firestore';
import assert from 'node:assert/strict';
if(!process.env.FIRESTORE_EMULATOR_HOST?.startsWith('127.0.0.1:'))throw Error('Local Firestore emulator only');
const env=await initializeTestEnvironment({projectId:'demo-loqta-editorial',firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
try {
 await env.clearFirestore();
 const chatId='alice_bob';
 const base=Date.now()-400000;
 await env.withSecurityRulesDisabled(async c=>{
  const db=c.firestore(); const batch=writeBatch(db);
  batch.set(doc(db,'users/alice'),{isAdmin:false});batch.set(doc(db,'users/bob'),{isAdmin:false});
  batch.set(doc(db,'chats/'+chatId),{participant_id_1:'alice',participant_id_2:'bob',participant_ids:['alice','bob'],unread_count:{alice:0,bob:0},last_message:'fixture',last_message_time:Timestamp.fromMillis(base+200000)});
  for(let i=0;i<200;i++)batch.set(doc(db,'chats/'+chatId+'/messages/m'+i),{chat_id:chatId,sender_id:i===5?'alice':'bob',sender_name:'Fixture',sender_avatar:null,text:i===5?'https://wa.me/9647000000001':'Synthetic message '+i,timestamp:Timestamp.fromMillis(base+i*1000),is_location:false,is_image:false,image_paths:[]});
  await batch.commit();
 });
 const alice=env.authenticatedContext('alice',{firebase:{sign_in_provider:'password'}}).firestore();
 const bob=env.authenticatedContext('bob',{firebase:{sign_in_provider:'password'}}).firestore();
 const refs=collection(alice,'chats/'+chatId+'/messages');
 const allQ=query(refs,orderBy('timestamp','desc'));
 const limited=query(refs,orderBy('timestamp','desc'),limit(50));
 let t=performance.now();const all=await assertSucceeds(getDocsFromServer(allQ));const allMs=performance.now()-t;
 t=performance.now();const recent=await assertSucceeds(getDocsFromServer(limited));const limitedMs=performance.now()-t;
 assert.equal(all.size,200);assert.equal(recent.size,50);
 const olderLink=await assertSucceeds(getDocsFromServer(query(refs,where('text','>=','https://wa.me/'),where('text','<','https://wa.me0'))));
 assert.equal(olderLink.size,1);assert.equal(olderLink.docs[0].data().sender_id,'alice');
 console.log('Initial message reads:',all.size,'->',recent.size,'(older history remains queryable). Local sample ms:',Math.round(allMs),Math.round(limitedMs));
 const chat=doc(alice,'chats/'+chatId);
 const sendBatch=async id=>{const batch=writeBatch(alice); const ts=Timestamp.now(); batch.set(doc(alice,'chats/'+chatId+'/messages/'+id),{chat_id:chatId,sender_id:'alice',sender_name:'Alice',sender_avatar:null,text:'Synthetic new',timestamp:ts,is_location:false,is_image:false,image_paths:[],receiverId:'bob'}); batch.update(chat,{last_message:'Synthetic new',last_message_time:ts,is_location_message:false,'unread_count.bob':increment(1)});return batch.commit();};
 t=performance.now();await assertSucceeds(getDocFromServer(chat));await assertSucceeds(sendBatch('oldflow'));const readAndWrite=performance.now()-t;
 t=performance.now();await assertSucceeds(sendBatch('cachedflow'));const writeOnly=performance.now()-t;
 assert.equal((await assertSucceeds(getDocFromServer(doc(bob,'chats/'+chatId+'/messages/cachedflow')))).data().sender_id,'alice');
 assert.equal((await assertSucceeds(getDocFromServer(doc(bob,'chats/'+chatId)))).data().unread_count.bob,2);
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'users/bob/blocked_users/alice'),{blockedUid:'alice'}));
 await assertFails(sendBatch('blocked-cached'));
 console.log('Send without repeated parent read still delivers atomically and increments unread count; blocked recipient rejects cached send. Local sample ms:',Math.round(readAndWrite),Math.round(writeOnly));
 console.log('PASS synthetic only; no production messages or account data accessed.');
}finally{await env.cleanup();}
