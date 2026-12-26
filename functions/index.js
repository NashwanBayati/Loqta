const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

async function deleteChatMessages(chatRef) {
  while (true) {
    const messagesSnap = await chatRef.collection('messages').limit(400).get();

    if (messagesSnap.empty) {
      break;
    }

    const batch = admin.firestore().batch();
    messagesSnap.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
  }
}

async function deleteQueryInBatches(query) {
  while (true) {
    const snap = await query.limit(400).get();
    if (snap.empty) {
      break;
    }

    const batch = admin.firestore().batch();
    snap.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
  }
}

async function deleteUserNotificationsSubcollection(userId) {
  const notificationsRef = admin
    .firestore()
    .collection('users')
    .doc(userId)
    .collection('notifications');

  while (true) {
    const snap = await notificationsRef.limit(400).get();
    if (snap.empty) {
      break;
    }

    const batch = admin.firestore().batch();
    snap.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
  }
}

async function deleteUserChats(userId) {
  const chatsRef = admin.firestore().collection('chats');

  const [legacyP1, legacyP2, participantList] = await Promise.all([
    chatsRef.where('participant_id_1', '==', userId).get(),
    chatsRef.where('participant_id_2', '==', userId).get(),
    chatsRef.where('participant_ids', 'array-contains', userId).get(),
  ]);

  const chatsMap = new Map();
  [...legacyP1.docs, ...legacyP2.docs, ...participantList.docs].forEach((doc) => {
    chatsMap.set(doc.ref.path, doc.ref);
  });

  for (const chatRef of chatsMap.values()) {
    await deleteChatMessages(chatRef);
    await chatRef.delete();
  }
}

async function deleteUserOwnedListings(userId) {
  const productsQuery = admin
    .firestore()
    .collection('products')
    .where('sellerId', '==', userId);
  const servicesQuery = admin
    .firestore()
    .collection('services')
    .where('ownerId', '==', userId);

  await Promise.all([
    deleteQueryInBatches(productsQuery),
    deleteQueryInBatches(servicesQuery),
  ]);
}

async function deleteUserAuxiliaryData(userId) {
  const txQuery = admin
    .firestore()
    .collection('coin_transactions')
    .where('userId', '==', userId);

  await Promise.all([
    deleteQueryInBatches(txQuery),
    deleteUserNotificationsSubcollection(userId),
  ]);
}

// Production cleanup only after independent migration and privacy/retention approval.
function deletionApproved(){return process.env.LOQTA_DELETION_EXECUTION_ENABLED==='true' && process.env.LOQTA_LEGACY_ASSET_MIGRATION_COMPLETE==='true';}
async function pendingModeration(uid){
 const db=admin.firestore();let n=0;
 for(const field of ['subjectUserId','reporterUid']){
  for(const status of ['open','in_review']){const snap=await db.collection('moderation_reports').where(field,'==',uid).where('status','==',status).limit(1).get();n+=snap.size;}
 }
 return n;
}
async function forEachPage(query,fn){
 let cursor=null;for(let page=0;page<100;page++){
  let q=query.orderBy(admin.firestore.FieldPath.documentId()).limit(100);if(cursor)q=q.startAfter(cursor);
  const snap=await q.get();for(const doc of snap.docs)await fn(doc);
  if(snap.size<100)return;cursor=snap.docs[snap.size-1];
 }
 throw Error('bounded cleanup requires another run');
}
async function deleteUserCompletely(uid){
 const db=admin.firestore(),profile=db.collection('users').doc(uid),job=db.collection("deletion_jobs").doc(uid),user=await profile.get();
 const processing=(await job.get()).exists;
 const dueAt=user.data()?.accountDeleteAfter;const due=processing||(!!dueAt&&dueAt.toMillis()<=Date.now()&&user.data()?.accountDeletionPending===true);
 // A hold requires human review; no automatic deletion while open disputes exist.
 const plan=deletion.cleanupPlan(uid,{due,approved:deletionApproved(),legacyUnmapped:!deletionApproved(),openReports:deletionApproved()?await pendingModeration(uid):0});
 if(!plan.eligible)return {ok:false,blockers:plan.blockers};
 const byKey=(collection,id)=>db.collection(collection).doc(id);
 const adapter={
  async freezeAccount(id){await job.set({status:'processing'},{merge:true});await db.collection('deleted_accounts').doc(id).set({createdAt:admin.firestore.FieldValue.serverTimestamp()},{merge:true});if((await profile.get()).exists)await profile.set({accountDeletionProcessing:true},{merge:true});try{await admin.auth().updateUser(id,{disabled:true});await admin.auth().revokeRefreshTokens(id);}catch(e){if(e.code!=='auth/user-not-found')throw e;}},
  async unlinkInteractions(id){await forEachPage(profile.collection('listing_interactions'),async state=>{
    const v=state.data();if(!market.ALLOWED_COLLECTIONS.has(v.collection)||!market.validId(v.listingId))throw Error('invalid-interaction-needs-review');
    const listing=byKey(v.collection,v.listingId);
    await db.runTransaction(async tx=>{const [current,item]=await Promise.all([tx.get(state.ref),tx.get(listing)]);if(!current.exists)return;const x=current.data();if(item.exists){const data=item.data(),changes={};if(x.saved)changes.saveCount=deletion.countDelta(data.saveCount,-1);if(x.liked)changes.likeCount=deletion.countDelta(data.likeCount,-1);if(Object.keys(changes).length)tx.update(listing,changes);}tx.delete(state.ref);});
   });},
  async unlinkSocial(id){
   await forEachPage(profile.collection('following'),async link=>{const target=link.id,other=byKey('users',target),reverse=other.collection('followers').doc(id);await db.runTransaction(async tx=>{const [local,remote,doc]=await Promise.all([tx.get(link.ref),tx.get(reverse),tx.get(other)]);if(!local.exists)return;if(doc.exists&&remote.exists)tx.update(other,{followerCount:deletion.countDelta(doc.data().followerCount,-1)});tx.delete(reverse);tx.delete(link.ref);});});
   await forEachPage(profile.collection('followers'),async link=>{await byKey('users',link.id).collection('following').doc(id).delete();await link.ref.delete();});
   await forEachPage(profile.collection('rated_sellers'),async link=>{const other=byKey('users',link.id),rate=other.collection('seller_ratings').doc(id);await db.runTransaction(async tx=>{const [local,remote,doc]=await Promise.all([tx.get(link.ref),tx.get(rate),tx.get(other)]);if(!local.exists)return;if(doc.exists&&remote.exists){const count=deletion.countDelta(doc.data().sellerRatingCount,-1),sum=deletion.countDelta(doc.data().sellerRatingSum,-remote.data().rating);tx.update(other,{sellerRatingCount:count,sellerRatingSum:sum,sellerRatingAvg:count?sum/count:0});}tx.delete(rate);tx.delete(link.ref);});});
   await forEachPage(profile.collection('seller_ratings'),async link=>{await byKey('users',link.id).collection('rated_sellers').doc(id).delete();await link.ref.delete();});
  },
  async redactOwnedChatMessages(id){const prefixes=[];await forEachPage(db.collection('chats').where('participant_ids','array-contains',id),async chat=>{
    if(!market.validId(chat.id))throw Error('legacy-chat-needs-review');prefixes.push(`chat_images/${chat.id}/${id}/`);
    await forEachPage(chat.ref.collection('messages').where('sender_id','==',id),async msg=>{await msg.ref.set({text:'[deleted]',sender_name:'Deleted account',sender_avatar:null,image_paths:[],is_image:false,is_location:false,latitude:null,longitude:null,location_name:null,redacted:true},{merge:true});});
    const d=chat.data(),patch={last_message:'[conversation retained; account deleted]',product_image_url:null};
    if(d.participant_id_1===id){patch.participant_name_1='Deleted account';patch.participant_avatar_1=null;}
    if(d.participant_id_2===id){patch.participant_name_2='Deleted account';patch.participant_avatar_2=null;}
    await chat.ref.set(patch,{merge:true});
   });return prefixes;},
  async purgePrefix(prefix){if(!deletion.validStoragePrefix(uid,prefix))throw Error('unsafe-storage-prefix');await admin.storage().bucket().deleteFiles({prefix,force:false});},
  async removeOwnedListings(id){for(const [kind,field] of [['products','sellerId'],['services','ownerId']])await forEachPage(db.collection(kind).where(field,'==',id),async doc=>{await db.recursiveDelete(doc.ref);});},
  async removeAuxiliary(id){await forEachPage(db.collection('coin_transactions').where('userId','==',id),async doc=>doc.ref.delete());await forEachPage(db.collection('deleted_products').where('ownerId','==',id),async doc=>db.recursiveDelete(doc.ref));
   for(const [group,field] of [['listing_interactions','ownerId'],['blocked','targetUid'],['conversation_contacts','targetUid'],['peers','targetUid']])await forEachPage(db.collectionGroup(group).where(field,'==',id),async doc=>doc.ref.delete());
   await db.recursiveDelete(db.collection('communication_blocks').doc(id));
   await forEachPage(db.collectionGroup('notifications').where('actorId','==',id),async doc=>doc.ref.set({actorId:null,message:'Deleted account'},{merge:true}));
   // Closed reports remain restricted for the documented retention period, but remove identity/notes. Open reports would have blocked execution.
   for(const field of ['reporterUid','subjectUserId'])await forEachPage(db.collection('moderation_reports').where(field,'==',id),async doc=>doc.ref.set({[field]:null,note:'',redacted:true},{merge:true}));
  },
  async removePrivateProfile(id){await db.collection('public_profiles').doc(id).delete();await db.recursiveDelete(profile);},
  async removeAuth(id){try{await admin.auth().deleteUser(id);}catch(e){if(e.code!=='auth/user-not-found')throw e;}}
 };
 const result=await deletion.executePlan(plan,adapter);await job.delete();return result;
}

exports.requestAccountDeletion = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const userId = await authenticatedMember(context);
  const existing=await admin.firestore().collection('users').doc(userId).get();
  if(existing.data()?.accountDeletionProcessing===true)throw new functions.https.HttpsError('failed-precondition','Deletion processing');
  if(existing.data()?.accountDeletionPending===true && existing.data()?.accountDeleteAfter) return {success:true,userId,deleteAfter:existing.data().accountDeleteAfter.toDate().toISOString()};
  const now = admin.firestore.Timestamp.now();
  const deleteAfterMs = Date.now() + (30 * 24 * 60 * 60 * 1000);
  const deleteAfter = admin.firestore.Timestamp.fromMillis(deleteAfterMs);

  await admin.firestore().collection('users').doc(userId).set(
    {
      accountDeletionPending: true,
      accountDeletionRequestedAt: now,
      accountDeleteAfter: deleteAfter,
      updatedAt: now,
    },
    { merge: true },
  );

  return {
    success: true,
    userId,
    deleteAfter: deleteAfter.toDate().toISOString(),
  };
});

exports.cancelAccountDeletionRequest = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const userId = context.auth.uid;
  const userRef = admin.firestore().collection('users').doc(userId);
  const userDoc = await userRef.get();

  if (!userDoc.exists) {
    throw new functions.https.HttpsError(
      'not-found',
      'User document not found.',
    );
  }

  if(userDoc.data()?.accountDeletionProcessing===true)throw new functions.https.HttpsError('failed-precondition','Deletion processing');
  await userRef.set(
    {
      accountDeletionPending: false,
      accountDeletionRequestedAt: null,
      accountDeleteAfter: null,
      updatedAt: admin.firestore.Timestamp.now(),
    },
    { merge: true },
  );

  return {
    success: true,
    userId,
    cancelled: true,
  };
});

exports.processPendingAccountDeletions = functions.pubsub
  .schedule('0 2 * * *')
  .timeZone('Asia/Baghdad')
  .onRun(async () => {
    if(!deletionApproved()) { functions.logger.info('Account deletion execution is gated off'); return null; }
    const usersRef = admin.firestore().collection('users');
    const pendingSnap = await usersRef
      .where('accountDeletionPending', '==', true).where('accountDeleteAfter','<=',admin.firestore.Timestamp.now()).orderBy('accountDeleteAfter').limit(20)
      .get();

    const retries=await admin.firestore().collection('deletion_jobs').where('status','==','processing').limit(20).get();
    const candidates=[...new Set([...pendingSnap.docs,...retries.docs].map(d=>d.id))].slice(0,20);
    let deletedCount=0;
    for(const id of candidates){
      try {
        const result=await deleteUserCompletely(id);
        if(result.ok) deletedCount+=1;
      } catch (error) {
        functions.logger.error('Due account cleanup deferred for review');
      }
    }

    functions.logger.info('Pending account deletion run completed', {
      dueCandidates: candidates.length,
      deletedCount,
    });

    return null;
  });

exports.sendChatNotification = functions.firestore
  .document('chats/{chatId}/messages/{messageId}')
  .onCreate(async (snap, context) => {
    const message = snap.data();
    const senderId = message.sender_id;
    const chatSnap = await admin.firestore().collection('chats').doc(context.params.chatId).get();
    const receiverId = privacy.otherParticipant(chatSnap.data(), senderId);
    if (!receiverId || await eitherBlocked(admin.firestore(),senderId,receiverId)) return null;
    const contactBatch=admin.firestore().batch();
    contactBatch.set(admin.firestore().collection('users').doc(senderId).collection('conversation_contacts').doc(receiverId),{sent:true,targetUid:receiverId},{merge:true});
    contactBatch.set(admin.firestore().collection('users').doc(receiverId).collection('conversation_contacts').doc(senderId),{received:true,targetUid:senderId},{merge:true});
    await contactBatch.commit();
    const sender = senderId ? await admin.firestore().collection('public_profiles').doc(senderId).get() : null;
    const senderName = sender?.data()?.name || 'مجهول';

    if (!receiverId) return null;
    if (senderId && receiverId === senderId) return null;

    const userDoc = await admin.firestore().collection('users').doc(receiverId).get();
    if (!userDoc.exists) return null;

    const fcmToken = userDoc.get('fcmToken');
    if (!fcmToken) return null;

    // Do not leak chat text or private attachments to the lock screen.
    const body = 'لديك رسالة جديدة';

    const payload = {
      notification: {
        title: `رسالة جديدة من ${senderName}`,
        body,
      },
      data: {
        chatId: context.params.chatId,
        senderId: senderId || '',
        senderName,
        receiverId,
        type: 'chat_message',
      },
      android: {
        priority: 'high',
        notification: {
          icon: 'ic_launcher',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
      token: fcmToken,
    };

    return admin.messaging().send(payload);
  });

exports.sendUserFeedNotification = functions.firestore
  .document('users/{userId}/notifications/{notificationId}')
  .onCreate(async (snap, context) => {
    const data = snap.data() || {};
    const userId = context.params.userId;

    if (!userId) return null;

    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    if (!userDoc.exists) return null;

    const fcmToken = userDoc.get('fcmToken');
    if (!fcmToken) return null;

    const type = (data.type || '').toString();
    const actorName = (data.actorName || '').toString();
    const amount = (data.amount || '').toString();
    const reason = (data.reason || '').toString();
    const defaultBody = (data.message || 'لديك إشعار جديد').toString();

    let title = 'إشعار جديد';
    let body = defaultBody;

    if (type === 'coin_received') {
      title = 'تم استلام كوينز';
      body = amount
        ? `+${amount} كوينز${reason ? ` - ${reason}` : ''}`
        : defaultBody;
    } else if (type === 'seller_follow') {
      title = 'متابع جديد';
      body = actorName ? `${actorName} بدأ بمتابعتك` : defaultBody;
    } else if (type === 'seller_rating') {
      title = 'تقييم جديد';
      body = defaultBody;
    } else if (type === 'seller_like') {
      title = 'إعجاب جديد';
      body = defaultBody;
    }

    const payload = {
      notification: {
        title,
        body,
      },
      data: {
        type: 'user_notification',
        notificationType: type,
        notificationId: context.params.notificationId,
        title,
        body,
        targetType: (data.targetType || '').toString(),
        targetId: (data.targetId || '').toString(),
      },
      android: {
        priority: 'high',
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
      token: fcmToken,
    };

    return admin.messaging().send(payload);
  });

// ─── Helper: send a notification to all users with an FCM token ────────────
async function sendBroadcastNotification({ title, body, type }) {
  const usersSnap = await admin.firestore()
    .collection('users')
    .where('fcmToken', '!=', null)
    .get();

  if (usersSnap.empty) return;

  const tokens = [];
  usersSnap.forEach(doc => {
    const token = doc.get('fcmToken');
    if (typeof token === 'string' && token.length > 0) {
      tokens.push(token);
    }
  });

  if (tokens.length === 0) return;

  // Firebase allows max 500 tokens per multicast
  const BATCH = 500;
  for (let i = 0; i < tokens.length; i += BATCH) {
    const batch = tokens.slice(i, i + BATCH);
    await admin.messaging().sendEachForMulticast({
      tokens: batch,
      notification: { title, body },
      android: {
        priority: 'high',
        notification: {
          icon: 'ic_launcher',
          sound: 'default',
        },
      },
      apns: {
        payload: { aps: { sound: 'default' } },
      },
      data: { type },
    });
  }
}

// ─── Daily 10:00 – New Offers Notification ─────────────────────────────────
exports.sendDailyOffersNotification = functions.pubsub
  .schedule('0 10 * * *')
  .timeZone('Asia/Baghdad')
  .onRun(async () => {
    const messages = [
      { title: '🛍️ عروض جديدة بانتظارك!', body: 'لا تفوّت أفضل الصفقات اليوم – تسوّق الآن على لُگطة' },
      { title: '✨ اكتشف أحدث المنتجات', body: 'آلاف العروض المميزة في انتظارك على لُگطة' },
      { title: '🎯 وجدنا لك عروضاً رائعة!', body: 'تفضّل وتصفّح أحدث الإعلانات على لُگطة الآن' },
    ];
    const pick = messages[Math.floor(Math.random() * messages.length)];
    return sendBroadcastNotification({ title: pick.title, body: pick.body, type: 'promo_offers' });
  });

// ─── Daily 20:00 – Evening Engagement Notification ────────────────────────
exports.sendEveningReminderNotification = functions.pubsub
  .schedule('0 20 * * *')
  .timeZone('Asia/Baghdad')
  .onRun(async () => {
    const messages = [
      { title: '🌙 لا يفوتك شيء هذا المساء', body: 'ادخل الآن إلى لُگطة وشاهد أحدث العروض قبل الجميع' },
      { title: '🔥 ربما ينتظرك عرض مناسب', body: 'تصفّح لُگطة هذا المساء فقد تجد ما تبحث عنه بسعر ممتاز' },
      { title: '📦 جرّب جولة سريعة على لُگطة', body: 'إعلانات جديدة أضيفت اليوم وقد تجد بينها صفقتك القادمة' },
    ];
    const pick = messages[Math.floor(Math.random() * messages.length)];
    return sendBroadcastNotification({ title: pick.title, body: pick.body, type: 'promo_evening' });
  });

// ─── Every Monday 12:00 – Seller Motivation Notification ───────────────────
exports.sendWeeklySellerNotification = functions.pubsub
  .schedule('0 12 * * 1')
  .timeZone('Asia/Baghdad')
  .onRun(async () => {
    const messages = [
      { title: '💰 لديك شيء تبيعه؟', body: 'لُگطة هو المكان الأمثل – أضف إعلانك الآن مجاناً وابلغ آلاف المشترين' },
      { title: '🚀 ابدأ البيع اليوم على لُگطة', body: 'آلاف المشترين ينتظرون منتجاتك – انشر إعلانك الآن مجاناً!' },
      { title: '🏪 حوّل ما لا تحتاجه إلى نقود', body: 'أضف إعلانك على لُگطة في دقيقة واحدة وابدأ البيع اليوم' },
    ];
    const pick = messages[Math.floor(Math.random() * messages.length)];
    return sendBroadcastNotification({ title: pick.title, body: pick.body, type: 'promo_sell' });
  });

// Retention: do not automatically destroy conversations after a listing is deleted.
exports.cleanupDeletedListingChats = functions.pubsub
  .schedule('0 3 * * *').timeZone('Asia/Baghdad').onRun(async () => null);

// ─── Daily 09:00 – Expiring Products Notification (personal per seller) ────
exports.sendExpiringProductsNotifications = functions.pubsub
  .schedule('0 9 * * *')
  .timeZone('Asia/Baghdad')
  .onRun(async () => {
    const now = admin.firestore.Timestamp.now();
    const sevenDaysLater = admin.firestore.Timestamp.fromMillis(
      now.toMillis() + 7 * 24 * 60 * 60 * 1000,
    );

    // Find all products expiring within the next 7 days
    const productsSnap = await admin.firestore()
      .collection('products')
      .where('expiresAt', '>', now)
      .where('expiresAt', '<=', sevenDaysLater)
      .get();

    if (productsSnap.empty) return null;

    // Group by sellerId
    const sellerCounts = new Map();
    productsSnap.forEach(doc => {
      const sellerId = doc.get('sellerId');
      if (typeof sellerId === 'string' && sellerId.length > 0) {
        sellerCounts.set(sellerId, (sellerCounts.get(sellerId) || 0) + 1);
      }
    });

    // Send a personal FCM to each seller
    for (const [sellerId, count] of sellerCounts) {
      const userDoc = await admin.firestore().collection('users').doc(sellerId).get();
      if (!userDoc.exists) continue;
      const fcmToken = userDoc.get('fcmToken');
      if (typeof fcmToken !== 'string' || fcmToken.length === 0) continue;

      const title = count === 1
        ? '⚠️ لديك منتج سينتهي خلال 7 أيام'
        : `⚠️ لديك ${count} منتجات ستنتهي خلال 7 أيام`;
      const body = 'افتح ملفك الشخصي لتمديد المنتجات والإبقاء عليها نشطة';

      await admin.messaging().send({
        token: fcmToken,
        notification: { title, body },
        android: {
          priority: 'high',
          notification: { icon: 'ic_launcher', sound: 'default' },
        },
        apns: { payload: { aps: { sound: 'default' } } },
        data: { type: 'expiring_products' },
      });
    }

    return null;
  });

exports.adminDeleteUserCompletely = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const callerId = context.auth.uid;
  const callerDoc = await admin.firestore().collection('users').doc(callerId).get();
  const callerIsAdmin = callerDoc.exists && callerDoc.get('isAdmin') === true;

  if (!callerIsAdmin) {
    throw new functions.https.HttpsError(
      'permission-denied',
      'Only admins can delete users.',
    );
  }

  const userId = typeof data?.userId === 'string' ? data.userId.trim() : '';
  if (!userId) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'userId is required.',
    );
  }

  if (userId === callerId) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Admin account cannot delete itself.',
    );
  }

  throw new functions.https.HttpsError('failed-precondition','Immediate admin deletion is disabled; use a reviewed retention and account-deletion request.');
});
// A server-managed public projection: no phone, email, coordinates, wallet,
// auth provider, notification tokens or admin status are copied.
const privacy = require('./privacy');
exports.syncPublicProfile = functions.firestore.document('users/{uid}').onWrite(async (change, context) => {
  const ref = admin.firestore().collection('public_profiles').doc(context.params.uid);
  if (!change.after.exists) return ref.delete();
  return ref.set(privacy.publicProfile(change.after.data() || {}));
});

async function authenticatedMember(context) {
  const uid=context.auth?.uid;
  if (!uid || context.auth.token.firebase?.sign_in_provider === 'anonymous') throw new functions.https.HttpsError('unauthenticated','Sign in first');
  const db=admin.firestore(); const [job,tombstone]=await Promise.all([db.collection("deletion_jobs").doc(uid).get(),db.collection("deleted_accounts").doc(uid).get()]);
  if(job.exists||tombstone.exists)throw new functions.https.HttpsError("permission-denied","Account deletion in progress");
  return uid;
}
function validDocId(value) { return typeof value === 'string' && value.length > 0 && value.length <= 180 && !value.includes('/'); }
function badInput() { return new functions.https.HttpsError('invalid-argument','Invalid request'); }
const market = require('./marketplace-domain');
const deletion = require('./account-cleanup');
const {FieldValue} = admin.firestore;
function interactionError(error) {
  if (error?.code && typeof error.code === 'string') throw error;
  if (error?.message === 'migration-required' || error?.message === 'counter-review-required') throw new functions.https.HttpsError('failed-precondition','Listing data requires migration/review');
  throw badInput();
}
function blockRef(db,a,b) { return db.collection('users').doc(a).collection('blocked').doc(b); }
async function eitherBlocked(db,a,b,transaction=null) {
  if (!market.validId(a) || !market.validId(b)) return true;
  const refs=[blockRef(db,a,b),blockRef(db,b,a)];
  const states=await Promise.all(refs.map(ref=>transaction?transaction.get(ref):ref.get()));
  return states.some(s=>s.exists);
}
// Authoritative interaction state is private to the actor. Public records carry only counts.
exports.listingInteraction = functions.https.onCall(async(data,context)=>{
  const uid=await authenticatedMember(context); let key;
  try {key=market.listingKey(data?.collection,data?.id);} catch(e){throw badInput();}
  if(!['save','like','view'].includes(data.action) || (data.action!=='view'&&typeof data.active!=='boolean'))throw badInput();
  const db=admin.firestore(); const ref=db.collection(data.collection).doc(data.id);
  const stateRef=db.collection('users').doc(uid).collection('listing_interactions').doc(key);
  return db.runTransaction(async tx=>{
    const [snap,prior]=await Promise.all([tx.get(ref),tx.get(stateRef)]);
    if(!snap.exists)throw new functions.https.HttpsError('not-found','Listing not found');
    const listing=snap.data(), owner=listing[data.collection==='products'?'sellerId':'ownerId'];
    if(!market.validId(owner))throw new functions.https.HttpsError('failed-precondition','Listing owner unavailable');
    if(uid===owner && data.action!=='save')throw new functions.https.HttpsError('failed-precondition','Cannot interact with your own listing');
    if((data.action==='view'||data.active) && (await eitherBlocked(db,uid,owner,tx)))throw new functions.https.HttpsError('permission-denied','Interaction unavailable');
    let next;try{next=market.applyInteraction(listing,prior.data(),data.action,data.active,market.utcDay(new Date()));}catch(error){interactionError(error);}
    if(!next.changed)return {ok:true,count:next.count,saved:next.state.saved,liked:next.state.liked};
    tx.set(stateRef,{...next.state,collection:data.collection,listingId:data.id,ownerId:owner,updatedAt:FieldValue.serverTimestamp()},{merge:true});
    tx.update(ref,{[next.countField]:next.count});
    // One deterministic notification document per actor/listing prevents toggle spam.
    if(data.action==='like'&&data.active&&owner!==uid){
      const notif=db.collection('users').doc(owner).collection('notifications').doc(`like_${uid}_${key}`);
      tx.set(notif,{type:'post_like',message:'أعجب أحد المستخدمين بإعلانك',actorId:uid,postId:data.id,postType:data.collection==='products'?'product':'service',isRead:false,createdAt:FieldValue.serverTimestamp()},{merge:true});
    }
    return {ok:true,count:next.count,saved:next.state.saved,liked:next.state.liked};
  });
});
exports.sellerInteraction=functions.https.onCall(async(data,context)=>{
  const uid=await authenticatedMember(context),target=data?.sellerId;
  if(!market.validId(target)||target===uid||!['follow','rate'].includes(data?.action))throw badInput();
  if(data.action==='follow'&&typeof data.active!=='boolean')throw badInput();
  if(data.action==='rate'&&(!Number.isInteger(data.rating)||data.rating<1||data.rating>5))throw badInput();
  const db=admin.firestore(),seller=db.collection('users').doc(target),actor=db.collection('users').doc(uid);
  return db.runTransaction(async tx=>{
    const sellerSnap=await tx.get(seller); if(!sellerSnap.exists)throw new functions.https.HttpsError('not-found','Seller not found');
    if((data.action==='rate'||data.active) && await eitherBlocked(db,uid,target,tx))throw new functions.https.HttpsError('permission-denied','Interaction unavailable');
    const sellerData=sellerSnap.data();
    if(data.action==='follow'){
      const f=seller.collection('followers').doc(uid),g=actor.collection('following').doc(target),previous=await tx.get(f);
      if(previous.exists===data.active)return {ok:true};
      if(data.active){tx.set(f,{userId:uid,createdAt:FieldValue.serverTimestamp()});tx.set(g,{sellerId:target,createdAt:FieldValue.serverTimestamp()});}
      else{tx.delete(f);tx.delete(g);}
      const count=market.safeCounter(sellerData.followerCount);
      if(!data.active&&count===0)throw new functions.https.HttpsError('failed-precondition','Follow count requires review');
      tx.update(seller,{followerCount:count+(data.active?1:-1)});
    }else{
      const contact=await tx.get(actor.collection('conversation_contacts').doc(target));
      if(!market.canRate(contact.data()))throw new functions.https.HttpsError('failed-precondition','A two-way conversation is required before rating');
      const rate=seller.collection('seller_ratings').doc(uid),previous=await tx.get(rate),old=previous.exists?previous.data().rating:null;
      if(old!==null&&(!Number.isInteger(old)||old<1||old>5))throw new functions.https.HttpsError('failed-precondition','Rating requires migration review');
      const n=market.safeCounter(sellerData.sellerRatingCount),sum=sellerData.sellerRatingSum;
      if(!Number.isSafeInteger(sum)&&n>0)throw new functions.https.HttpsError('failed-precondition','Ratings need migration');
      const base=market.safeCounter(sum),count=old==null?n+1:n,total=base-(old||0)+data.rating;
      if(count<1||total<count||total>count*5)throw new functions.https.HttpsError('failed-precondition','Ratings need migration');
      tx.set(rate,{userId:uid,rating:data.rating,updatedAt:FieldValue.serverTimestamp()});
      tx.set(actor.collection('rated_sellers').doc(target),{sellerId:target,rating:data.rating});
      tx.update(seller,{sellerRatingCount:count,sellerRatingSum:total,sellerRatingAvg:total/count});
    }
    return {ok:true};
  });
});
exports.setUserBlock=functions.https.onCall(async(data,context)=>{
  const uid=await authenticatedMember(context),target=data?.targetUserId;
  if(!market.validId(target)||uid===target||typeof data.active!=='boolean')throw badInput();
  const db=admin.firestore(),ref=blockRef(db,uid,target);
  await db.runTransaction(async tx=>{const [profile,reverse]=await Promise.all([tx.get(db.collection('users').doc(target)),tx.get(blockRef(db,target,uid))]);
    if(data.active&&!profile.exists)throw new functions.https.HttpsError('not-found','User not found');
    if(data.active)tx.set(ref,{blockedAt:FieldValue.serverTimestamp(),targetUid:target});else tx.delete(ref);
    for(const [a,b] of [[uid,target],[target,uid]]){const pair=db.collection('communication_blocks').doc(a).collection('peers').doc(b);if(data.active||reverse.exists)tx.set(pair,{targetUid:b});else tx.delete(pair);}
  });
  return {ok:true,active:data.active};
});
exports.submitModerationReport=functions.https.onCall(async(data,context)=>{
  const uid=await authenticatedMember(context);let input;try{input=market.reportInput(data);}catch(e){throw badInput();}
  const db=admin.firestore(),key=market.reportKey(uid,input),ref=db.collection('moderation_reports').doc(key),ownReport=db.collection('users').doc(uid).collection('reports').doc(key),day=market.utcDay(new Date()),limit=db.collection('users').doc(uid).collection('moderation_limits').doc(day);
  return db.runTransaction(async tx=>{
    const [prior,quota]=await Promise.all([tx.get(ref),tx.get(limit)]);
    if(prior.exists)return {ok:true,reportId:key,duplicate:true};
    if(market.safeCounter(quota.data()?.count)>=10)throw new functions.https.HttpsError('resource-exhausted','Daily report limit reached');
    let subjectUserId;
    if(input.kind==='listing'){
      const item=await tx.get(db.collection(input.collection).doc(input.id));if(!item.exists)throw new functions.https.HttpsError('not-found','Listing not found');
      subjectUserId=item.data()[input.collection==='products'?'sellerId':'ownerId'];
    }else if(input.kind==='chat'){
      const chat=await tx.get(db.collection('chats').doc(input.id));subjectUserId=privacy.otherParticipant(chat.data(),uid);
      if(!subjectUserId)throw new functions.https.HttpsError('permission-denied','Chat membership required');
    }else{
      const user=await tx.get(db.collection('users').doc(input.id));if(!user.exists)throw new functions.https.HttpsError('not-found','User not found');subjectUserId=input.id;
    }
    if(!market.validId(subjectUserId)||subjectUserId===uid)throw new functions.https.HttpsError('invalid-argument','Invalid report target');
    tx.set(ref,{...input,reporterUid:uid,subjectUserId,status:'open',createdAt:FieldValue.serverTimestamp()});
    tx.set(ownReport,{kind:input.kind,status:'open',createdAt:FieldValue.serverTimestamp()});
    tx.set(limit,{count:market.safeCounter(quota.data()?.count)+1});
    return {ok:true,reportId:key,duplicate:false};
  });
});
exports.reviewModerationReport=functions.https.onCall(async(data,context)=>{
  const uid=await authenticatedMember(context);const db=admin.firestore();
  const role=await db.collection('users').doc(uid).get();if(role.data()?.isAdmin!==true)throw new functions.https.HttpsError('permission-denied','Admin required');
  if(!market.validId(data?.reportId)||!['resolved','dismissed','in_review'].includes(data?.status))throw badInput();
  const ref=db.collection('moderation_reports').doc(data.reportId);
  return db.runTransaction(async tx=>{const snap=await tx.get(ref);if(!snap.exists)throw new functions.https.HttpsError('not-found','Report not found');const record=snap.data();if(record.status===data.status)return{ok:true};tx.update(ref,{status:data.status,reviewedAt:FieldValue.serverTimestamp(),reviewedBy:uid});if(market.validId(record.reporterUid))tx.set(db.collection('users').doc(record.reporterUid).collection('reports').doc(data.reportId),{status:data.status},{merge:true});tx.set(ref.collection('audit').doc(),{status:data.status,actorUid:uid,createdAt:FieldValue.serverTimestamp()});return{ok:true};});
});
