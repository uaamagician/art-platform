import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';

import { normalizeTag } from './tag_search.js';

const app = initializeApp();
const db = getFirestore(app, 'artdf');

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
