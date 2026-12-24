import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const indexPath = resolve(process.cwd(), 'app/index.html');
const html = readFileSync(indexPath, 'utf8');
const trimmed = html.trimEnd();

// 1. Must end cleanly with </html> (no stray trailing shell commands or text).
assert.ok(
  trimmed.endsWith('</html>'),
  `Expected ${indexPath} to end with </html>, got tail: ${JSON.stringify(trimmed.slice(-80))}`,
);
assert.equal(
  /echo\s+["']/i.test(html),
  false,
  'app/index.html must not contain stray echo commands',
);

// 2. All favicon / icon / humans.txt local <link> href attributes must be root-relative (start with /).
const linkTagRegex = /<link\b[^>]*>/gi;
const attrRegex = (name) => new RegExp(`\\b${name}=["']([^"']+)["']`, 'i');
const localRelSet = new Set(['icon', 'apple-touch-icon', 'mask-icon', 'author']);

const checkedLinks = [];
for (const match of html.matchAll(linkTagRegex)) {
  const tag = match[0];
  const rel = tag.match(attrRegex('rel'))?.[1]?.toLowerCase() ?? '';
  const href = tag.match(attrRegex('href'))?.[1] ?? '';

  if (localRelSet.has(rel) && !/^https?:\/\//i.test(href)) {
    checkedLinks.push({ rel, href });
    assert.ok(
      href.startsWith('/'),
      `Expected <link rel="${rel}" href="${href}"> to start with "/"`,
    );
  }
}

assert.ok(checkedLinks.length >= 5, `Expected at least 5 local icon/author links, found ${checkedLinks.length}`);

console.log(`PASS: ${indexPath} ends cleanly at </html> and ${checkedLinks.length} local <link> hrefs start with "/".`);
