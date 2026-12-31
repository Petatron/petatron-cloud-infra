import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

function load(file, config) {
  const source = readFileSync(new URL(file, import.meta.url), 'utf8');
  assert.equal(source.split('__CONFIG__').length, 2, 'one config placeholder');
  // CloudFront's runtime rejects for...of at load time, but Node accepts it.
  assert.doesNotMatch(source, /\bfor\s*\([^)]*\sof\s/, 'for...of does not run on CloudFront');
  return new Function(source.replace('__CONFIG__', JSON.stringify(config)) + '\nreturn handler;')();
}

const onRequest = load('viewer-request.js', {
  primaryHost: 'example.com',
  redirectHosts: ['www.example.com'],
});
const request = (uri, host = 'example.com', querystring = {}) =>
  onRequest({ request: { uri, querystring, headers: { host: { value: host } } } });

test('folder paths get index.html; files are untouched', () => {
  assert.equal(request('/').uri, '/index.html');
  assert.equal(request('/about/').uri, '/about/index.html');
  assert.equal(request('/about').uri, '/about/index.html');
  assert.equal(request('/v1.2/notes').uri, '/v1.2/notes/index.html');
  assert.equal(request('/_astro/app.abc123.js').uri, '/_astro/app.abc123.js');
});

test('secondary hosts redirect and keep path and query', () => {
  const r = request('/about/', 'WWW.example.com', {
    a: { value: '1' },
    flag: { value: '' },
    b: { value: '2', multiValue: [{ value: '2' }, { value: '3' }] },
  });
  assert.equal(r.statusCode, 301);
  assert.equal(r.headers.location.value, 'https://example.com/about/?a=1&flag&b=2&b=3');
});

test('a path that looks like a host stays on the primary host', () => {
  const r = request('//evil.example', 'www.example.com');
  assert.equal(new URL(r.headers.location.value).host, 'example.com');
});

test('response headers are added and existing ones kept', () => {
  const onResponse = load('viewer-response.js', { headers: { 'x-test': 'yes' } });
  const r = onResponse({ response: { statusCode: 200, headers: { etag: { value: 'e' } } } });
  assert.deepEqual(r.headers, { etag: { value: 'e' }, 'x-test': { value: 'yes' } });
});
