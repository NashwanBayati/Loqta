'use strict';
const {createHash}=require('node:crypto');
const ALLOWED_COLLECTIONS=new Set(['products','services']);
const REPORT_REASONS=new Set(['spam','fraud','harassment','unsafe','inappropriate','other']);
const validId=(x)=>typeof x==='string' && /^[A-Za-z0-9_-]{1,180}$/.test(x);
const safeCounter=(value)=>Number.isSafeInteger(value)&&value>=0?value:0;
function listingKey(collection,id){if(!ALLOWED_COLLECTIONS.has(collection)||!validId(id))throw Error('invalid-listing');return `${collection}_${id}`;}
function utcDay(date){if(!(date instanceof Date)||!Number.isFinite(date.getTime()))throw Error('invalid-date');return date.toISOString().slice(0,10);}
function applyInteraction(listing,current,action,active,day){
 if(listing.interactionVersion!==2)throw Error('migration-required');
 const prior=current||{}, state={saved:prior.saved===true,liked:prior.liked===true,lastViewedDay:typeof prior.lastViewedDay==='string'?prior.lastViewedDay:null};
 const field=action==='save'?'saved':action==='like'?'liked':action==='view'?'lastViewedDay':null;
 if(!field || (action!=='view'&&typeof active!=='boolean'))throw Error('invalid-action');
 const countField=action==='save'?'saveCount':action==='like'?'likeCount':'viewCount';
 const count=safeCounter(listing[countField]);
 if(action==='view') {if(state.lastViewedDay===day)return {changed:false,state,countField,count};state.lastViewedDay=day;return {changed:true,state,countField,count:count+1};}
 if(state[field]===active)return {changed:false,state,countField,count};
 if(!active&&count===0)throw Error('counter-review-required');
 state[field]=active;return {changed:true,state,countField,count:count+(active?1:-1)};
}
function reportInput(data){if(!['listing','user','chat'].includes(data?.kind)||!validId(data?.id)||!REPORT_REASONS.has(data.reason))throw Error('invalid-report');if(data.kind==='listing'&&!ALLOWED_COLLECTIONS.has(data.collection))throw Error('invalid-report');if(data.note!=null&&(typeof data.note!=='string'||data.note.length>500))throw Error('invalid-report');return {kind:data.kind,id:data.id,collection:data.kind==='listing'?data.collection:null,reason:data.reason,note:(data.note||'').trim()};}
function reportKey(uid,r){if(!validId(uid))throw Error('invalid-user');return createHash('sha256').update(JSON.stringify([uid,r.kind,r.collection,r.id])).digest('hex');}
function canRate(contact){return contact?.sent===true&&contact?.received===true;}
function publicListingMigration(data){
 const distinct=(v)=>[...new Set((Array.isArray(v)?v:[]).filter(validId))];
 const liked=distinct(data.likedBy), saved=distinct(data.savedBy); // Never infer that old likes were bookmarks.
 const interactions=new Map();for(const uid of new Set([...liked,...saved]))interactions.set(uid,{liked:liked.includes(uid),saved:saved.includes(uid)});
 const publicRecord={...data,interactionVersion:2,likeCount:liked.length,saveCount:saved.length,viewCount:safeCounter(data.viewCount)};
 for(const field of ['likedBy','savedBy','isFavorite','isLiked'])delete publicRecord[field];
 return {publicRecord,interactions:[...interactions].map(([uid,state])=>({uid,...state})),needsReview:(data.likeCount!=null&&data.likeCount!==liked.length)||(!Array.isArray(data.savedBy)&&liked.length>0)};
}
module.exports={ALLOWED_COLLECTIONS,REPORT_REASONS,validId,safeCounter,listingKey,utcDay,applyInteraction,reportInput,reportKey,canRate,publicListingMigration};
