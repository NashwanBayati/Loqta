'use strict';
const safeString = (v, max=200) => typeof v === 'string' ? v.slice(0,max) : '';
const safeCount = (v) => Number.isSafeInteger(v) && v >= 0 ? v : 0;
function publicProfile(data) {
  return {name:safeString(data.name), profileImageUrl:safeString(data.profileImageUrl,2048),
    followerCount:safeCount(data.followerCount), sellerRatingCount:safeCount(data.sellerRatingCount),
    sellerRatingAvg:typeof data.sellerRatingAvg === 'number' && Number.isFinite(data.sellerRatingAvg) ? Math.min(5,Math.max(0,data.sellerRatingAvg)) : 0};
}
function otherParticipant(chat,sender) {
  const ids = chat && chat.participant_ids;
  if (!Array.isArray(ids) || ids.length !== 2 || new Set(ids).size !== 2 || !ids.every(x=>typeof x==='string' && x.length) || !ids.includes(sender)) return null;
  return ids.find(x=>x!==sender);
}
function stripLocation(data) {
  const out = {...data, locationLat:null, locationLng:null, locationSource:null};
  if (out.attributes && typeof out.attributes === 'object' && !Array.isArray(out.attributes)) {
    out.attributes={...out.attributes};
    for (const k of ['locationLat','locationLng','locationSource']) delete out.attributes[k];
  }
  return out;
}
module.exports={publicProfile,otherParticipant,stripLocation};
