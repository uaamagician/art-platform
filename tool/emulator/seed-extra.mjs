// 在 seed.mjs 的基礎上再加一批測試資料：更多創作者、不同比例的作品，用來看主頁瀑布流和熱門創作者。
// 先跑 ./reset.sh，再跑 npm run seed-extra。只寫入本機模擬器，不會動到共用資料庫。
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST = '127.0.0.1:9199';

import zlib from 'node:zlib';
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

const BUCKET = 'art-platform-a2f95.firebasestorage.app';
const HOST = '10.0.2.2:9199';
const app = initializeApp({ projectId: 'art-platform-a2f95', storageBucket: BUCKET });
const db = getFirestore(app, 'artdf');
const auth = getAuth(app);
const bucket = getStorage(app).bucket();

const crcTable = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
const crc32 = (buf) => {
  let c = 0xffffffff;
  for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
};
const chunk = (type, data) => {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([len, body, crc]);
};
// 兩色漸層加幾圈同心圓，看起來比單純漸層像一幅畫。
function png(w, h, hue) {
  const a = hsl(hue, 0.55, 0.62), b = hsl((hue + 50) % 360, 0.6, 0.38);
  const row = w * 3 + 1;
  const raw = Buffer.alloc(row * h);
  const cx = w * 0.62, cy = h * 0.38;
  for (let y = 0; y < h; y++) {
    raw[y * row] = 0;
    for (let x = 0; x < w; x++) {
      const t = (x / w + y / h) / 2;
      const d = Math.hypot(x - cx, y - cy) / Math.max(w, h);
      const ring = 0.5 + 0.5 * Math.cos(d * 38);
      const k = d < 0.22 ? 0.35 + 0.65 * ring : 0;
      const o = y * row + 1 + x * 3;
      for (let i = 0; i < 3; i++) {
        const v = a[i] * (1 - t) + b[i] * t;
        raw[o + i] = Math.round(v * (1 - k * 0.55) + 255 * k * 0.55);
      }
    }
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0)),
  ]);
}
function hsl(h, s, l) {
  const f = (n) => {
    const k = (n + h / 30) % 12;
    return (l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255;
  };
  return [f(0), f(8), f(4)];
}
async function upload(path, w, h, hue) {
  const token = `seed-${Math.random().toString(36).slice(2)}`;
  await bucket.file(path).save(png(w, h, hue), {
    contentType: 'image/png',
    metadata: { metadata: { firebaseStorageDownloadTokens: token } },
  });
  return `http://${HOST}/v0/b/${BUCKET}/o/${encodeURIComponent(path)}?alt=media&token=${token}`;
}
const minutesAgo = (m) => Timestamp.fromMillis(Date.now() - m * 60000);

const creators = [
  ['dora', 'Dora 黃', '水彩插畫｜日常小景'], ['ethan', 'Ethan 張', '油畫與風景'],
  ['fiona', 'Fiona 吳', '角色設計 / 概念圖'], ['gary', 'Gary 李', '版畫與木刻'],
  ['hana', 'Hana 周', '粉彩與色鉛筆'], ['ivan', 'Ivan 蔡', '像素畫、遊戲美術'],
  ['jenny', 'Jenny 許', '水墨與書法'], ['kevin', 'Kevin 鄭', '電繪｜科幻場景'],
  ['lily', 'Lily 謝', '繪本插畫'], ['mark', 'Mark 郭', '速寫與人體'],
  ['nina', 'Nina 洪', '壓克力流體畫'], ['oscar', 'Oscar 曾', '街頭塗鴉風格'],
];
const sizes = [[360, 480], [360, 360], [360, 600], [480, 360], [360, 540], [360, 450], [420, 360], [360, 640]];
const cats = ['傳統手繪', '顏料繪畫', '數位繪圖', '版畫印刷', '特殊技法'];
const titles = ['清晨的窗', '山間小路', '夜市燈火', '貓與午後', '海邊日落', '舊城巷口', '雨中傘影', '森林精靈',
  '星空列車', '咖啡館', '老街', '花與瓶', '遠行', '潮汐', '秋日', '靜物練習', '角色草稿', '城市剪影'];

let n = 0;
for (const [i, [uid, name, bio]] of creators.entries()) {
  await auth.createUser({ uid, email: `${uid}@test.com`, password: 'password', displayName: name });
  await db.doc(`users/${uid}`).set({
    displayName: name, email: `${uid}@test.com`, showNsfw: false, showAi: false, createdAt: FieldValue.serverTimestamp(),
  });
  const count = 2 + ((i * 3) % 5); // 2~6 件，讓排名有高有低
  await db.doc(`profiles/${uid}`).set({
    displayName: name, photoUrl: '', bio, postCount: count, commentCount: i * 2, likedCount: i * 5,
    createdAt: FieldValue.serverTimestamp(),
  });
  for (let j = 0; j < count; j++, n++) {
    const [w, h] = sizes[(n * 5 + j) % sizes.length];
    const id = `x${n}`;
    const url = await upload(`posts/${uid}/${id}/0.png`, w, h, (n * 37) % 360);
    await db.doc(`posts/${id}`).set({
      userId: uid, userName: name, userPhotoUrl: '', userBio: bio,
      title: titles[n % titles.length], description: '', imageUrl: url, imageUrls: [url], attachments: [],
      category: cats[n % cats.length], tags: [], isNsfw: false, isAiGenerated: false,
      likesCount: (n * 7) % 23, commentsCount: n % 4, aspectRatio: w / h, createdAt: minutesAgo(3 + n * 11),
    });
  }
}
console.log(`seeded ${creators.length} creators, ${n} posts`);
