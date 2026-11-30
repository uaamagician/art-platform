export function normalizeTag(value) {
  if (typeof value !== 'string') return '';
  const tag = value
    .trim()
    .replace(/^[#＃]+/u, '')
    .replace(/\s+/gu, '')
    .replaceAll('/', '')
    .slice(0, 20)
    .toLowerCase();
  if (!tag || tag === '.' || tag === '..') return '';
  if (tag.startsWith('__') && tag.endsWith('__')) return '';
  return tag;
}

export function shouldCountSearch(lastCountedDate, today) {
  return lastCountedDate !== today;
}
