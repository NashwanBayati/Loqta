import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,setDoc} from 'firebase/firestore';
import {ref,uploadBytes,getBytes,deleteObject} from 'firebase/storage';
import assert from 'node:assert/strict';
let env;
const projectId='demo-loqta-editorial';
const bucket='gs://demo-loqta-editorial.appspot.com';
const account=(id,provider='password')=>env.authenticatedContext(id,{firebase:{sign_in_provider:provider}});
const image=new Uint8Array([0xff,0xd8,0xff,0xd9]);
const upload=(storage,path,contentType='image/jpeg')=>uploadBytes(ref(storage,path),image,{contentType});
before(async()=>{
  env=await initializeTestEnvironment({projectId,
    firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')},
    storage:{rules:readFileSync(new URL('../storage.rules',import.meta.url),'utf8')}});
  await env.clearFirestore(); await env.clearStorage();
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/seller'),{isAdmin:false}),
      setDoc(doc(d,'users/buyer'),{isAdmin:false}),
      setDoc(doc(d,'users/admin'),{isAdmin:true}),
      setDoc(doc(d,'chats/example'),{participant_ids:['seller','buyer']}),
      setDoc(doc(d,'chats/legacy'),{participant_id_1:'seller',participant_id_2:'buyer'}),
    ]);
  });
});
after(async()=>env?.cleanup());

test('listing image writes scoped to owner and admin; public reads continue',async()=>{
 const seller=account('seller').storage(bucket), buyer=account('buyer').storage(bucket),
  admin=account('admin').storage(bucket),guest=env.unauthenticatedContext().storage(bucket);
 assert.equal((await assertSucceeds(upload(seller,'products/seller/listing/photo.jpg'))).metadata.contentType,'image/jpeg');
 await assertSucceeds(getBytes(ref(guest,'products/seller/listing/photo.jpg')));
 await assertFails(upload(buyer,'products/seller/listing/photo.jpg'));
 await assertFails(deleteObject(ref(buyer,'products/seller/listing/photo.jpg')));
 await assertFails(upload(seller,'services/buyer/listing/photo.jpg'));
 await assertFails(upload(account('seller','anonymous').storage(bucket),'products/seller/new/photo.jpg'));
 await assertFails(upload(seller,'products/seller/listing/not-image','text/plain'));
 await assertSucceeds(upload(admin,'admin_ads/photo.jpg'));
 await assertFails(upload(seller,'admin_ads/photo.jpg'));
});
test('chat attachments can be created by sender and read only by participants, including legacy chat membership',async()=>{
 const seller=account('seller').storage(bucket),buyer=account('buyer').storage(bucket),
  outsider=account('outsider').storage(bucket),admin=account('admin').storage(bucket),guest=env.unauthenticatedContext().storage(bucket);
 const path='chat_images/example/seller/0123456789abcdef0123456789abcdef';
 await assertSucceeds(upload(seller,path));
 await assertSucceeds(getBytes(ref(buyer,path)));
 await assertFails(getBytes(ref(outsider,path)));
 await assertFails(getBytes(ref(admin,path)));
 await assertFails(getBytes(ref(guest,path)));
 await assertFails(upload(buyer,path));
 await assertFails(upload(outsider,'chat_images/example/outsider/new'));
 await assertFails(deleteObject(ref(buyer,path)));
 await assertFails(deleteObject(ref(seller,path)));
 await assertSucceeds(upload(seller,'chat_images/legacy/seller/new'));
 await assertSucceeds(getBytes(ref(buyer,'chat_images/legacy/seller/new')));
 await assertFails(upload(seller,'chat_images/unscoped.jpg'));
});
