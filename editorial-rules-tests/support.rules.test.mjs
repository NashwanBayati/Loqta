import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, writeBatch,
  collection, query, where, serverTimestamp, Timestamp
} from 'firebase/firestore';
let env;
const projectId=process.env.GCLOUD_PROJECT || 'demo-loqta-support';
const rulesFile=process.env.SUPPORT_TEST_RULES || '../firestore.rules';
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
const config=(d)=>doc(d,'support_config/contact');
const chat=(d,id)=>doc(d,'chats',id);
const msg=(d,id,m='initial')=>doc(d,'chats',id,'messages',m);
const requestId=(n)=>'support_'+String(n).padStart(20,'0');
const supportData=(id,requester='owner',receiver='admin')=>({
  chat_type:'support',support_category:'complaint',support_subject:'Synthetic issue',
  support_receiver_uid:receiver,support_requester_uid:requester,
  participant_id_1:requester,participant_name_1:'Synthetic user',participant_avatar_1:null,
  participant_id_2:receiver,participant_name_2:'إدارة لگطة',participant_avatar_2:null,
  participant_ids:[requester,receiver],last_message:'طلب جديد للإدارة',
  last_message_time:serverTimestamp(),created_at:serverTimestamp(),
  is_location_message:false,product_id:'',product_title:'Synthetic issue',product_image_url:null,
  unread_count:{[requester]:0,[receiver]:1},
});
const firstMessage=(id,requester='owner')=>({
  chat_id:id,sender_id:requester,sender_name:'Synthetic user',sender_avatar:null,
  text:'Synthetic details',timestamp:serverTimestamp(),
  is_location:false,is_image:false,image_paths:[],
});
const createRequest=(d,id,chatData=supportData(id),message=firstMessage(id))=>{
  const batch=writeBatch(d);
  batch.set(chat(d,id),chatData);
  batch.set(msg(d,id),message);
  return batch.commit();
};
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL(rulesFile,import.meta.url),'utf8')}});
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'users/admin2'),{isAdmin:true}),
      setDoc(doc(d,'users/owner'),{isAdmin:false}),
      setDoc(doc(d,'users/outsider'),{isAdmin:false}),
      setDoc(chat(d,'legacy'),{participant_id_1:'owner',participant_id_2:'admin',last_message:'legacy'}),
      setDoc(chat(d,'normal'),{participant_id_1:'owner',participant_id_2:'admin',
        participant_ids:['owner','admin'],last_message:'ordinary',unread_count:{owner:0,admin:0}}),
    ]);
  });
});
after(async()=>env?.cleanup());
test('config only a real admin opts own account in; no takeover',async()=>{
  const admin=db('admin'),admin2=db('admin2'),owner=db('owner'),
    anon=env.authenticatedContext('admin',{firebase:{sign_in_provider:'anonymous'}}).firestore(),
    guest=env.unauthenticatedContext().firestore();
  const data={admin_uid:'admin',updated_at:serverTimestamp()};
  await assertFails(setDoc(config(owner),{...data,admin_uid:'owner'}));
  await assertFails(setDoc(config(anon),data));
  await assertFails(setDoc(config(admin),{...data,admin_uid:'admin2'}));
  await assertSucceeds(setDoc(config(admin),data));
  await assertFails(setDoc(config(admin2),{...data,admin_uid:'admin2'}));
  await assertSucceeds(getDoc(config(owner)));
  await assertFails(getDoc(config(guest)));
  await assertFails(getDoc(config(anon)));
  await assertFails(deleteDoc(config(owner)));
  await assertFails(deleteDoc(config(admin2)));
});
test('support requires one atomic initial message and an exact configured recipient',async()=>{
  const owner=db('owner'),admin=db('admin'),outsider=db('outsider');
  let id=requestId(1);
  await assertFails(setDoc(chat(owner,id),supportData(id)));
  await assertFails(setDoc(msg(owner,id),firstMessage(id)));
  await assertFails(createRequest(owner,id,supportData(id,'owner','admin2')));
  await assertFails(createRequest(owner,id,supportData(id,'owner','outsider')));
  await assertFails(createRequest(owner,id,{...supportData(id),support_category:'other'}));
  await assertFails(createRequest(owner,id,{...supportData(id),support_subject:'a'.repeat(121)}));
  await assertFails(createRequest(owner,id,{...supportData(id),participant_ids:['owner','admin','outsider']}));
  await assertFails(createRequest(owner,id,supportData(id),{...firstMessage(id),sender_id:'outsider'}));
  await assertFails(createRequest(owner,id,supportData(id),{...firstMessage(id),receiverId:'admin'}));
  await assertFails(createRequest(owner,id,supportData(id),{...firstMessage(id),text:'x'.repeat(2001)}));
  await assertFails(createRequest(admin,id,supportData(id,'admin','admin'),firstMessage(id,'admin')));
  await assertSucceeds(createRequest(owner,id));
  const result=await assertSucceeds(getDoc(chat(admin,id)));
  assert.equal(result.data().unread_count.admin,1);
  const initial=await assertSucceeds(getDoc(msg(admin,id)));
  assert.equal(initial.data().text,'Synthetic details');
  await assertFails(getDoc(chat(outsider,id)));
  await assertFails(getDoc(msg(outsider,id)));
});
test('inbox queries are private, preserve array and legacy query formats, and no global list',async()=>{
  const owner=db('owner'),admin=db('admin'),outsider=db('outsider');
  for(const client of [owner,admin,outsider]){
    await assertFails(getDocs(collection(client,'chats')));
    const result=await assertSucceeds(getDocs(query(collection(client,'chats'),
      where('participant_ids','array-contains',client===owner?'owner':client===admin?'admin':'outsider'))));
    if(client===outsider) assert.equal(result.size,0);
    else assert.equal(result.size,2);
  }
  const p1=await assertSucceeds(getDocs(query(collection(owner,'chats'),where('participant_id_1','==','owner'))));
  assert.equal(p1.size,3);
  const p2=await assertSucceeds(getDocs(query(collection(admin,'chats'),where('participant_id_2','==','admin'))));
  assert.equal(p2.size,3);
  await assertFails(getDocs(query(collection(outsider,'chats'),where('participant_ids','array-contains','admin'))));
  await assertSucceeds(updateDoc(chat(owner,'legacy'),{participant_ids:['owner','admin']}));
});
test('ordinary replies and unread updates work; no participant injection or support metadata tampering',async()=>{
  const owner=db('owner'), admin=db('admin'), outsider=db('outsider'), id=requestId(1);
  await assertSucceeds(setDoc(msg(admin,id,'reply'),{sender_id:'admin',text:'Synthetic reply'}));
  await assertSucceeds(updateDoc(chat(admin,id),{last_message:'Synthetic reply','unread_count.admin':0}));
  await assertFails(updateDoc(chat(owner,id),{participant_ids:['owner','admin','outsider']}));
  await assertFails(updateDoc(chat(owner,id),{support_receiver_uid:'outsider'}));
  await assertFails(updateDoc(chat(owner,id),{support_subject:'Changed'}));
  await assertFails(updateDoc(chat(owner,'normal'),{participant_id_2:'outsider'}));
  await assertFails(updateDoc(chat(owner,'normal'),{chat_type:'support'}));
  await assertFails(setDoc(msg(outsider,id,'reply2'),{sender_id:'outsider',text:'Bad'}));
  await assertSucceeds(setDoc(msg(owner,'normal','reply'),{sender_id:'owner',text:'Ordinary reply'}));
});
test('disabling new requests does not affect existing replies',async()=>{
  const owner=db('owner'),admin=db('admin'),id=requestId(2);
  await assertSucceeds(deleteDoc(config(admin)));
  await assertFails(createRequest(owner,id));
  await assertSucceeds(setDoc(msg(admin,requestId(1),'followup'),{sender_id:'admin',text:'Existing thread'}));
});
