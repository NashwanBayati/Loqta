import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,setDoc,getCountFromServer,getDocsFromServer,collection,query,where,orderBy,limit,Timestamp} from 'firebase/firestore';
let env;
const projectId=process.env.GCLOUD_PROJECT || 'demo-loqta-editorial';
const start=Timestamp.fromDate(new Date('2031-02-01T21:00:00Z'));
const end=Timestamp.fromDate(new Date('2031-02-02T21:00:00Z'));
const inside=Timestamp.fromDate(new Date('2031-02-02T12:00:00Z'));
const db=(id)=>env.authenticatedContext(id,{firebase:{sign_in_provider:'password'}}).firestore();
const range=(d,col,field)=>query(collection(d,col),where(field,'>=',start),where(field,'<',end));
before(async()=>{
  env=await initializeTestEnvironment({projectId,firestore:{rules:readFileSync(new URL('../firestore.rules',import.meta.url),'utf8')}});
  await env.withSecurityRulesDisabled(async(c)=>{
    const d=c.firestore();
    await Promise.all([
      setDoc(doc(d,'users/dashboard_admin_demo'),{isAdmin:true}),
      setDoc(doc(d,'users/dashboard_demo_in'),{createdAt:inside,authProvider:'email',isAdmin:false}),
      setDoc(doc(d,'users/dashboard_demo_guest'),{createdAt:start,authProvider:'guest',isAdmin:false}),
      setDoc(doc(d,'users/dashboard_demo_out'),{createdAt:end,authProvider:'email',isAdmin:false}),
      setDoc(doc(d,'products/dashboard_demo_p'),{createdAt:start,name:'Synthetic product'}),
      setDoc(doc(d,'products/dashboard_demo_p2'),{createdAt:inside,name:'Synthetic product 2'}),
      setDoc(doc(d,'products/dashboard_demo_old'),{createdAt:Timestamp.fromMillis(start.toMillis()-1)}),
      setDoc(doc(d,'services/dashboard_demo_s'),{postedAt:inside,title:'Synthetic service'}),
      setDoc(doc(d,'services/dashboard_demo_legacy'),{postedAt:'2031-02-02T12:00:00Z'}),
      setDoc(doc(d,'services/dashboard_demo_out'),{postedAt:end}),
    ]);
  });
});
after(async()=>env?.cleanup());
test('admin aggregate counts match Baghdad half-open date interval and recent reads are bounded',async()=>{
  const admin=db('dashboard_admin_demo');
  for(const [col,field,expected] of [['users','createdAt',2],['products','createdAt',2],['services','postedAt',1]]){
    const res=await assertSucceeds(getCountFromServer(range(admin,col,field)));
    assert.equal(res.data().count,expected);
  }
  const recent=await assertSucceeds(getDocsFromServer(query(range(admin,'products','createdAt'),orderBy('createdAt','desc'),limit(6))));
  assert.deepEqual(recent.docs.map(d=>d.id),['dashboard_demo_p2','dashboard_demo_p']);
});
test('unauthenticated account aggregation is denied by existing rules',async()=>{
  await assertFails(getCountFromServer(range(env.unauthenticatedContext().firestore(),'users','createdAt')));
});
