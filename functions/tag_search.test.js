import test from 'node:test';
import assert from 'node:assert/strict';

import { normalizeTag } from './tag_search.js';

test('normalizes a hashtag using the app tag rules', () => {
  assert.equal(normalizeTag('  ＃水 彩/畫  '), '水彩畫');
});

test('rejects empty and reserved tags', () => {
  assert.equal(normalizeTag('###'), '');
  assert.equal(normalizeTag('__internal__'), '');
  assert.equal(normalizeTag('..'), '');
});
