'use strict';
const {validId,safeCounter}=require('./marketplace-domain');
/** Durable staged cleanup. Gate defaults OFF. All actual changes require approved migration/policy and explicit environment flag. */
function cleanupPlan(uid,{openReports=0,legacyUnmapped=false,due=false,approved=false}={}){
 if(!validId(uid))throw Error('invalid-user');
 const blockers=[];if(!approved)blockers.push('execution-not-approved');if(!due)blockers.push('grace-period-not-complete');if(openReports>0)blockers.push('unresolved-moderation-hold');if(legacyUnmapped)blockers.push('legacy-assets-unmapped');
 return {uid,eligible:blockers.length===0,blockers,storagePrefixes:[`products/${uid}/`,`services/${uid}/`],strategy:['unlink-interactions','unlink-follows-ratings','redact-owned-chat-messages','purge-owned-assets','remove-owned-listings-and-private-documents','delete-auth-last']};
}
function validStoragePrefix(uid,prefix){if(!validId(uid)||typeof prefix!=='string')return false;return prefix===`products/${uid}/`||prefix===`services/${uid}/`||new RegExp(`^chat_images/[A-Za-z0-9_-]+/${uid}/$`).test(prefix);}
// adapter calls must be idempotent and reject non-owner resources.
async function executePlan(plan,adapter){
 if(!plan?.eligible||!validId(plan.uid))throw Error('cleanup-not-eligible');
 const uid=plan.uid;
 await adapter.freezeAccount(uid);
 await adapter.unlinkInteractions(uid);
 await adapter.unlinkSocial(uid);
 const chatPrefixes=await adapter.redactOwnedChatMessages(uid);
 for(const prefix of new Set([...plan.storagePrefixes,...chatPrefixes])){
  if(!validStoragePrefix(uid,prefix))throw Error('unsafe-storage-prefix');
  await adapter.purgePrefix(prefix);
 }
 await adapter.removeOwnedListings(uid);
 await adapter.removeAuxiliary(uid);
 await adapter.removePrivateProfile(uid);
 await adapter.removeAuth(uid);
 return{ok:true};
}
function countDelta(value,delta){const n=safeCounter(value)+delta;if(n<0)throw Error('counter-review-required');return n;}
module.exports={cleanupPlan,validStoragePrefix,executePlan,countDelta};
