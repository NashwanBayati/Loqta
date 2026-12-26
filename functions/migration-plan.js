'use strict';
const {publicProfile,stripLocation}=require('./privacy');
/** Offline-only planner: caller supplies sanitized/synthetic document envelopes; returns counts and planned transforms, never writes. */
function plan(input){
  return {publicProfiles:(input.users||[]).map(({id,data})=>({id,data:publicProfile(data)})),
    listings:(input.listings||[]).map(({id,data})=>({id,data:stripLocation(data)})),
    chats:(input.chats||[]).map(({id,data})=>{const a=data.participant_id_1,b=data.participant_id_2;if(typeof a!=='string'||typeof b!=='string'||!a||!b||a===b)return{id,needsReview:true};return{id,participant_ids:[a,b]};})};
}
module.exports={plan};
if(require.main===module) { const sample={users:[{id:'sample',data:{name:'Example',email:'not-copied'}}],listings:[{id:'sample-listing',data:{locationLat:1,locationLng:2}}],chats:[{id:'sample-chat',data:{participant_id_1:'a',participant_id_2:'b'}}]};console.log(JSON.stringify(plan(sample),null,2)); }
