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

async function deleteUserCompletely(userId) {
  await Promise.all([
    deleteUserOwnedListings(userId),
    deleteUserAuxiliaryData(userId),
    deleteUserChats(userId),
  ]);

  await admin.firestore().collection('public_profiles').doc(userId).delete();
  await admin.firestore().collection('users').doc(userId).delete();

  try {
    await admin.auth().deleteUser(userId);
  } catch (error) {
    if (!error || error.code !== 'auth/user-not-found') {
      throw error;
    }
  }
}

exports.requestAccountDeletion = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const userId = context.auth.uid;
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
    const usersRef = admin.firestore().collection('users');
    const pendingSnap = await usersRef
      .where('accountDeletionPending', '==', true)
      .get();

    const nowMs = Date.now();
    let deletedCount = 0;

    for (const userDoc of pendingSnap.docs) {
      const data = userDoc.data() || {};
      const dueAt = data.accountDeleteAfter;
      const dueMs = dueAt && typeof dueAt.toMillis === 'function'
        ? dueAt.toMillis()
        : null;

      if (!dueMs || dueMs > nowMs) {
        continue;
      }

      try {
        await deleteUserCompletely(userDoc.id);
        deletedCount += 1;
      } catch (error) {
        functions.logger.error('Failed to delete due account', {
          userId: userDoc.id,
          error: error && error.message ? error.message : error,
        });
      }
    }

    functions.logger.info('Pending account deletion run completed', {
      dueCandidates: pendingSnap.size,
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

  await deleteUserCompletely(userId);
  return { success: true, userId };
});
// A server-managed public projection: no phone, email, coordinates, wallet,
// auth provider, notification tokens or admin status are copied.
const privacy = require('./privacy');
exports.syncPublicProfile = functions.firestore.document('users/{uid}').onWrite(async (change, context) => {
  const ref = admin.firestore().collection('public_profiles').doc(context.params.uid);
  if (!change.after.exists) return ref.delete();
  return ref.set(privacy.publicProfile(change.after.data() || {}));
});

function authenticatedMember(context) {
  const uid=context.auth?.uid;
  if (!uid || context.auth.token.firebase?.sign_in_provider === 'anonymous') throw new functions.https.HttpsError('unauthenticated','Sign in first');
  return uid;
}
function validDocId(value) { return typeof value === 'string' && value.length > 0 && value.length <= 180 && !value.includes('/'); }
function badInput() { return new functions.https.HttpsError('invalid-argument','Invalid request'); }
// Compatibility with the existing listing cards. Only authenticated server code
// can change engagement fields; migrate legacy public UID arrays to private
// interaction documents in the subsequent release.
exports.listingInteraction = functions.https.onCall(async (data,context) => {
  const uid=authenticatedMember(context);
  if (!['products','services'].includes(data?.collection) || !validDocId(data?.id) || !['save','like','view'].includes(data?.action) || (data.action!=='view' && typeof data.active!=='boolean')) throw badInput();
  const db=admin.firestore(); const ref=db.collection(data.collection).doc(data.id);
  return db.runTransaction(async tx=>{
    const snap=await tx.get(ref); if(!snap.exists) throw new functions.https.HttpsError('not-found','Listing not found');
    const listing=snap.data(); const field=data.action==='save'?'savedBy':'likedBy';
    const ids=Array.isArray(listing[field])?[...new Set(listing[field].filter(x=>typeof x==='string'))]:[];
    if(data.action==='view') {
      const marker=ref.collection('viewers').doc(uid), seen=await tx.get(marker);
      if(!seen.exists || seen.data().day!==new Date().toISOString().slice(0,10)) {
        tx.set(marker,{day:new Date().toISOString().slice(0,10)}); tx.update(ref,{viewCount:admin.firestore.FieldValue.increment(1)});
      }
      return {ok:true};
    }
    const before=ids.includes(uid);
    if(data.active===before) return {ok:true,count:ids.length};
    if(data.active && ids.length>=5000) throw new functions.https.HttpsError('resource-exhausted','Interaction limit reached');
    const next=data.active?[...ids,uid]:ids.filter(x=>x!==uid);
    const update={[field]:next}; if(data.action==='like') update.likeCount=next.length;
    tx.update(ref,update);
    // Notification recipient derived from trusted listing owner; fixed content.
    const owner=listing[data.collection==='products'?'sellerId':'ownerId'];
    if(data.action==='like' && data.active && validDocId(owner) && owner!==uid){
      const notif=db.collection('users').doc(owner).collection('notifications').doc();
      tx.set(notif,{type:'post_like',message:'أعجب أحد المستخدمين بإعلانك',actorId:uid,postId:data.id,postType:data.collection==='products'?'product':'service',isRead:false,createdAt:admin.firestore.FieldValue.serverTimestamp()});
    }
    return {ok:true,count:next.length};
  });
});
exports.sellerInteraction=functions.https.onCall(async(data,context)=>{
  const uid=authenticatedMember(context); const target=data?.sellerId;
  if(!validDocId(target)||target===uid||!['follow','rate'].includes(data?.action))throw badInput();
  if(data.action==='follow'&&typeof data.active!=='boolean')throw badInput();
  if(data.action==='rate'&&(!Number.isInteger(data.rating)||data.rating<1||data.rating>5))throw badInput();
  const db=admin.firestore();const seller=db.collection('users').doc(target),actor=db.collection('users').doc(uid);
  return db.runTransaction(async tx=>{
    const sellerSnap=await tx.get(seller); if(!sellerSnap.exists)throw new functions.https.HttpsError('not-found','Seller not found');
    const sellerData=sellerSnap.data();
    if(data.action==='follow'){
      const f=seller.collection('followers').doc(uid),g=actor.collection('following').doc(target),previous=await tx.get(f);
      if(previous.exists===data.active)return {ok:true};
      if(data.active){tx.set(f,{userId:uid,createdAt:admin.firestore.FieldValue.serverTimestamp()});tx.set(g,{sellerId:target,createdAt:admin.firestore.FieldValue.serverTimestamp()});}
      else{tx.delete(f);tx.delete(g);}
      tx.update(seller,{followerCount:Math.max(0,(Number(sellerData.followerCount)||0)+(data.active?1:-1))});
    }else{
      const rate=seller.collection('seller_ratings').doc(uid),previous=await tx.get(rate),old=previous.exists?previous.data().rating:null;
      const n=Math.max(0,Number(sellerData.sellerRatingCount)||0),avg=Number(sellerData.sellerRatingAvg)||0;
      const count=old==null?n+1:Math.max(1,n);const total=old==null?avg*n+data.rating:avg*n-old+data.rating;
      tx.set(rate,{userId:uid,rating:data.rating,updatedAt:admin.firestore.FieldValue.serverTimestamp()});tx.update(seller,{sellerRatingCount:count,sellerRatingAvg:Math.max(0,Math.min(5,total/count))});
    }
    return {ok:true};
  });
});
