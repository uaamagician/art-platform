import { initializeApp } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { onDocumentCreated, onDocumentUpdated } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import { normalizeTag } from './tag_search.js';

const app = initializeApp();
const db = getFirestore(app, 'artdf');
const firestoreTrigger = (document) => ({
  document,
  database: 'artdf',
  region: 'us-central1',
  timeoutSeconds: 120,
});

function notificationData({
  type,
  title,
  body,
  actorId = '',
  actorName = '',
  actorPhotoUrl = '',
  targetType,
  targetId,
}) {
  return {
    type,
    title,
    body,
    actorId,
    actorName,
    actorPhotoUrl,
    targetType,
    targetId,
    createdAt: FieldValue.serverTimestamp(),
    read: false,
  };
}

async function createNotification(uid, notificationId, data) {
  if (!uid || !notificationId) return;
  const ref = db
    .collection('users')
    .doc(uid)
    .collection('notifications')
    .doc(notificationId.replaceAll('/', '_'));
  try {
    await ref.create(data);
  } catch (error) {
    if (error.code === 6 || error.code === 'already-exists') return;
    throw error;
  }
}

async function notifyUsers(uids, notificationId, data) {
  const recipients = [...new Set(uids.filter((uid) => typeof uid === 'string' && uid))];
  for (let index = 0; index < recipients.length; index += 100) {
    await Promise.all(
      recipients
        .slice(index, index + 100)
        .map((uid) => createNotification(uid, notificationId, data)),
    );
  }
}

function actorDetails(data) {
  return {
    actorId: data.userId ?? '',
    actorName: data.userName ?? '',
    actorPhotoUrl: data.userPhotoUrl ?? '',
  };
}

export const recordTagSearch = onCall(
  { region: 'us-central1', maxInstances: 10 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Sign in to record tag searches.');
    }

    const tag = normalizeTag(request.data?.tag);
    if (!tag || tag !== request.data.tag) {
      throw new HttpsError('invalid-argument', 'A valid normalized tag is required.');
    }

    const tagRef = db.collection('tags').doc(tag);

    return db.runTransaction(async (transaction) => {
      const tagSnapshot = await transaction.get(tagRef);
      if (!tagSnapshot.exists) return { counted: false };

      transaction.set(
        tagRef,
        {
          searchCount: FieldValue.increment(1),
          searchCountUpdatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
      return { counted: true };
    });
  },
);

export const notifyFollowersOfPost = onDocumentCreated(
  firestoreTrigger('posts/{postId}'),
  async (event) => {
    const post = event.data?.data();
    if (!post?.userId) return;
    const followers = await db
      .collection('profiles')
      .doc(post.userId)
      .collection('followers')
      .get();
    const { actorId, actorName, actorPhotoUrl } = actorDetails(post);
    await notifyUsers(
      followers.docs
        .map((follower) => follower.id)
        .filter((uid) => uid !== post.userId),
      event.id,
      notificationData({
        type: 'followed_post',
        title: '你追蹤的創作者發布新作品',
        body: `${actorName || '創作者'}發布了「${post.title || '新作品'}」`,
        actorId,
        actorName,
        actorPhotoUrl,
        targetType: 'post',
        targetId: event.params.postId,
      }),
    );
  },
);

export const notifyOnPostComment = onDocumentCreated(
  firestoreTrigger('posts/{postId}/comments/{commentId}'),
  async (event) => {
    const comment = event.data?.data();
    if (!comment) return;
    const postSnapshot = await db
      .collection('posts')
      .doc(event.params.postId)
      .get();
    if (!postSnapshot.exists) return;
    const post = postSnapshot.data();
    if (!post?.userId || post.userId === comment.userId) return;
    const { actorId, actorName, actorPhotoUrl } = actorDetails(comment);
    await createNotification(
      post.userId,
      event.id,
      notificationData({
        type: 'post_comment',
        title: '有人在你的作品下留言',
        body: `${actorName || '創作者'}：${comment.text || ''}`,
        actorId,
        actorName,
        actorPhotoUrl,
        targetType: 'post',
        targetId: event.params.postId,
      }),
    );
  },
);

export const notifyOnPostReport = onDocumentCreated(
  firestoreTrigger('reports/{reportId}'),
  async (event) => {
    const report = event.data?.data();
    if (report?.targetType !== 'post' || !report.targetId) return;
    const postSnapshot = await db.collection('posts').doc(report.targetId).get();
    if (!postSnapshot.exists) return;
    const post = postSnapshot.data();
    if (!post?.userId || post.userId === report.reporterId) return;
    await createNotification(
      post.userId,
      event.id,
      notificationData({
        type: 'post_reported',
        title: '你的作品收到檢舉',
        body: `「${post.title || '作品'}」收到檢舉，請查看內容與社群規範`,
        targetType: 'post',
        targetId: report.targetId,
      }),
    );
  },
);

export const notifyOnNewFollower = onDocumentCreated(
  firestoreTrigger('profiles/{uid}/followers/{followerId}'),
  async (event) => {
    const { uid, followerId } = event.params;
    if (uid === followerId) return;
    const profileSnapshot = await db.collection('profiles').doc(followerId).get();
    const profile = profileSnapshot.data() ?? {};
    await createNotification(
      uid,
      event.id,
      notificationData({
        type: 'new_follower',
        title: '有人追蹤了你',
        body: `${profile.displayName || '創作者'}開始追蹤你`,
        actorId: followerId,
        actorName: profile.displayName ?? '',
        actorPhotoUrl: profile.photoUrl ?? '',
        targetType: 'profile',
        targetId: followerId,
      }),
    );
  },
);

export const notifyOnGroupMessage = onDocumentCreated(
  firestoreTrigger('groups/{groupId}/messages/{messageId}'),
  async (event) => {
    const message = event.data?.data();
    if (!message?.userId) return;
    const groupSnapshot = await db
      .collection('groups')
      .doc(event.params.groupId)
      .get();
    if (!groupSnapshot.exists) return;
    const group = groupSnapshot.data();
    const preview = message.imageUrl
      ? '傳送了圖片'
      : (message.text ?? '').slice(0, 100);
    const { actorId, actorName, actorPhotoUrl } = actorDetails(message);
    const memberIds = Array.isArray(group?.memberIds) ? group.memberIds : [];
    await notifyUsers(
      memberIds.filter((uid) => uid !== message.userId),
      event.id,
      notificationData({
        type: 'group_message',
        title: `${group?.name || '群組'}有新訊息`,
        body: `${actorName || '創作者'}：${preview}`,
        actorId,
        actorName,
        actorPhotoUrl,
        targetType: 'group',
        targetId: event.params.groupId,
      }),
    );
  },
);

export const notifyOnCommissionApplication = onDocumentCreated(
  firestoreTrigger('commissions/{commissionId}/applications/{applicantId}'),
  async (event) => {
    const application = event.data?.data();
    if (!application) return;
    const commissionSnapshot = await db
      .collection('commissions')
      .doc(event.params.commissionId)
      .get();
    if (!commissionSnapshot.exists) return;
    const commission = commissionSnapshot.data();
    if (!commission?.userId || commission.userId === application.userId) return;
    const request = commission.type === 'request';
    const { actorId, actorName, actorPhotoUrl } = actorDetails(application);
    await createNotification(
      commission.userId,
      event.id,
      notificationData({
        type: 'commission_application',
        title: request ? '有人應徵你的委託' : '有人詢問你的接單',
        body: `${actorName || '創作者'}${request ? '應徵了' : '詢問了'}「${commission.title || '委託'}」`,
        actorId,
        actorName,
        actorPhotoUrl,
        targetType: 'commission',
        targetId: event.params.commissionId,
      }),
    );
  },
);

export const notifyOnCommissionApplicationResponse = onDocumentUpdated(
  firestoreTrigger('commissions/{commissionId}/applications/{applicantId}'),
  async (event) => {
    const before = event.data?.before.data();
    const application = event.data?.after.data();
    if (
      !before ||
      !application ||
      before.status === application.status ||
      !['accepted', 'rejected'].includes(application.status)
    ) {
      return;
    }
    const commissionSnapshot = await db
      .collection('commissions')
      .doc(event.params.commissionId)
      .get();
    if (!commissionSnapshot.exists) return;
    const commission = commissionSnapshot.data();
    if (!application.userId || application.userId === commission?.userId) return;
    await createNotification(
      application.userId,
      event.id,
      notificationData({
        type: 'commission_response',
        title: application.status === 'accepted' ? '你的應徵已被接受' : '你的應徵收到回覆',
        body: application.status === 'accepted'
          ? `「${commission?.title || '委託'}」發布者已接受你的應徵`
          : `「${commission?.title || '委託'}」發布者已婉拒你的應徵`,
        actorId: commission?.userId ?? '',
        actorName: commission?.userName ?? '',
        actorPhotoUrl: commission?.userPhotoUrl ?? '',
        targetType: 'commission',
        targetId: event.params.commissionId,
      }),
    );
  },
);

export const notifyOnCommissionComment = onDocumentCreated(
  firestoreTrigger('commissions/{commissionId}/comments/{commentId}'),
  async (event) => {
    const comment = event.data?.data();
    if (!comment) return;
    const commissionSnapshot = await db
      .collection('commissions')
      .doc(event.params.commissionId)
      .get();
    if (!commissionSnapshot.exists) return;
    const commission = commissionSnapshot.data();
    const parentId = comment.parentId;
    const parentSnapshot = parentId
      ? await db
          .collection('commissions')
          .doc(event.params.commissionId)
          .collection('comments')
          .doc(parentId)
          .get()
      : null;
    const recipientId = parentSnapshot?.data()?.userId ?? commission?.userId;
    if (!recipientId || recipientId === comment.userId) return;
    const { actorId, actorName, actorPhotoUrl } = actorDetails(comment);
    const isReply = Boolean(parentId);
    await createNotification(
      recipientId,
      event.id,
      notificationData({
        type: isReply ? 'commission_reply' : 'commission_comment',
        title: isReply ? '有人回覆了你的委託留言' : '有人在你的委託下留言',
        body: `${actorName || '創作者'}：${comment.text || ''}`,
        actorId,
        actorName,
        actorPhotoUrl,
        targetType: 'commission',
        targetId: event.params.commissionId,
      }),
    );
  },
);

export const notifyExpiredCommissions = onSchedule(
  {
    schedule: 'every 60 minutes',
    timeZone: 'Etc/UTC',
    region: 'us-central1',
    maxInstances: 1,
    timeoutSeconds: 540,
  },
  async () => {
    const now = Timestamp.now();
    let page = await db
      .collection('commissions')
      .where('deadline', '<=', now)
      .orderBy('deadline')
      .limit(200)
      .get();

    while (!page.empty) {
      for (const commissionSnapshot of page.docs) {
        const commissionRef = commissionSnapshot.ref;
        const ownerUid = commissionSnapshot.get('userId');
        if (!ownerUid) continue;
        const notificationId = `commission-expired-${commissionSnapshot.id}`;
        const ownerNotificationRef = db
          .collection('users')
          .doc(ownerUid)
          .collection('notifications')
          .doc(notificationId);

        await db.runTransaction(async (transaction) => {
          const current = await transaction.get(commissionRef);
          if (!current.exists) return;
          const commission = current.data();
          if (
            !commission?.userId ||
            !['open', 'in_progress'].includes(commission.status) ||
            commission.expirationNotifiedAt
          ) {
            return;
          }
          const existingNotification = await transaction.get(ownerNotificationRef);
          transaction.update(commissionRef, {
            expirationNotifiedAt: FieldValue.serverTimestamp(),
          });
          if (!existingNotification.exists) {
            transaction.create(
              ownerNotificationRef,
              notificationData({
                type: 'commission_expired',
                title: '你的委託／接單已過期',
                body: `「${commission.title || '委託'}」已超過期限`,
                targetType: 'commission',
                targetId: commissionSnapshot.id,
              }),
            );
          }
        });
      }

      if (page.size < 200) break;
      page = await db
        .collection('commissions')
        .where('deadline', '<=', now)
        .orderBy('deadline')
        .startAfter(page.docs[page.docs.length - 1])
        .limit(200)
        .get();
    }
  },
);
