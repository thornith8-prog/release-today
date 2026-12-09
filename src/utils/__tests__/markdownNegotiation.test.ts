import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  appendVaryValue,
  estimateMarkdownTokens,
  isNegotiablePagePath,
  normalizeMarkdownPath,
  prefersMarkdown,
} from '../markdownNegotiation.ts';

describe('prefersMarkdown', () => {
  it('returns true for explicit text/markdown requests', () => {
    assert.equal(prefersMarkdown('text/markdown'), true);
    assert.equal(prefersMarkdown('text/markdown; charset=utf-8'), true);
    assert.equal(prefersMarkdown('text/markdown, text/html;q=0.9, */*;q=0.8'), true);
    assert.equal(prefersMarkdown('text/markdown, text/html'), true);
    assert.equal(prefersMarkdown('text/x-markdown'), true);
    assert.equal(prefersMarkdown('TEXT/MARKDOWN'), true);
  });

  it('returns false for standard browser Accept headers and wildcards', () => {
    assert.equal(prefersMarkdown(undefined), false);
    assert.equal(prefersMarkdown(''), false);
    assert.equal(prefersMarkdown('*/*'), false);
    assert.equal(
      prefersMarkdown('text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8'),
      false,
    );
    assert.equal(prefersMarkdown('application/json'), false);
  });

  it('respects q-values when HTML is explicitly preferred over Markdown', () => {
    assert.equal(prefersMarkdown('text/html, text/markdown;q=0.5'), false);
    assert.equal(prefersMarkdown('text/markdown;q=0'), false);
    assert.equal(prefersMarkdown('text/html;q=0.8, text/markdown;q=0.9'), true);
  });
});

describe('isNegotiablePagePath', () => {
  it('allows public application pages', () => {
    assert.equal(isNegotiablePagePath('/'), true);
    assert.equal(isNegotiablePagePath('/more'), true);
    assert.equal(isNegotiablePagePath('/agent'), true);
    assert.equal(isNegotiablePagePath('/for-fun'), true);
    assert.equal(isNegotiablePagePath('/about'), true);
    assert.equal(isNegotiablePagePath('/search'), true);
  });

  it('excludes API routes, share routes, static assets, and traversal attempts', () => {
    assert.equal(isNegotiablePagePath('/api/articles'), false);
    assert.equal(isNegotiablePagePath('/s/123'), false);
    assert.equal(isNegotiablePagePath('/robots.txt'), false);
    assert.equal(isNegotiablePagePath('/llms.txt'), false);
    assert.equal(isNegotiablePagePath('/sitemap.xml'), false);
    assert.equal(isNegotiablePagePath('/assets/index-abc.js'), false);
    assert.equal(isNegotiablePagePath('/@vite/client'), false);
    assert.equal(isNegotiablePagePath('/src/main.tsx'), false);
    assert.equal(isNegotiablePagePath('/../etc/passwd'), false);
  });
});

describe('normalizeMarkdownPath & helpers', () => {
  it('normalizes trailing slashes and index.html', () => {
    assert.equal(normalizeMarkdownPath('/'), '/');
    assert.equal(normalizeMarkdownPath('/index.html'), '/');
    assert.equal(normalizeMarkdownPath('/more/'), '/more');
    assert.equal(normalizeMarkdownPath('agent'), '/agent');
    assert.equal(normalizeMarkdownPath('/../../secret'), '/');
  });

  it('estimates tokens and appends Vary values cleanly', () => {
    assert.equal(estimateMarkdownTokens(''), 1);
    assert.equal(estimateMarkdownTokens('# Release Today\n\nLatest news'), 7);
    assert.equal(appendVaryValue(undefined, 'Accept'), 'Accept');
    assert.equal(appendVaryValue('Accept-Encoding', 'Accept'), 'Accept-Encoding, Accept');
    assert.equal(appendVaryValue('Accept, Accept-Encoding', 'accept'), 'Accept, Accept-Encoding');
  });
});
