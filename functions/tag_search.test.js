import test from 'node:test';
import assert from 'node:assert/strict';

import { normalizeTag, shouldCountSearch } from './tag_search.js';

test('normalizes a hashtag using the app tag rules', () => {
  assert.equal(normalizeTag('  ＃水 彩/畫  '), '水彩畫');
});

test('rejects empty and reserved tags', () => {
  assert.equal(normalizeTag('###'), '');
  assert.equal(normalizeTag('__internal__'), '');
  assert.equal(normalizeTag('..'), '');
});

test('counts at most one search per user and tag each UTC day', () => {
  assert.equal(shouldCountSearch('2026-12-01', '2026-12-01'), false);
  assert.equal(shouldCountSearch('2026-11-30', '2026-12-01'), true);
  assert.equal(shouldCountSearch(undefined, '2026-12-01'), true);
});
