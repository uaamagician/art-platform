import assert from 'node:assert/strict';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

const projectId = 'demo-art-platform';
const tag = 'emulator-test';
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';

const app = initializeApp({ projectId }, 'tag-search-emulator-test');
const db = getFirestore(app, 'artdf');
const tagRef = db.collection('tags').doc(tag);
let limitRef;

try {
  await tagRef.set({ name: tag, usageCount: 0 });

  const authResponse = await fetch(
    'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key',
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ returnSecureToken: true }),
    },
  );
  assert.equal(authResponse.status, 200, 'auth emulator should create a test user');
  const { localId, idToken } = await authResponse.json();
  limitRef = db.collection('users').doc(localId)
    .collection('tagSearchCounts').doc(tag);

  const callFunction = () => fetch(
    `http://127.0.0.1:5001/${projectId}/us-central1/recordTagSearch`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${idToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ data: { tag } }),
    },
  );

  const firstResponse = await callFunction();
  assert.equal(firstResponse.status, 200, 'first search call should succeed');
  assert.equal((await firstResponse.json()).result.counted, true);

  const secondResponse = await callFunction();
  assert.equal(secondResponse.status, 200, 'repeat search call should succeed');
  assert.equal((await secondResponse.json()).result.counted, false);

  const tagSnapshot = await tagRef.get();
  assert.equal(tagSnapshot.data().searchCount, 1);
  console.log('PASS  callable records one search per user and tag per UTC day');

} finally {
  if (limitRef) await limitRef.delete();
  await tagRef.delete();
  await app.delete();
}
